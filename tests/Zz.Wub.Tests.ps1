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
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist/easy-util.lib.ps1')
        Initialize-Eu
        $global:Eu.Restore = 'declined'
        $file = Join-Path $env:EASYUTIL_OUT 'wub.txt'
        function Note([string]$Text) { Add-Content -LiteralPath $file -Value $Text; Write-Host $Text }
        function Show-State([string]$Title) {
            Note "=== $Title $(Get-Date -Format 'HH:mm:ss')"
            foreach ($n in 'wuauserv', 'BITS', 'UsoSvc', 'WaaSMedicSvc', 'DoSvc', 'InstallService') {
                $s = Get-Service -Name $n -ErrorAction SilentlyContinue
                if (-not $s) { Note "$n missing"; continue }
                $sd = ((& "$env:SystemRoot\System32\sc.exe" sdshow $n) -join '').Trim()
                $acl = try { (Get-Acl -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\$n").Sddl } catch { "no: $($_.Exception.Message)" }
                $values = try { (Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\$n").PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' -and $_.Name -notlike 'Failure*' } | ForEach-Object { "$($_.Name)=$($_.Value)" } } catch { 'unreadable' }
                Note "$n $($s.Status) $($s.StartType)`n   sd  $sd`n   acl $acl`n   val $($values -join '; ')"
            }
            foreach ($k in 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate', 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU') {
                if (Test-Path -LiteralPath $k) { Note "$k $((Get-ItemProperty -LiteralPath $k | Out-String).Trim() -replace '\s*\r?\n\s*', '; ')" }
            }
        }
        function Get-Wub([string]$Folder) {
            @(Get-ChildItem -LiteralPath $Folder -Recurse -Force -ErrorAction SilentlyContinue | Where-Object { -not $_.PSIsContainer })
        }
        $winget = Get-EuWinget
        Note (((& $winget show --id sordum.WindowsUpdateBlocker -e --source winget --accept-source-agreements --disable-interactivity) | Out-String))
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $out = & $winget install --id sordum.WindowsUpdateBlocker -e --source winget --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1 | Out-String
        Note "winget install exit $LASTEXITCODE in $([int]$clock.Elapsed.TotalSeconds) s`n$out"
        $exe = $null
        foreach ($base in "$env:LOCALAPPDATA\Microsoft\WinGet", "$env:ProgramFiles\WinGet", "${env:ProgramFiles(x86)}\WinGet") {
            foreach ($f in (Get-Wub $base)) {
                Note "$($f.FullName) $($f.Length) $((Get-FileHash -LiteralPath $f.FullName).Hash) sign=$((Get-AuthenticodeSignature -LiteralPath $f.FullName).Status) link=$($f.LinkType)"
                if ($f.Name -eq 'Wub_x64.exe' -and $f.FullName -match 'Packages') { $exe = $f.FullName }
                if ($f.Name -eq 'Wub.ini') { Note ([IO.File]::ReadAllText($f.FullName)) }
            }
        }
        foreach ($u in 'https://www.sordum.org/files/downloads.php?st-windows-update-blocker', 'https://www.sordum.org/files/download/windows-update-blocker/Wub.zip') {
            try {
                $r = Invoke-WebRequest -Uri $u -UseBasicParsing -TimeoutSec 60
                Note "direct $u : $($r.StatusCode) $($r.Headers['Content-Type']) $($r.RawContentLength)"
            }
            catch { Note "direct $u : $($_.Exception.Message)" }
        }
        try { Note ((& "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" -Scan -ScanType 3 -DisableRemediation -File (Split-Path -Parent $exe) 2>&1 | Out-String)) } catch { Note "scan: $($_.Exception.Message)" }
        Note "exe: $exe"
        $exe | Should -Not -BeNullOrEmpty

        Show-State 'before'
        foreach ($arguments in '/D /P', '/E', '/D /P') {
            $clock.Restart()
            $p = Start-Process -FilePath $exe -ArgumentList $arguments -PassThru
            $ended = $p.WaitForExit(60000)
            Note "run $arguments : ended=$ended exit=$(if ($ended) { $p.ExitCode }) in $($clock.Elapsed.TotalSeconds) s"
            if (-not $ended) { $p.Kill() }
            Start-Sleep -Seconds 5
            Show-State "after $arguments"
        }
        foreach ($n in 'wuauserv') {
            try { Set-Service -Name $n -StartupType Manual -ErrorAction Stop; Note "$n could be set to Manual by an administrator" } catch { Note "$n refused Manual: $($_.Exception.Message)" }
            try { Start-Service -Name $n -ErrorAction Stop; Note "$n could be started" } catch { Note "$n refused to start: $($_.Exception.Message)" }
        }
        try { $s = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher(); [void]$s.Search('IsInstalled=0'); Note 'a search for updates worked' } catch { Note "a search for updates failed: $($_.Exception.Message)" }
        Note "our own switch, on top: $((Invoke-EuTweak -Id 'windows-update' -Way Apply | Out-String).Trim())"
        Note "not kept: $(@(Test-EuTweak -Id 'windows-update' -Way Apply) -join ', ')"
        $from = Get-Date
        for ($i = 0; $i -lt 8; $i++) {
            Start-Sleep -Seconds 60
            Note "$(Get-Date -Format 'HH:mm:ss') not kept: $(@(Test-EuTweak -Id 'windows-update' -Way Apply) -join ', ')"
        }
        foreach ($e in @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 7040; StartTime = $from } -ErrorAction SilentlyContinue)) { Note "by $($e.UserId): $($e.Message)" }
        Show-State 'eight minutes later'
        Note "our own way back, without /E: $((Invoke-EuTweak -Id 'windows-update' -Way Default | Out-String).Trim())"
        $p = Start-Process -FilePath $exe -ArgumentList '/E' -PassThru
        [void]$p.WaitForExit(60000)
        Note "our own way back, after /E: $((Invoke-EuTweak -Id 'windows-update' -Way Default | Out-String).Trim())"
        Note "not normal: $(@(Test-EuTweak -Id 'windows-update' -Way Default) -join ', ')"
        Show-State 'at the end'
        Note ((& $winget uninstall --id sordum.WindowsUpdateBlocker -e --silent --disable-interactivity 2>&1 | Out-String))
        foreach ($base in "$env:LOCALAPPDATA\Microsoft\WinGet", "$env:ProgramFiles\WinGet") { foreach ($f in (Get-Wub $base)) { Note "left: $($f.FullName)" } }
        Remove-Variable Eu -Scope Global
    }
}
