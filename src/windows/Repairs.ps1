# The Fix-it repairs and the four things that can be put back.

function Repair-EuWindowsFile {
    param([string]$Name)
    $problems = @()
    $restart = $false
    try {
        $run = Invoke-EuTool -File (Get-EuSystemTool 'Dism.exe') -Arguments '/Online', '/Cleanup-Image', '/RestoreHealth' -Ok 0, 3010, (Get-EuPendingCode) -ExpectSec 600 -TimeoutSec 5400
        if ($run.ExitCode -ne 0) { $restart = $true }
        if ($run.ExitCode -eq (Get-EuPendingCode)) { $problems += Get-EuPendingText }
    }
    catch { $problems += 'The Windows image could not be repaired. Check your internet and try again.' }
    Set-EuProgress -Part 0.5
    # sfc writes UTF-16.
    try { $null = Invoke-EuTool -File (Get-EuSystemTool 'sfc.exe') -Arguments '/scannow' -Encoding ([Text.Encoding]::Unicode) -ExpectSec 600 -TimeoutSec 5400 }
    catch { $problems += 'The file check could not fix everything. Restart the PC and run it again.' }
    if ($problems.Count) { return New-EuResult -Name $Name -Status failed -Group fix -Restart:$restart -Detail ($problems -join ' ') }
    New-EuResult -Name $Name -Status done -Group fix -Restart:$restart -Detail 'Windows checked its files and repaired what it found.'
}

function Reset-EuWindowsUpdate {
    param([string]$Name)
    $services = 'BITS', 'wuauserv', 'cryptsvc'
    $alsoStarted = @()
    if (-not $global:Eu.Preview) {
        $update = Get-EuService -Name 'wuauserv'
        if (-not $update -or [string]$update.StartType -eq 'Disabled') {
            return New-EuResult -Name $Name -Status failed -Group fix -Detail 'Windows Update is turned off. Turn it on first, then try again. Nothing was changed.'
        }
        # Stopping cryptsvc stops services that rely on it. Start those again as well.
        $alsoStarted = @(Get-Service -Name $services -ErrorAction SilentlyContinue |
                ForEach-Object { $_.DependentServices } | Where-Object { $_.Status -eq 'Running' } | ForEach-Object { $_.Name })
    }
    $folder = "$env:SystemRoot\SoftwareDistribution\Download"
    try {
        foreach ($service in $services) {
            Invoke-EuWrite -Kind service -Target "$service stop" -Do { Stop-Service -Name $service -Force -ErrorAction Stop }
        }
        Invoke-EuWrite -Kind cleanup -Target $folder -Do { $null = Clear-EuFolder -Path $folder }
    }
    catch { return New-EuResult -Name $Name -Status failed -Group fix -Detail 'Windows Update was busy and could not be reset. Restart the PC and try again.' }
    finally {
        foreach ($service in @($services) + $alsoStarted) {
            try { Invoke-EuWrite -Kind service -Target "$service start" -Do { Start-Service -Name $service -ErrorAction Stop } }
            catch { Write-Verbose "Windows starts $service again by itself: $($_.Exception.Message)" }
        }
    }
    New-EuResult -Name $Name -Status done -Group fix -Detail 'Windows Update will download what it needs again.'
}

# Windows 10 only. Windows offers its free security updates ("Enroll now") after a check of its own, and that
# check needs the DiagTrack service. Tools that clean up Windows often turn it off.
function Repair-EuUpdateSignUp {
    param([string]$Name)
    $check = Get-EuSystemTool 'ClipESUConsumer.exe'
    if (-not $global:Eu.Preview) {
        $update = Get-EuService -Name 'wuauserv'
        if (-not $update -or [string]$update.StartType -eq 'Disabled') {
            return New-EuResult -Name $Name -Status failed -Group fix -Detail 'Windows Update is turned off. Turn it on first, then try again. Nothing was changed.'
        }
        if (-not (Test-Path -LiteralPath $check)) {
            return New-EuResult -Name $Name -Status failed -Group fix -Detail 'This PC is missing updates. Install everything in Windows Update, restart, then run this again. Nothing was changed.'
        }
    }
    $normal = New-Object psobject -Property @{ startup = 'Automatic'; start = $true }
    $on = ''
    try {
        $answer = Invoke-EuServiceAction -Action (New-Object psobject -Property @{ name = 'DiagTrack'; default = $normal }) -Way Default
        if ($answer -eq 'skipped') { throw 'DiagTrack is not on this PC.' }
        $on = 'The service it needs is on again. '
        $run = Invoke-EuTool -File $check -Arguments '-evaluateEligibility' -ExpectSec 30 -TimeoutSec 300 -AnyExit
        if ($run.TimedOut) { throw 'The check took too long.' }
        if ($run.ExitCode -ne 0) { throw "The check ended with code $($run.ExitCode)." }
    }
    catch {
        Write-Verbose $_.Exception.Message
        return New-EuResult -Name $Name -Status failed -Group fix -Restart:([bool]$on) -Detail "Windows could not check this PC. ${on}Restart the PC and try again."
    }
    New-EuResult -Name $Name -Status done -Group fix -Restart -Detail 'Restart the PC. Then look for Enroll now in Windows Update. It can take a while to show up.'
}

