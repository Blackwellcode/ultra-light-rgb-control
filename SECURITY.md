# Security Policy

## Supported Versions

Only the latest release receives security fixes.

| Version | Supported |
| :--- | :--- |
| 0.3.x | yes |
| < 0.3.0 | no |

## Reporting a Vulnerability

Please do **not** report security vulnerabilities through public issues.

Use GitHub's private vulnerability reporting instead:

1. Open the **Security** tab of the repository on GitHub.
2. Click **Report a vulnerability**.
3. Describe the affected version, steps to reproduce, and potential impact. Do not include secrets,
   credentials, or personal data.

## Security Model

The background service (`UltraLightRgb.exe --service`) runs as a scheduled task under the Windows
`SYSTEM` account with highest privileges; `deploy/install.ps1` registers it that way for the CPU
temperature sensor.

Because of this privilege boundary:

- The installer removes inherited permissions on `%ProgramData%\UltraLightRgb`, grants Full to
  `SYSTEM` and Administrators and Read & Execute to standard users there, and adds Modify for
  standard users only on `state\`. Hardware configuration (`devices.json` in that folder) therefore
  gets no write grant for standard users.
- `state\settings.json` (writable by standard users) is refused if it is a symbolic link or
  junction or larger than `4096` bytes; unknown keys or out-of-range values reject the whole file.
- `state\theme.txt` (writable by standard users) is read for at most `64` bytes, and only a known
  theme id is used.
- Service status output (`%ProgramData%\UltraLightRgb\status\`) receives no write grant for
  standard users; Modify is granted only to `state\`.
- Before setting ACLs, the installer refuses an existing `%ProgramData%\UltraLightRgb` if its root
  folder is not owned by `SYSTEM` or Administrators or if the tree contains a junction or symbolic
  link.
- OpenRGB SDK hosts must be `localhost` or a loopback address; the default host is `127.0.0.1`.
