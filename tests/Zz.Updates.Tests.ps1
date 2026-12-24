# Looks at what Windows does after Windows Update is turned off.
# Runs only on GitHub's Windows machines, and only when the commit message has [updates] in it.

BeforeDiscovery {
    $look = $env:GITHUB_ACTIONS -eq 'true' -and [Environment]::OSVersion.Platform -eq 'Win32NT' -and
        ((& git -C $PSScriptRoot log -1 --format=%B) -join "`n") -match '\[updates\]'
}

Describe 'Windows Update stays off' -Skip:(-not $look) {
    BeforeAll {
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist/easy-util.lib.ps1')
        Initialize-Eu
        $global:Eu.Restore = 'declined'
        $medic = 'HKLM:\SYSTEM\CurrentControlSet\Services\WaaSMedicSvc'
        function Write-Line([string]$Text) {
            Add-Content -LiteralPath $env:EASYUTIL_NOTES -Value "updates - $Text"
            Write-Host $Text
        }
        function Get-State {
            $all = foreach ($n in 'wuauserv', 'BITS', 'UsoSvc', 'WaaSMedicSvc') {
                $s = Get-Service -Name $n
                "$n $($s.StartType)/$($s.Status)"
            }
            $all -join ', '
        }
        function Watch-State([string]$Name, [int]$Minutes) {
            $from = Get-Date
            $last = ''
            Write-Line "$Name begins, last search $((New-Object -ComObject Microsoft.Update.AutoUpdate).Results.LastSearchSuccessDate)"
            while ((Get-Date) -lt $from.AddMinutes($Minutes)) {
                $now = Get-State
                if ($now -ne $last) { Write-Line "$Name after $([int]((Get-Date) - $from).TotalSeconds) s: $now"; $last = $now }
                Start-Sleep -Seconds 5
            }
            foreach ($e in @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 7040; StartTime = $from.AddSeconds(-20) } -ErrorAction SilentlyContinue)) {
                Write-Line "$Name event $($e.TimeCreated.ToString('HH:mm:ss')) by $($e.UserId): $($e.Message)"
            }
            Write-Line "$Name ends, last search $((New-Object -ComObject Microsoft.Update.AutoUpdate).Results.LastSearchSuccessDate)"
        }
    }
    AfterAll { Remove-Variable Eu -Scope Global -ErrorAction SilentlyContinue }

    It 'as the app does it now' {
        Write-Line "before: $(Get-State)"
        (Invoke-EuTweak -Id 'windows-update' -Way Apply).Status | Should -Be 'done'
        Watch-State 'now' 8
        (Invoke-EuTweak -Id 'windows-update' -Way Default).Status | Should -Be 'done'
    }

    It 'with its repair service off too' {
        $was = (Get-EuRegistryValue -Path $medic -Name 'Start').Value
        Write-Line "repair service Start was $was"
        try { Set-ItemProperty -LiteralPath $medic -Name 'Start' -Value 4 -ErrorAction Stop; Write-Line 'repair service set to off' }
        catch { Write-Line "repair service refused: $($_.Exception.Message)" }
        try { Stop-Service -Name WaaSMedicSvc -Force -ErrorAction Stop } catch { Write-Line "repair service not stopped: $($_.Exception.Message)" }
        (Invoke-EuTweak -Id 'windows-update' -Way Apply).Status | Should -Be 'done'
        Watch-State 'with repair off' 10
        $result = Invoke-EuTweak -Id 'windows-update' -Way Default
        Write-Line "back on: $($result.Status) $($result.Detail)"
        Write-Line "after: $(Get-State), Start is $((Get-EuRegistryValue -Path $medic -Name 'Start').Value)"
    }
}
