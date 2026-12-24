# An experiment: what Windows Update Blocker changes, whether it holds, and whether it puts everything back.
# Runs only on GitHub's Windows machines, and only when the commit message has [wub] in it.

BeforeDiscovery {
    $wub = $false
    if ($env:GITHUB_ACTIONS -eq 'true' -and [Environment]::OSVersion.Platform -eq 'Win32NT') {
        $wub = ((& git -C $PSScriptRoot log -1 --format=%B) -join "`n") -match '\[wub\]'
    }
}

Describe 'Windows Update Blocker, a look' -Skip:(-not $wub) {
    It 'is looked at' {
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist/ez-util.lib.ps1')
        Initialize-Eu
        $global:Eu.Restore = 'declined'
        $file = Join-Path $env:EZUTIL_OUT 'wub.txt'
        $work = Join-Path $env:EZUTIL_OUT 'wubwork'
        New-Item -ItemType Directory -Path $work -Force | Out-Null
        function Note([string]$Text) { Add-Content -LiteralPath $file -Value $Text -Encoding UTF8; Write-Host $Text }

        function Get-State {
            $all = @{}
            $reg = Join-Path $work 'x.reg'
            foreach ($root in 'HKLM\SOFTWARE', 'HKLM\SYSTEM\CurrentControlSet', 'HKCU') {
                & "$env:SystemRoot\System32\reg.exe" export $root $reg /y 2>&1 | Out-Null
                $key = ''; $name = $null
                foreach ($line in [IO.File]::ReadLines($reg)) {
                    if ($line.StartsWith('[')) { $key = $line.Trim('[', ']'); $all[$key] = ''; $name = $null }
                    elseif ($line.StartsWith('"') -or $line.StartsWith('@')) {
                        $cut = $line.IndexOf('=', [Math]::Max(1, $line.IndexOf('"', 1)))
                        if ($cut -gt 0) { $name = $key + ' | ' + $line.Substring(0, $cut).Trim('"'); $all[$name] = $line.Substring($cut + 1) }
                    }
                    elseif ($name -and $line.StartsWith('  ')) { $all[$name] += $line.Trim() }
                }
            }
            Remove-Item -LiteralPath $reg
            foreach ($s in @(Get-Service -ErrorAction SilentlyContinue)) { $all["SD $($s.Name)"] = ((& "$env:SystemRoot\System32\sc.exe" sdshow $s.Name) -join '').Trim() }
            foreach ($n in 'wuauserv', 'BITS', 'UsoSvc', 'WaaSMedicSvc', 'DoSvc', 'InstallService', 'PushToInstall', 'TrustedInstaller') {
                foreach ($k in "HKLM:\SYSTEM\CurrentControlSet\Services\$n", "HKLM:\SYSTEM\CurrentControlSet\Services\$n\Parameters") {
                    $all["ACL $k"] = try { $a = Get-Acl -LiteralPath $k -ErrorAction Stop; $a.Sddl } catch { "unreadable: $($_.Exception.Message)" }
                }
                $all["SVC $n"] = try { "$((Get-Service -Name $n -ErrorAction Stop).StartType)" } catch { 'missing' }
            }
            foreach ($k in 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate', 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU', 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options') {
                if (Test-Path -LiteralPath $k) { $all["ACL $k"] = (Get-Acl -LiteralPath $k).Sddl }
            }
            foreach ($t in @(Get-ScheduledTask -TaskPath '\Microsoft\Windows\WindowsUpdate\*', '\Microsoft\Windows\UpdateOrchestrator\*', '\Microsoft\Windows\WaaSMedic\*', '\Microsoft\Windows\InstallService\*' -ErrorAction SilentlyContinue)) {
                $all["TASK $($t.TaskPath)$($t.TaskName)"] = [string]($t.State -ne 'Disabled')
                $all["TASKACL $($t.TaskPath)$($t.TaskName)"] = try { (Get-Acl -LiteralPath "$env:SystemRoot\System32\Tasks$($t.TaskPath)$($t.TaskName)" -ErrorAction Stop).Sddl } catch { 'unreadable' }
            }
            foreach ($f in @(Get-ChildItem -LiteralPath "$env:SystemRoot\System32" -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^(wu|uso|mus|waas|sih|remsh|eos|mousocore|upfc|installagent|qmgr|dosvc|usosvc)' })) {
                $all["FILE $($f.Name)"] = "$($f.Length) $((Get-Acl -LiteralPath $f.FullName).Sddl)"
            }
            $all
        }
        function Show-Difference([string]$Title, $Old, $New) {
            Note "=== $Title $(Get-Date -Format 'HH:mm:ss')"
            foreach ($k in @(@($Old.Keys) + @($New.Keys) | Sort-Object -Unique)) {
                if ($k -match 'Diagnostics|\\Tracing|DeliveryOptimization\\(Usage|Config)|\\Prefetcher|SRUM|\\Notifications\\Data|\\bam\\|EventLog|\\Tcpip\\Parameters\\|\\W32Time\\|AppModel|\\Appx|StateRepository|\\Schedule\\TaskCache\\Tasks\\.*DynamicInfo') { continue }
                if (-not $New.ContainsKey($k)) { Note "gone    $k = $($Old[$k])" }
                elseif (-not $Old.ContainsKey($k)) { Note "new     $k = $($New[$k])" }
                elseif ($Old[$k] -ne $New[$k]) { Note "changed $k`n     from $($Old[$k])`n     to   $($New[$k])" }
            }
        }
        function Invoke-Wub([string]$Arguments) {
            $clock = [Diagnostics.Stopwatch]::StartNew()
            $p = Start-Process -FilePath $exe -ArgumentList $Arguments -PassThru -WindowStyle Hidden
            $ended = $p.WaitForExit(90000)
            Note "run $Arguments : ended=$ended exit=$(if ($ended) { $p.ExitCode }) in $([int]$clock.Elapsed.TotalSeconds) s"
            if (-not $ended) { Note "window: $($p.MainWindowTitle)"; $p.Kill() }
            Start-Sleep -Seconds 4
        }

        $zip = Join-Path $work 'wub.zip'
        Invoke-WebRequest -Uri 'https://www.sordum.org/files/downloads.php?st-windows-update-blocker' -UseBasicParsing -TimeoutSec 90 -OutFile $zip
        Note "zip $((Get-FileHash -LiteralPath $zip).Hash)"
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $folder = Join-Path $work 'tool'
        [IO.Compression.ZipFile]::ExtractToDirectory($zip, $folder)
        $exe = Join-Path $folder 'Wub\Wub_x64.exe'
        (Get-FileHash -LiteralPath $exe).Hash | Should -Be '187EEEE9E518011DE1B87CFB0ED03E12EA551E9011F0C8DEFDD0E4535E672DA2'
        # Only the settings part, without the languages.
        $ini = Join-Path $folder 'Wub\Wub.ini'
        $text = [IO.File]::ReadAllText($ini)
        [IO.File]::WriteAllText($ini, $text.Substring(0, $text.IndexOf('[Language_')), [Text.Encoding]::Unicode)
        try { Note "defender: $((Get-MpComputerStatus | Select-Object RealTimeProtectionEnabled, AntivirusEnabled | Out-String).Trim())" } catch { Note 'no defender' }
        try { Note ((& "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" -Scan -ScanType 3 -DisableRemediation -File (Split-Path -Parent $exe) 2>&1 | Out-String)) } catch { Note "scan: $($_.Exception.Message)" }

        $before = Get-State
        Start-Sleep -Seconds 30
        $idle = Get-State
        Show-Difference 'what changes by itself in half a minute' $before $idle

        Invoke-Wub '/D /P'
        $off = Get-State
        Show-Difference 'after /D /P' $idle $off
        try { Set-Service -Name wuauserv -StartupType Manual -ErrorAction Stop; Note 'wuauserv could be set to Manual by an administrator' } catch { Note "wuauserv refused Manual: $($_.Exception.Message)" }
        try { Start-Service -Name wuauserv -ErrorAction Stop; Note 'wuauserv could be started' } catch { Note "wuauserv refused to start: $($_.Exception.Message)" }
        try { $s = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher(); [void]$s.Search('IsInstalled=0'); Note 'a search for updates worked' } catch { Note "a search for updates failed: $($_.Exception.Message)" }

        Note "our own switch, on top: $((Invoke-EuTweak -Id 'windows-update' -Way Apply | Out-String).Trim())"
        $from = Get-Date
        for ($i = 0; $i -lt 8; $i++) {
            Start-Sleep -Seconds 60
            Note "$(Get-Date -Format 'HH:mm:ss') not kept: $(@(Test-EuTweak -Id 'windows-update' -Way Apply) -join ', ')"
        }
        foreach ($e in @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 7040; StartTime = $from } -ErrorAction SilentlyContinue)) { Note "by $($e.UserId): $($e.Message)" }

        Invoke-Wub '/E'
        Note "our own way back, after /E: $((Invoke-EuTweak -Id 'windows-update' -Way Default | Out-String).Trim())"
        Note "not normal: $(@(Test-EuTweak -Id 'windows-update' -Way Default) -join ', ')"
        Start-Sleep -Seconds 5
        Show-Difference 'at the end, compared with the start' $idle (Get-State)
        try { Note "threats: $((Get-MpThreatDetection | Out-String).Trim())" } catch { Note 'no threats list' }
        foreach ($f in @(Get-ChildItem -LiteralPath $folder -Recurse -File -Force)) { Note "in its folder: $($f.FullName) $($f.Length)" }
        Remove-Item -LiteralPath $work -Recurse -Force
        Remove-Variable Eu -Scope Global
    }
}
