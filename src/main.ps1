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

function Start-EasyUtil {
    if ([Environment]::OSVersion.Platform -ne 'Win32NT') {
        Write-Host 'This app only runs on Windows 11.'
        return
    }
    # 22000 is the first Windows 11.
    if ([Environment]::OSVersion.Version.Build -lt 22000) {
        Write-Host 'This app only runs on Windows 11. Nothing was changed.'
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
