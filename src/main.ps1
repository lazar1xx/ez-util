# Starts the app: Windows PowerShell 5.1, administrator rights, then the window.

function Test-EuAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal -ArgumentList $identity
    $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# The arguments for the second PowerShell. Nothing when there is no way to start the app again.
function Get-EuStartArgument {
    param([string]$Path, [string]$Url)
    $base = '-NoProfile -ExecutionPolicy Bypass -STA'
    if ($Path) { return "$base -File `"$Path`"" }
    if ($Url) { return "$base -Command `"irm '$Url' | iex`"" }
}

function Restart-EuElevated {
    param([string]$Path)
    $arguments = Get-EuStartArgument -Path $Path -Url $global:Eu.Url
    if (-not $arguments) {
        Write-Host "Open Windows PowerShell as administrator and run the $($global:Eu.Name) command there."
        return
    }
    $powershell = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    try { Start-Process -FilePath $powershell -ArgumentList $arguments -Verb RunAs -ErrorAction Stop }
    catch { Write-Host "$($global:Eu.Name) did not start because Windows was not given permission. Nothing was changed." }
}

# Windows 11, and Windows 10 from version 2004 (build 19041) on. All later versions of 10 are built on that one.
function Test-EuCanRun([int]$Build) { $Build -ge 19041 }

function Start-EzUtil {
    if ([Environment]::OSVersion.Platform -ne 'Win32NT') {
        Write-Host 'This app only runs on Windows 10 and 11.'
        return
    }
    if (-not (Test-EuCanRun ([Environment]::OSVersion.Version.Build))) {
        Write-Host 'This version of Windows is too old for this app. Update to Windows 10 version 22H2 or Windows 11 first. Nothing was changed.'
        return
    }
    Initialize-Eu
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $seven = $PSVersionTable.PSVersion.Major -ge 6
        $sta = [Threading.Thread]::CurrentThread.GetApartmentState() -eq 'STA'
        if ($seven -or -not $sta -or -not (Test-EuAdmin)) {
            Restart-EuElevated -Path $PSCommandPath
            return
        }
        Show-EuApp
    }
    finally {
        Close-EuJob -Force
        Remove-Variable -Name Eu, EuUi -Scope Global -ErrorAction SilentlyContinue
    }
}
