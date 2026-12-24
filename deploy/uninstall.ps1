# Removes Ultra Light RGB Control. Run from an elevated PowerShell.
# Configuration, theme and logs in %ProgramData%\UltraLightRgb stay unless -RemoveData is given.
# The LEDs keep their last colour until the next power cycle: nothing was ever saved to a device.
param([switch]$RemoveData)
$ErrorActionPreference = 'Stop'

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { throw 'Run this script from an elevated PowerShell (Run as administrator).' }

$task = 'UltraLightRgb'
if (Get-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue) {
    Stop-ScheduledTask -TaskName $task
    Unregister-ScheduledTask -TaskName $task -Confirm:$false
    "Task $task removed"
}
Get-Process UltraLightRgb, UltraLightRgb.Switch -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 1

Remove-Item (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs\Ultra Light RGB Control.lnk') -ErrorAction SilentlyContinue

$target = Join-Path $env:ProgramFiles 'UltraLightRgb'
$selfPath = $MyInvocation.MyCommand.Path
$selfFull = if ($selfPath) { [System.IO.Path]::GetFullPath($selfPath) } else { $null }
$selfDir = if ($selfFull) { Split-Path -Parent $selfFull } else { $null }
$cleanupDirs = @()
# Leave the script's own folder first if it is the current directory (relevant when run with &
# in a shell that stays in this folder): a folder that is a process's working directory cannot
# be deleted afterwards.
try {
    $hereFull = [System.IO.Path]::GetFullPath((Get-Location).Path)
    if ($selfDir -and [string]::Equals($hereFull, $selfDir, [System.StringComparison]::OrdinalIgnoreCase)) {
        Set-Location $env:SystemRoot
    }
}
catch { }
# .new / .bak are leftovers of an interrupted update (see install.ps1)
foreach ($dir in $target, "$target.new", "$target.bak") {
    if (-not (Test-Path -LiteralPath $dir)) { continue }
    $dirFull = [System.IO.Path]::GetFullPath($dir)
    if ($selfDir -and [string]::Equals($selfDir, $dirFull, [System.StringComparison]::OrdinalIgnoreCase)) {
        # A running script cannot delete its own file and folder reliably: PowerShell still has
        # the script file open, and this process (whose working directory may be this folder)
        # keeps the folder busy. So remove everything else here and leave the script file and
        # its folder to the detached helper started below, after this script has ended.
        Get-ChildItem -LiteralPath $dir -Force |
            Where-Object { -not [string]::Equals([System.IO.Path]::GetFullPath($_.FullName), $selfFull, [System.StringComparison]::OrdinalIgnoreCase) } |
            Remove-Item -Recurse -Force
        $cleanupDirs += $dirFull
        "Removed the contents of $dir except this script; script file and folder are deleted after this script ends"
    }
    else {
        Remove-Item -LiteralPath $dir -Recurse -Force
        "Removed $dir"
    }
}

$data = Join-Path $env:ProgramData 'UltraLightRgb'
if ($RemoveData -and (Test-Path $data)) {
    Remove-Item $data -Recurse -Force
    "Removed $data"
}
elseif (Test-Path $data) {
    "Kept $data (configuration, theme, logs); run with -RemoveData to delete it"
}
if ($cleanupDirs) {
    # Detached helper for the folder this script runs from: it waits until this script has
    # ended (releasing the script file), leaves the folder (its working directory may be the
    # folder itself, inherited from this process), then deletes what is left.
    $dirs = ($cleanupDirs | ForEach-Object { "'" + $_.Replace("'", "''") + "'" }) -join ','
    $helper = "Set-Location `$env:SystemRoot; Start-Sleep -Seconds 2; foreach (`$d in @($dirs)) { Remove-Item -LiteralPath `$d -Recurse -Force -ErrorAction SilentlyContinue }"
    Start-Process -FilePath 'powershell.exe' -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', $helper -WindowStyle Hidden | Out-Null
}
'UNINSTALL_OK'
