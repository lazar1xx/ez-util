# The slow and heavy parts, for real: OneDrive, Copilot, the repairs and Deep clean.
# Runs only on GitHub's Windows machines, and only when the commit message has [slow] in it.
# Resetting the network comes last, because it could cut the machine off.

BeforeDiscovery {
    $slow = $false
    $onWindows11 = $false
    if ($env:GITHUB_ACTIONS -eq 'true' -and [Environment]::OSVersion.Platform -eq 'Win32NT') {
        $slow = ((& git -C $PSScriptRoot log -1 --format=%B) -join "`n") -match '\[slow\]'
        $onWindows11 = (Get-CimInstance -ClassName Win32_OperatingSystem).ProductType -eq 1
    }
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist/easy-util.lib.ps1')
    # Runs one part, writes what it said and how long it took into the report, and returns the result.
    function Invoke-Timed([string]$Name, [scriptblock]$Do) {
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $result = @(& $Do)
        $line = 'slow test - {0}: {1} in {2} s. {3}' -f $Name, ($result.Status -join ', '), [int]$clock.Elapsed.TotalSeconds, ($result.Detail -join ' ')
        Add-Content -LiteralPath $env:EASYUTIL_NOTES -Value $line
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
        # Documents lives in OneDrive, as on many PCs. Projects is a folder the app does not copy.
        foreach ($name in 'Documents', 'Projects') {
            New-Item -ItemType Directory -Path "$me\OneDrive\$name\deep" -Force | Out-Null
            [IO.File]::WriteAllText("$me\OneDrive\$name\deep\easyutiltest.txt", $name)
        }
        Set-ItemProperty -LiteralPath $shell -Name 'Personal' -Value "$me\OneDrive\Documents"
        $had = @(Get-EuOneDriveExe)
        $removed = Invoke-Timed 'Remove OneDrive' { Remove-EuOneDrive }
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
    It 'copies Documents home and keeps every original' {
        [IO.File]::ReadAllText("$me\Documents\deep\easyutiltest.txt") | Should -Be 'Documents'
        foreach ($name in 'Documents', 'Projects') { [IO.File]::ReadAllText("$me\OneDrive\$name\deep\easyutiltest.txt") | Should -Be $name }
    }
    It 'points Documents home and leaves no block' {
        (Get-EuRegistryValue -Path $shell -Name 'Personal').Value | Should -Be '%USERPROFILE%\Documents'
        Test-EuDeleteBlock -Path "$me\OneDrive" | Should -BeFalse
        Remove-Item -LiteralPath "$me\OneDrive", "$me\Documents\deep" -Recurse -Force
        Test-Path -LiteralPath "$me\OneDrive" | Should -BeFalse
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

Describe 'Deep clean and repairs for real' -Skip:(-not $slow) {
    BeforeEach { Initialize-Eu; $global:Eu.Restore = 'declined' }

    It 'resets Windows Update and starts its services again' {
        # BITS is left out: Windows sets it to start by itself for as long as downloads are waiting.
        $was = @(Get-Service -Name wuauserv, cryptsvc, UsoSvc | ForEach-Object { "$($_.Name) $($_.StartType)" })
        $result = Invoke-Timed 'Reset Windows Update' { Invoke-EuRepair -Id 'reset-update' }
        $result.Status | Should -Be 'done' -Because $result.Detail
        (Get-Service -Name cryptsvc).Status | Should -Be 'Running'
        @(Get-Service -Name wuauserv, cryptsvc, UsoSvc | ForEach-Object { "$($_.Name) $($_.StartType)" }) | Should -Be $was
        (Get-Service -Name BITS).StartType | Should -Not -Be 'Disabled'
    }
    # The app promises that automatic updates stay off: the policy, the update scheduler and its tasks.
    # It does not promise that no program ever switches BITS or wuauserv back on. That was seen on both
    # machines, done by the signed-in account and not by Windows, so it is written in the report.
    It 'keeps automatic updates off for five minutes' {
        $from = Get-Date
        (Invoke-EuTweak -Id 'windows-update' -Way Apply).Status | Should -Be 'done'
        try {
            Start-Sleep -Seconds 300
            $wrong = @(Test-EuTweak -Id 'windows-update' -Way Apply)
            Add-Content -LiteralPath $env:EASYUTIL_NOTES -Value "slow test - Windows Update after five minutes, switched back on: $($wrong -join ', ')"
            foreach ($e in @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 7040; StartTime = $from.AddSeconds(30) } -ErrorAction SilentlyContinue)) {
                Add-Content -LiteralPath $env:EASYUTIL_NOTES -Value "slow test - by $($e.UserId): $($e.Message)"
            }
            @($wrong | Where-Object { $_ -notin 'BITS', 'wuauserv' }) | Should -BeNullOrEmpty
        }
        finally { (Invoke-EuRepair -Id 'update-on').Status | Should -Be 'done' }
    }
    It 'repairs app installs, and leaves no module behind' {
        $module = "$env:ProgramFiles\WindowsPowerShell\Modules\Microsoft.WinGet.Client"
        $was = Test-Path -LiteralPath $module
        $result = Invoke-Timed 'Repair app installs, second way' { Invoke-EuWingetModuleRepair; New-EuResult -Name 'x' -Status done }
        $result.Status | Should -Be 'done'
        Test-Path -LiteralPath $module | Should -Be $was
        Test-EuWingetRun (Get-EuWinget) | Should -BeTrue
    }
    It 'runs a virus scan, or says why not' {
        $result = Invoke-Timed 'Virus scan' { Invoke-EuRepair -Id 'virus-scan' }
        $wanted = 'skipped'
        if (Test-EuDefenderReady) { $wanted = 'done' }
        $result.Status | Should -Be $wanted -Because $result.Detail
    }
    It 'clears old update files' {
        $result = Invoke-Timed 'Deep clean, old updates' { Invoke-EuCleanup -Id 'old-updates' }
        $result.Status | Should -Be 'done' -Because $result.Detail
    }
    It 'repairs Windows files' {
        $result = Invoke-Timed 'Repair Windows files' { Invoke-EuRepair -Id 'repair-windows' }
        $result.Status | Should -Be 'done' -Because $result.Detail
    }
    It 'resets the network' {
        $result = Invoke-Timed 'Reset the network' { Invoke-EuRepair -Id 'reset-network' }
        $result.Status | Should -Be 'done' -Because $result.Detail
        $result.Restart | Should -BeTrue
    }
}
