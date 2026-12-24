# Whether Windows Update stays off, for real.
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

Describe 'Windows Update off for real' -Skip:(-not $slow) {
    BeforeAll { Initialize-Eu; $global:Eu.Restore = 'declined' }

    # With the lock nothing may come back. Without it (its website does not always give the file) another
    # program can switch BITS and wuauserv back on, and then the app says so.
    It 'keeps Windows Update off for five minutes' {
        $from = Get-Date
        $off = Invoke-EuTweak -Id 'windows-update' -Way Apply
        $off.Status | Should -Be 'done'
        try {
            Start-Sleep -Seconds 300
            $wrong = @(Test-EuTweak -Id 'windows-update' -Way Apply)
            $locked = @(Get-EuLockedService)
            Add-Content -LiteralPath $env:EZUTIL_NOTES -Value "slow test - Windows Update after five minutes. Locked: $($locked -join ', '). Switched back on: $($wrong -join ', '). $($off.Detail)"
            foreach ($e in @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 7040; StartTime = $from.AddSeconds(30) } -ErrorAction SilentlyContinue)) {
                Add-Content -LiteralPath $env:EZUTIL_NOTES -Value "slow test - by $($e.UserId): $($e.Message)"
            }
            # Microsoft Defender must still get its updates (project rule 5).
            if ([string](Get-MpComputerStatus).AMRunningMode -eq 'Normal') {
                $said = (& "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" -SignatureUpdate 2>&1 | Out-String).Trim() -replace '\s+', ' '
                $code = $LASTEXITCODE
                Add-Content -LiteralPath $env:EZUTIL_NOTES -Value "slow test - Defender updates while Windows Update is off ($code): $said"
                $code | Should -Be 0 -Because $said
            }
            if ($locked.Count) { $wrong | Should -BeNullOrEmpty }
            else { @($wrong | Where-Object { $_ -notin 'BITS', 'wuauserv' }) | Should -BeNullOrEmpty }
        }
        finally { (Invoke-EuRepair -Id 'update-on').Status | Should -Be 'done' }
    }
}
