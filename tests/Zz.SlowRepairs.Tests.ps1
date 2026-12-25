# The slow repairs and Deep clean, for real. Resetting the network comes last, because it could cut
# the machine off.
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

Describe 'Deep clean and repairs for real' -Skip:(-not $slow) {
    BeforeEach { Initialize-Eu; $global:Eu.Restore = 'declined' }

    It 'resets Windows Update and starts its services again' {
        # One of the test machines comes with Windows Update off. There the repair must refuse, and gets its real turn after that.
        $off = (Get-Service -Name wuauserv).StartType -eq 'Disabled'
        if ($off) {
            $result = Invoke-EuRepair -Id 'reset-update'
            $result.Status | Should -Be 'failed'
            $result.Detail | Should -BeLike 'Windows Update is turned off.*'
            Set-Service -Name wuauserv -StartupType Manual
        }
        try {
            # BITS is left out: Windows sets it to start by itself for as long as downloads are waiting.
            $was = @(Get-Service -Name wuauserv, cryptsvc, UsoSvc | ForEach-Object { "$($_.Name) $($_.StartType)" })
            $result = Invoke-Timed 'Reset Windows Update' { Invoke-EuRepair -Id 'reset-update' }
            $result.Status | Should -Be 'done' -Because $result.Detail
            (Get-Service -Name cryptsvc).Status | Should -Be 'Running'
            @(Get-Service -Name wuauserv, cryptsvc, UsoSvc | ForEach-Object { "$($_.Name) $($_.StartType)" }) | Should -Be $was
            (Get-Service -Name BITS).StartType | Should -Not -Be 'Disabled'
        }
        finally {
            if ($off) {
                Stop-Service -Name wuauserv -Force
                Set-Service -Name wuauserv -StartupType Disabled
            }
        }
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
