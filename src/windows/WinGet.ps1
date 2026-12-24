# Installing apps with WinGet, the installer that comes with Windows.

# Returns the path to winget.exe, or nothing. -NoRegister only looks.
function Get-EuWinget {
    param([switch]$NoRegister)
    if ($global:Eu.Preview) { return 'winget.exe' }
    $command = @(Get-Command -Name 'winget.exe' -CommandType Application -ErrorAction SilentlyContinue)
    if ($command.Count) { return $command[0].Source }
    # Only the running account's own folder. Another person's folder could hold any program.
    $aliases = @("$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe")
    foreach ($path in $aliases) { if (Test-Path -LiteralPath $path) { return $path } }

    if (-not $NoRegister) {
        try {
            Invoke-EuWrite -Kind appx -Target 'register Microsoft.DesktopAppInstaller' -Do {
                Add-AppxPackage -RegisterByFamilyName -MainPackage 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe' -ErrorAction Stop
            }
            for ($i = 0; $i -lt 20; $i++) {
                foreach ($path in $aliases) { if (Test-Path -LiteralPath $path) { return $path } }
                Start-Sleep -Milliseconds 500
            }
        }
        catch { Write-Verbose "Register failed: $($_.Exception.Message)" }
    }

    try {
        foreach ($package in @(Get-AppxPackage -AllUsers -Name 'Microsoft.DesktopAppInstaller' -ErrorAction Stop | Sort-Object { [version]$_.Version } -Descending)) {
            $path = "$($package.InstallLocation)\winget.exe"
            if (Test-Path -LiteralPath $path) { return $path }
        }
    }
    catch { Write-Verbose "No app installer: $($_.Exception.Message)" }
}

# Turns WinGet's exit code into Status, Detail and Restart.
function Get-EuWingetOutcome {
    param([int]$ExitCode)
    $status = 'failed'
    $restart = $false
    switch ('0x{0:X8}' -f $ExitCode) {
        '0x00000000' { $status = 'done'; $detail = '' }
        '0x8A15002B' { $status = 'skipped'; $detail = 'Already on this PC.' }
        '0x8A150061' { $status = 'skipped'; $detail = 'Already on this PC.' }
        '0x8A15010D' { $status = 'skipped'; $detail = 'Already on this PC.' }
        '0x8A15010E' { $status = 'skipped'; $detail = 'A newer version is already on this PC.' }
        '0x8A150109' { $status = 'done'; $restart = $true; $detail = 'Restart the PC to finish.' }
        '0x8A15010B' { $status = 'done'; $restart = $true; $detail = 'Restart the PC to finish.' }
        '0x00000BC2' { $status = 'done'; $restart = $true; $detail = 'Restart the PC to finish.' }
        '0x8A150008' { $detail = 'The download failed. Check your internet and try again.' }
        '0x8A150107' { $detail = 'There is no internet connection. Connect and try again.' }
        '0x8A150010' { $detail = 'There is no version of this app for your PC.' }
        '0x8A150113' { $detail = 'This app does not work on this version of Windows.' }
        '0x8A150011' { $detail = "The download did not match what was expected, so it was not installed. Try again later." }
        '0x8A150014' { $detail = 'The app was not found. Try again later.' }
        '0x8A150101' { $detail = 'The app is running. Close it and try again.' }
        '0x8A150103' { $detail = 'A file is in use. Close the app and try again.' }
        '0x8A150102' { $detail = 'Another install is running. Wait for it to finish and try again.' }
        '0x8A150105' { $detail = 'The disk is full. Free some space and try again.' }
        '0x8A150106' { $detail = 'There is not enough memory. Close other apps and try again.' }
        '0x8A15010A' { $detail = 'Restart the PC, then try again.' }
        '0x8A15010C' { $detail = 'The installer was cancelled.' }
        '0x8A150056' { $detail = 'This app cannot be installed by an administrator program. Install it from its website.' }
        default { $detail = "The install did not work (code $('0x{0:X8}' -f $ExitCode)). Try again later." }
    }
    New-Object psobject -Property @{ Status = $status; Detail = $detail; Restart = $restart }
}

function Install-EuApp {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [string]$Id = '',
        [ValidateSet('winget', 'msstore')][string]$Source = 'winget',
        [switch]$Force
    )
    if (-not $Id) {
        $known = @((Get-EuData 'apps').apps | Where-Object { $_.name -eq $Name })
        if (-not $known.Count) { return New-EuResult -Name $Name -Status failed -Group install -Detail 'Easy Util does not know how to install this.' }
        $Id = $known[0].winget
    }
    $winget = Get-EuWinget
    if (-not $winget) {
        return New-EuResult -Name $Name -Status failed -Group install -Detail (ConvertTo-EuText "Windows' app installer is missing. Use Repair app installs in Fix-it, then try again.")
    }
    $arguments = @('install', '--id', $Id, '-e', '--source', $Source, '--silent', '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity')
    if ($Force) { $arguments += '--force' }
    $run = Invoke-EuTool -File $winget -Arguments $arguments -Kind install -Target "install $Id from $Source" -Encoding ([Text.Encoding]::UTF8) -AnyExit -ExpectSec 180
    if ($run.TimedOut) { return New-EuResult -Name $Name -Status failed -Group install -Detail 'The install took too long and was stopped.' }
    $outcome = Get-EuWingetOutcome -ExitCode $run.ExitCode
    $detail = $outcome.Detail
    # These can install for one person only, and that person is whoever runs this app.
    if ($outcome.Status -eq 'done' -and $Id -in 'Discord.Discord', 'Microsoft.OneDrive', '9NHT9RB2F4HD' -and -not (Get-EuUser).Same) {
        $detail = (ConvertTo-EuText "It may have gone into the administrator's account. If you can't find it, install it from your own account.")
    }
    New-EuResult -Name $Name -Status $outcome.Status -Detail (ConvertTo-EuText $detail) -Group install -Restart:$outcome.Restart
}
