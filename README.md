# Ultra Light RGB Control

<img src="docs/images/icon.png" alt="" width="96" align="right">

CPU and GPU temperature on your AIO's LCD and on your RGB lighting, from a single background process
for Windows. No vendor suite, no tray icon, no account, no telemetry, nothing that stays in memory
except the one service.

Native drivers cover only the Thermalright AIO LCD `0416:5302`, the ASUS AURA USB controller
`0B05:19AF`, and the MSI RTX 5070 Gaming Trio GPU RGB. Other LED devices go through OpenRGB; LCDs
and sensors do not.

![Themes](docs/images/themes-overview.png)

## What it does

- **LCD themes.** Twelve designs for the 320x240 panel, from a calm gauge and a clock to a fire
  simulation and a system view with pump, fans, RAM and VRAM.
- **LEDs follow the theme and the temperature.** Each theme brings its own colours; they shift as the
  CPU or GPU heats up, and from the alarm temperature (85 °C unless you change it) every theme turns
  the LEDs to an alarm colour.
- **Settings without a resident app.** The window in the Start menu picks themes with a live preview
  of your real readings, sets brightness per LED group, the colour scale, the pump sensor, a night
  window and a gaming automatic. Close it and nothing of it keeps running.
- **Lightweight on purpose.** Sensors are read once per second, LED colours are smoothed, and a
  static look is only written when it changes. Nothing is ever saved to a device: remove the tool
  and your hardware falls back to its own settings once it loses power.

![Switcher](docs/images/switcher.png)

## How it works

```mermaid
flowchart LR
    SW["Switcher window<br/>UltraLightRgb.Switch"] -->|theme.txt, settings.json| L
    L -->|status.json, only while the window is open| SW
    CFG["devices.json<br/>admin-only"] --> L
    S["Sensors<br/>CPU, GPU, board fans; RAM from Windows"] -->|once per second| L["Main loop<br/>UltraLightRgb.exe --service<br/>scheduled task as SYSTEM"]
    L --> R["Renderer<br/>320x240 frames"]
    R -->|HID| LCD["AIO LCD"]
    L --> O["LED outputs<br/>one thread each, smoothed colours"]
    O -->|HID| A["ASUS AURA USB mainboard"]
    O -->|NVAPI I2C| G["MSI GPU"]
    O -->|TCP, local machine only| P["OpenRGB SDK server"]
```

One process at below-normal priority does all of it. Each LED output runs on its own thread: if
its device is missing, it logs the error and retries every 30 seconds without holding up the LCD
or the other outputs. Hardware that turns out to be unsupported is switched off for good.

## Footprint

Measured with version 0.2.0 on a Ryzen 7 9800X3D (16 threads) with LCD, mainboard and GPU
lighting and the board fan sensors active, averaged over 30 seconds:

| Theme | CPU (whole system) | Private memory |
| :--- | :--- | :--- |
| Classic (1 frame per second) | 0.15 % | 58 MB |
| System (1 frame per second) | 0.17 % | 69 MB |
| Inferno (fire simulation, about 12 frames per second) | 0.43 % | 65 MB |

The switcher window is not counted: it only runs while you have it open.

## Supported hardware

