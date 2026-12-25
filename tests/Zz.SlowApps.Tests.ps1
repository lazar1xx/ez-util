# Slow removals, for real: OneDrive and Copilot.
# Runs only on GitHub's Windows machines, and only when the commit message has [slow] in it.

BeforeDiscovery {
    $slow = $false
    $onWindows11 = $false
    if ($env:GITHUB_ACTIONS -eq 'true' -and [Environment]::OSVersion.Platform -eq 'Win32NT') {
        $slow = ((& git -C $PSScriptRoot log -1 --format=%B) -join "`n") -match '\[slow\]'
        $onWindows11 = (Get-CimInstance -ClassName Win32_OperatingSystem).ProductType -eq 1
    }
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist/ez-util.lib.ps1')
    # Runs one part, writes what it said and how long it took into the report, and returns the result.
    function Invoke-Timed([string]$Name, [scriptblock]$Do) {
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $result = @(& $Do)
        $line = 'slow test - {0}: {1} in {2} s. {3}' -f $Name, ($result.Status -join ', '), [int]$clock.Elapsed.TotalSeconds, ($result.Detail -join ' ')
        Add-Content -LiteralPath $env:EZUTIL_NOTES -Value $line
        Write-Host $line
        $result
    }
}

AfterAll { Remove-Variable Eu -Scope Global -ErrorAction SilentlyContinue }

Describe 'OneDrive for real' -Skip:(-not ($slow -and $onWindows11)) {
    BeforeAll {
        Initialize-Eu
        $global:Eu.Restore = 'declined'
        $me = $env:USERPROFILE
        $shell = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
        $before = (Get-EuRegistryValue -Path $shell -Name 'Personal').Value
        $installed = Invoke-Timed 'Put OneDrive back' { Invoke-EuRepair -Id 'onedrive-back' }
        # Documents lives in OneDrive, as on many PCs. Projects is a folder of the person's own.
        foreach ($name in 'Documents', 'Projects') {
            New-Item -ItemType Directory -Path "$me\OneDrive\$name\deep" -Force | Out-Null
            [IO.File]::WriteAllText("$me\OneDrive\$name\deep\ezutiltest.txt", $name)
        }
        Set-ItemProperty -LiteralPath $shell -Name 'Personal' -Value "$me\OneDrive\Documents"
        $had = @(Get-EuOneDriveExe)
        $state = Get-EuOneDriveState
        $removed = Invoke-Timed 'Remove OneDrive' { Remove-EuOneDrive }
        # What its own uninstaller leaves, the app deletes. Only files that Windows Explorer has open can stay.
        $program = "$env:LOCALAPPDATA\Microsoft\OneDrive"
        $inUse = @(Get-ChildItem -LiteralPath $program -Recurse -File -Force -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
        $later = @((Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager').PendingFileRenameOperations | Where-Object { $_ -like '*OneDrive*' })
        $holders = @(Get-Process | Where-Object { @($_.Modules | Where-Object { $_.FileName -like "$program\*" }).Count } | ForEach-Object { $_.Name })
        Add-Content -LiteralPath $env:EZUTIL_NOTES -Value "slow test - OneDrive files still in use: $($inUse -join '; '). Open in: $($holders -join ', '). Windows deletes at the next start: $($later -join '; ')"
        $places = "$env:LOCALAPPDATA\OneDrive", "$env:ProgramData\Microsoft OneDrive", "$env:ProgramFiles\Microsoft OneDrive",
        'HKCU:\Software\Microsoft\OneDrive', 'HKCU:\Software\Classes\CLSID\{018D5C66-4533-4307-9B53-224DE2ED1FE6}', 'HKLM:\SOFTWARE\Microsoft\OneDrive'
        $left = @($places | Where-Object { Test-Path -LiteralPath $_ })
        $left += @(Get-ScheduledTask -TaskName 'OneDrive*' -ErrorAction SilentlyContinue | ForEach-Object { "task $($_.TaskName)" })
        foreach ($name in 'OneDrive', 'OneDriveConsumer', 'OneDriveCommercial') { if ((Get-EuRegistryValue -Path 'HKCU:\Environment' -Name $name).Exists) { $left += "variable $name" } }
        foreach ($name in 'OneDrive', 'OneDriveSetup') { if ((Get-EuRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name $name).Exists) { $left += "start entry $name" } }
    }
    AfterAll { Set-ItemProperty -LiteralPath $shell -Name 'Personal' -Value $before }

    It 'puts OneDrive on the PC first' {
        $installed.Status | Should -BeIn 'done', 'skipped' -Because $installed.Detail
        $had.Count | Should -BeGreaterThan 0
    }
    It 'removes it' {
        $removed.Status | Should -Be 'done' -Because $removed.Detail
        @(Get-EuOneDriveExe).Count | Should -Be 0
    }
    It 'leaves nothing of OneDrive behind' { $left | Should -BeNullOrEmpty }
    It 'keeps only program files that are in use, and says so' {
        if (-not $inUse.Count) { Test-Path -LiteralPath $program | Should -BeFalse; return }
        $removed.Detail | Should -BeLike "*$program*"
        foreach ($file in $inUse) { { [IO.File]::Delete($file) } | Should -Throw }
    }
    It 'sees that there are files in it' { $state | Should -Be 'files' }
    It 'moves every file, and the old folder is gone' {
        [IO.File]::ReadAllText("$me\Documents\deep\ezutiltest.txt") | Should -Be 'Documents'
        [IO.File]::ReadAllText("$me\Documents\From OneDrive\Projects\deep\ezutiltest.txt") | Should -Be 'Projects'
        Test-Path -LiteralPath "$me\OneDrive" | Should -BeFalse -Because $removed.Detail
        Remove-Item -LiteralPath "$me\Documents\deep", "$me\Documents\From OneDrive" -Recurse -Force
    }
    It 'points Documents home' {
        (Get-EuRegistryValue -Path $shell -Name 'Personal').Value | Should -Be '%USERPROFILE%\Documents'
    }
}

Describe 'Copilot for real' -Skip:(-not ($slow -and $onWindows11)) {
    BeforeAll { Initialize-Eu; $global:Eu.Restore = 'declined' }

    It 'can be put on the PC and removed again' {
        $installed = Invoke-Timed 'Put Copilot back' { Invoke-EuRepair -Id 'copilot-back' }
        $installed.Status | Should -BeIn 'done', 'skipped' -Because $installed.Detail
        @(Get-AppxPackage -AllUsers -Name 'Microsoft.Copilot').Count | Should -BeGreaterThan 0
        $removed = Invoke-Timed 'Remove Copilot' { Remove-EuApp -Name 'Copilot' }
        $removed.Status | Should -Be 'done' -Because $removed.Detail
        @(Get-AppxPackage -AllUsers -Name 'Microsoft.Copilot' | Where-Object { Test-EuStillInstalled $_ }).Count | Should -Be 0
    }
}