function Reset-EuNetwork {
    param([string]$Name)
    $netsh = Get-EuSystemTool 'netsh.exe'
    $failed = 0
    # "int ip reset" returns 1 when Windows keeps one protected entry, and the rest is still reset.
    $steps = @(
        @{ File = $netsh; Arguments = @('winsock', 'reset'); Ok = @(0) },
        @{ File = $netsh; Arguments = @('int', 'ip', 'reset'); Ok = @(0, 1) },
        @{ File = (Get-EuSystemTool 'ipconfig.exe'); Arguments = @('/flushdns'); Ok = @(0) })
    foreach ($step in $steps) {
        try { $null = Invoke-EuNative -File $step.File -Arguments $step.Arguments -Ok $step.Ok }
        catch { $failed++ }
    }
    if ($failed) { return New-EuResult -Name $Name -Status failed -Group fix -Restart -Detail 'Part of the network could not be reset. Restart the PC and try again.' }
    New-EuResult -Name $Name -Status done -Group fix -Restart -Detail 'Restart the PC to finish.'
}

# True when winget starts and answers.
function Test-EuWingetRun {
    param([string]$Path)
    if (-not $Path) { return $false }
    try {
        $run = Invoke-EuTool -File $Path -Arguments '--version' -Kind scan -Target 'winget --version' -AnyExit -TimeoutSec 60
        $run.ExitCode -eq 0 -and -not $run.TimedOut
    }
    catch { $false }
}

# The second try: Microsoft's own repair command. It runs in its own PowerShell, so that
# afterwards nothing holds its files open and they can be removed again.
function Invoke-EuWingetModuleRepair {
    $added = @(
        "$env:ProgramFiles\WindowsPowerShell\Modules\Microsoft.WinGet.Client",
        "$env:ProgramFiles\PackageManagement\ProviderAssemblies\nuget",
        "$env:LOCALAPPDATA\PackageManagement",
        "$env:LOCALAPPDATA\Microsoft\Windows\PowerShell\PowerShellGet")
    # Only what was not there before is removed afterwards.
    if (-not $global:Eu.Preview) { $added = @($added | Where-Object { -not (Test-Path -LiteralPath $_) }) }
    $command = 'try { $ErrorActionPreference = ''Stop''; $ProgressPreference = ''SilentlyContinue''; ' +
    '[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072; ' +
    'Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force | Out-Null; ' +
    'Install-Module -Name Microsoft.WinGet.Client -Repository PSGallery -Scope AllUsers -Force; ' +
    'Import-Module Microsoft.WinGet.Client; Repair-WinGetPackageManager -AllUsers{0} } ' +
    'catch { ''Reason: '' + $_.Exception.Message; exit 1 }'
    try {
        $powershell = Get-EuSystemTool 'WindowsPowerShell\v1.0\powershell.exe'
        # First the newest version. Without that word it looks for the version that is on the PC, and some of
        # those can't be downloaded anywhere. The second try is for a busy website.
        foreach ($which in ' -Latest', '') {
            $run = Invoke-EuTool -File $powershell -Arguments '-NoProfile', '-NonInteractive', '-Command', $command.Replace('{0}', $which) -Target "Repair-WinGetPackageManager -AllUsers$which" -ExpectSec 180 -TimeoutSec 900 -AnyExit
            if ($run.TimedOut) { throw 'The repair took too long and was stopped.' }
            if ($run.ExitCode -eq 0) { break }
            if (-not $which) { throw "The repair did not work. $((([string]$run.Output).Trim() -split '(?=Reason: )')[-1])" }
            Start-Sleep -Seconds 10
        }
    }
    finally {
        foreach ($path in $added) {
            if ($global:Eu.Preview -or (Test-Path -LiteralPath $path)) {
                Invoke-EuWrite -Kind file -Target "delete $path" -Do { Remove-Item -LiteralPath $path -Recurse -Force -ErrorAction Stop }
            }
        }
    }
}

function Repair-EuInstaller {
    param([string]$Name)
    try {
        Invoke-EuWrite -Kind appx -Target 'register Microsoft.DesktopAppInstaller' -Do {
            Add-AppxPackage -RegisterByFamilyName -MainPackage 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe' -ErrorAction Stop
        }
        if (-not $global:Eu.Preview) { Start-Sleep -Seconds 3 }
    }
    catch { Write-Verbose "Register failed: $($_.Exception.Message)" }
    if (-not $global:Eu.Preview -and (Test-EuWingetRun (Get-EuWinget -NoRegister))) {
        return New-EuResult -Name $Name -Status done -Group fix -Detail 'App installs are working.'
    }
    try { Invoke-EuWingetModuleRepair }
    catch { return New-EuResult -Name $Name -Status failed -Group fix -Detail 'The app installer could not be repaired. Check your internet and try again.' }
    if (-not $global:Eu.Preview -and -not (Test-EuWingetRun (Get-EuWinget))) {
        return New-EuResult -Name $Name -Status failed -Group fix -Restart -Detail 'The app installer still does not start. Restart the PC and try again.'
    }
    New-EuResult -Name $Name -Status done -Group fix -Detail 'App installs are working.'
}