| Kind | Device | Status |
| :--- | :--- | :--- |
| LCD | Thermalright AIO display `0416:5302` (320x240) | verified |
| Mainboard RGB | ASUS AURA USB `0B05:19AF` (ROG STRIX B650E-F) | verified on this board |
| GPU RGB | MSI RTX 5070 Gaming Trio | verified, other cards are refused |
| Other LED devices | LED devices [OpenRGB](https://openrgb.org) supports, through its SDK server; LEDs only, no LCDs or sensors | experimental |

Details, test notes and how to add a device: [docs/devices.md](docs/devices.md).

## Requirements

- Windows 10 or 11, x64
- [.NET 8 Desktop Runtime](https://dotnet.microsoft.com/download/dotnet/8.0) (x64)
- For AMD CPU temperatures and board fan speeds: the [PawnIO](https://pawnio.eu) driver, which
  LibreHardwareMonitor uses. Without it the CPU temperature stays empty, CPU-driven LEDs follow the
  GPU instead, and the System theme shows no pump or board fans.
- Close the vendor's own LCD or RGB software: two programs writing to one device fight each other.

## Install

1. Download `UltraLightRgb-<version>-win-x64.zip` and `SHA256SUMS` from [Releases](../../releases).
   Check the hash, then extract the zip:

   ```powershell
   (Get-FileHash .\UltraLightRgb-<version>-win-x64.zip -Algorithm SHA256).Hash
   ```

   Compare the output with the entry for the zip in `SHA256SUMS` (ignoring case) and only continue
   if they match. The executables inside the zip are not code-signed, so Windows SmartScreen may
   show a warning.

2. Open PowerShell **as administrator** in the extracted folder and preview the installation:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\install.ps1 -WhatIf
   ```

   Then install:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\install.ps1
   ```

This copies the app to `C:\Program Files\UltraLightRgb`, registers the scheduled task
`UltraLightRgb` (runs as SYSTEM at boot, needed for the CPU sensor) and adds
**Ultra Light RGB Control** to the Start menu. The script prints `INSTALL_OK` or
`INSTALL_FAILED: <reason>` and exits with code 1 on failure, also with `-ResultFile <log>`.

If `C:\ProgramData\UltraLightRgb` already exists, it must belong to SYSTEM or Administrators and
must not contain junctions or symbolic links; otherwise the installer stops, because a folder
prepared by another user could redirect what the SYSTEM service writes. Coming from the
predecessor TrLcd: add `-MigrateTrLcd` to remove its task and take over its theme.

To remove it, run the copy that the installer puts in the install folder, from elevated PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File "C:\Program Files\UltraLightRgb\uninstall.ps1"
```

Add `-RemoveData` to also delete configuration and logs in `C:\ProgramData\UltraLightRgb`. Running it
from there also removes that copy and its folder.

## Update

Run `install.ps1` from the new release, as above; configuration, theme and logs in
`C:\ProgramData\UltraLightRgb` stay. The update is copied to `C:\Program Files\UltraLightRgb.new`
first, then the running version is stopped and moved to `UltraLightRgb.bak`, and the new one takes
its place. Once the task runs again, the `.bak` folder is deleted. If any step fails, the installer
moves the previous version back, starts its task again and prints `ROLLBACK_OK`. Changes are listed
in [CHANGELOG.md](CHANGELOG.md).

## Settings

Everything a user may change is set in the **Ultra Light RGB Control** window and stored in
`C:\ProgramData\UltraLightRgb\state\settings.json`; the service picks up a change within a second.

| Setting | Range | Meaning |
| :--- | :--- | :--- |
| Brightness | 0-100 % per group (cooler header, board, GPU, OpenRGB) | 0 switches a group off |
| Colour scale | cold end 0-60 °C, hot end 50-110 °C, at least 20 °C apart | where the theme colours start and end |
| Scale colours | Standard, Ice, Aurora, Ember, Synthwave, or your own | used by Classic, Clock, Minimal and System on the LCD and the LEDs, and by Hologram on the LCD |
| Alarm | 70-100 °C | from here every theme turns the LEDs to the alarm colour |
| Pump sensor | a board fan header, e.g. `Fan #7` | shown by the System theme, warning below 500 RPM |
| Night window | from/to (may span midnight), brightness, optional theme | calmer at night |
| Gaming automatic | GPU load 30-100 %, hold time 5-300 s, theme | switches while the graphics card is busy, ignores short spikes |

For your own scale colours, put 2 to 6 of them from cold to hot into `settings.json`; the window then
lists them as *From settings.json*:

```json
{ "scaleColours": "#0B3D91 #19D3C5 #FFD166 #FF5A5F" }
```

Which theme is shown: a theme pinned with `--theme` wins, then the gaming automatic, then the night
window, then your choice. The Status page of the window tells which one applies and why.

Every user may write this file and the SYSTEM service reads it, so it is held to strict rules: at
most 4 KB, no symbolic links, unknown keys or out-of-range values reject the whole file (the
service then uses the defaults and says why on the Status page and in the log).

## Configuration

Which hardware the service drives is set by administrators. Without a configuration file the
verified hardware above is used. To change that, copy
`devices.example.json` from the install folder to `C:\ProgramData\UltraLightRgb\devices.json`
(admin rights needed) and restart the task. Every entry is one LED output:

```json
{
  "lcd": true,
  "outputs": [
    { "driver": "aura", "source": "cpu", "header": 0, "board": true },
    { "driver": "msi-gpu", "source": "gpu" },
    { "driver": "openrgb", "source": "cpu", "match": "fan" }
  ]
}
```

Invalid entries are skipped with a line in `C:\ProgramData\UltraLightRgb\logs\service.log`. A file
that is not valid JSON leaves all LEDs untouched rather than falling back to the defaults.

## Command line

```text
UltraLightRgb.exe --devices            supported hardware found on this machine (writes nothing)
UltraLightRgb.exe --openrgb-list       controllers of the configured OpenRGB servers
UltraLightRgb.exe --test-color FF0000  set every configured LED output to one colour
UltraLightRgb.exe --sensors            temperature and load sensors
UltraLightRgb.exe --sensors-all        every sensor incl. board fans, with update cost (run elevated)
UltraLightRgb.exe --help               all options
```

Stop the scheduled task before running the tool by hand, or both will write to the same devices.

## Safety

- No commit, save or EEPROM command is ever sent; every change is lost once the device loses power.
  Some boards keep standby power on after shutdown, so a full power cut may be needed.
- I2C writes to the GPU only happen on the exact card they were verified on.
- The OpenRGB connection is limited to the local machine, and the hardware configuration that the
  SYSTEM service reads can only be changed by administrators. The user settings are size-capped and
  validated as a whole; the status file lives in a folder users can only read.
- RAM load comes from Windows itself. LibreHardwareMonitor's memory group stays off, because it
  would also read the RAM modules over SMBus.
- This is hobby software that talks to hardware through undocumented protocols. It comes with no
  warranty (see the licence); use it at your own risk.

## Building

```powershell
dotnet build UltraLightRgb.sln -c Release
dotnet test UltraLightRgb.sln -c Release
.\deploy\package.ps1        # release zip and SHA256SUMS in dist\
```

## Support

Ultra Light RGB Control is free. If it replaced a vendor suite on your PC, you can support further development:

<a href="https://buymeacoffee.com/blackwellcode"><img src="https://img.shields.io/badge/Buy%20me%20a%20coffee-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=0d1117" alt="Buy me a coffee" height="44"></a>

## Licence

GPL-3.0-or-later, see [LICENSE](LICENSE). Libraries, protocol sources and trademarks:
[THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