# One value turns multiplane overlay off. Windows has no such value by itself, so undoing deletes it.
function Repair-EuFlicker {
    param([string]$Name, [switch]$Undo)
    $place = @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm'; Name = 'OverlayTestMode' }
    if (-not $Undo) {
        Set-EuRegistryValue @place -Value 5 -ValueKind DWord
        return New-EuResult -Name $Name -Status done -Group fix -Restart -Detail 'Restart the PC to finish. You can undo this in Fix-it.'
    }
    if (-not $global:Eu.Preview -and -not (Get-EuRegistryValue @place).Exists) {
        return New-EuResult -Name $Name -Status skipped -Group fix -Detail 'The fix was not on. Nothing was changed.'
    }
    Remove-EuRegistryValue @place
    New-EuResult -Name $Name -Status done -Group fix -Restart -Detail 'Restart the PC to finish.'
}

# Defender is only asked to scan when it is the antivirus in charge. Its settings are never touched.
function Test-EuDefenderReady {
    try {
        $status = Get-MpComputerStatus -ErrorAction Stop
        [bool]$status.AntivirusEnabled -and [string]$status.AMRunningMode -eq 'Normal'
    }
    catch { $false }
}

function Start-EuVirusScan {
    param([string]$Name)
    if (-not $global:Eu.Preview -and -not (Test-EuDefenderReady)) {
        return New-EuResult -Name $Name -Status skipped -Group fix -Detail 'Microsoft Defender is off, or another antivirus is in charge. Scan with that one.'
    }
    try {
        Invoke-EuWrite -Kind scan -Target 'Defender quick scan' -Do {
            $scan = Start-MpScan -ScanType QuickScan -AsJob -ErrorAction Stop
            try {
                $clock = [Diagnostics.Stopwatch]::StartNew()
                while (-not (Wait-Job -Job $scan -Timeout 2)) { Set-EuProgress -Part ([math]::Min(0.95, $clock.Elapsed.TotalSeconds / 300)) }
                $null = Receive-Job -Job $scan -ErrorAction Stop
                if ($scan.State -eq 'Failed') { throw 'The scan failed.' }
            }
            finally { Remove-Job -Job $scan -Force -ErrorAction SilentlyContinue }
        }
    }
    catch { return New-EuResult -Name $Name -Status failed -Group fix -Detail 'The scan did not finish. Open Windows Security to scan there.' }
    New-EuResult -Name $Name -Status done -Group fix -Detail 'Windows Security shows what it found.'
}

function Invoke-EuRepair {
    param([Parameter(Mandatory = $true)][string]$Id)
    $data = Get-EuData 'repairs'
    $item = @(@($data.repairs) + @($data.putBack) | Where-Object { $_.id -eq $Id })
    if (-not $item.Count) { throw "There is no repair called $Id." }
    $name = [string]$item[0].name
    switch ($Id) {
        'repair-windows' { Repair-EuWindowsFile -Name $name }
        'reset-update' { Reset-EuWindowsUpdate -Name $name }
        'update-signup' { Repair-EuUpdateSignUp -Name $name }
        'reset-network' { Reset-EuNetwork -Name $name }
        'repair-installs' { Repair-EuInstaller -Name $name }
        'fix-flicker' { Repair-EuFlicker -Name $name }
        'flicker-undo' { Repair-EuFlicker -Name $name -Undo }
        'virus-scan' { Start-EuVirusScan -Name $name }
        'update-on' {
            foreach ($result in @(Invoke-EuTweak -Id 'windows-update' -Way Default)) {
                $result.Group = 'fix'
                if ($result.Status -eq 'done') { Confirm-EuResult -Result $result -Id 'windows-update' -Way Default }
                $result
            }
        }
        'edge-back' {
            # Windows may still list Edge as installed after it was removed, so then force it.
            $gone = -not $global:Eu.Preview -and -not (Get-EuEdgeExe)
            $result = Install-EuApp -Name $name -Id 'Microsoft.Edge' -Force:$gone
            $result.Group = 'fix'
            $result
        }
        'onedrive-back' {
            $result = Install-EuApp -Name $name -Id 'Microsoft.OneDrive'
            $result.Group = 'fix'
            $result
        }
        'copilot-back' {
            $result = Install-EuApp -Name $name -Id '9NHT9RB2F4HD' -Source msstore
            $result.Group = 'fix'
            if ($result.Status -eq 'failed') { $result.Detail = 'The Microsoft Store install did not work. Store installs need Windows Update turned on.' }
            $result
        }
        default { throw "There is no way to do $Id here." }
    }
}
