# Nothing left behind: the temp folders, the profile and the registry before and after using the app.
# Changes one setting for real, so it only runs on GitHub's Windows machines.

BeforeDiscovery {
    $script:canChange = $env:GITHUB_ACTIONS -eq 'true' -and [Environment]::OSVersion.Platform -eq 'Win32NT'
}

BeforeAll {
    # Shows in the log right away, so a stuck run says where it is.
    function Write-Mark([string]$Text) { Write-Host "$(Get-Date -Format HH:mm:ss) $Text" }
    function Get-FileList {
        $all = New-Object System.Collections.Generic.HashSet[string]([StringComparer]::OrdinalIgnoreCase)
        foreach ($root in $env:USERPROFILE, "$env:SystemRoot\Temp", $env:ProgramData, $env:PUBLIC) {
            # A link is listed, but not followed: on Windows Server 2022 one in ProgramData leads back to ProgramData.
            $todo = New-Object System.Collections.Generic.Stack[string]
            $todo.Push($root)
            while ($todo.Count) {
                try {
                    foreach ($item in (New-Object IO.DirectoryInfo $todo.Pop()).EnumerateFileSystemInfos()) {
                        [void]$all.Add($item.FullName)
                        if (($item.Attributes -band [IO.FileAttributes]::Directory) -and -not ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $todo.Push($item.FullName) }
                    }
                }
                catch { Write-Verbose $_.Exception.Message }
            }
            Write-Mark "$root listed, $($all.Count) so far"
        }
        foreach ($item in @(Get-ChildItem -LiteralPath "$env:SystemDrive\" -Force)) { [void]$all.Add($item.FullName) }
        , $all
    }

    # "key | name" with its data, for every value below the keys the app could reach.
    function Get-RegistryList {
        $all = @{}
        $file = Join-Path $script:work 'export.reg'
        foreach ($root in 'HKCU', 'HKLM\SOFTWARE\Policies', 'HKLM\SOFTWARE\Microsoft\Windows', 'HKLM\SOFTWARE\Microsoft\Windows NT') {
            & "$env:SystemRoot\System32\reg.exe" export $root $file /y 2>&1 | Out-Null
            $key = ''
            foreach ($line in [IO.File]::ReadLines($file)) {
                if ($line.StartsWith('[')) { $key = $line.Trim('[', ']'); $all[$key] = '' }
                elseif ($line.StartsWith('"') -or $line.StartsWith('@')) {
                    $cut = $line.IndexOf('=', [Math]::Max(1, $line.IndexOf('"', 1)))
                    if ($cut -gt 0) { $all[$key + ' | ' + $line.Substring(0, $cut).Trim('"')] = $line.Substring($cut + 1) }
                }
            }
            [IO.File]::Delete($file)
        }
        foreach ($k in @(Get-ChildItem -LiteralPath 'HKLM:\SOFTWARE')) { $all["HKEY_LOCAL_MACHINE\SOFTWARE\$($k.PSChildName)"] = '' }
        $all
    }
}

Describe 'Nothing left behind' -Skip:(-not $canChange) {
    BeforeAll {
        # Outside every folder that is compared.
        $script:work = Join-Path $env:EZUTIL_OUT 'leftovers'
        New-Item -ItemType Directory -Path $script:work -Force | Out-Null
        $script:mouse = 'HKCU:\Control Panel\Mouse'
        $script:names = 'MouseSpeed', 'MouseThreshold1', 'MouseThreshold2'
        $script:first = Get-ItemProperty -LiteralPath $script:mouse
        # Start from the Windows default, so the change shows.
        $default = @{ MouseSpeed = '1'; MouseThreshold1 = '6'; MouseThreshold2 = '10' }
        foreach ($n in $script:names) { Set-ItemProperty -LiteralPath $script:mouse -Name $n -Value $default[$n] }

        $files = Get-FileList
        $values = Get-RegistryList
        $log = Join-Path $script:work 'app.txt'
        $began = Get-Date
        # Not with -Wait: that also waits for every program the app started, for as long as it runs.
        $app = Start-Process -FilePath "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -PassThru -NoNewWindow -RedirectStandardOutput $log -ArgumentList @(
            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-File', ('"' + (Join-Path $PSScriptRoot 'leftovers.ps1') + '"'))
        # Without this, PowerShell 5.1 has no exit code later.
        [void]$app.Handle
        $script:inTime = $app.WaitForExit(360000)
        Start-Sleep -Seconds 2
        $script:running = @(Get-CimInstance Win32_Process -Filter "ParentProcessId = $($app.Id)" | Where-Object { $_.CreationDate -ge $began } |
                ForEach-Object { "$($_.Name): $($_.CommandLine)" })
        Write-Mark "The app ended in time: $script:inTime. Still running: $($script:running -join '; ')"
        if (-not $script:inTime) { Stop-Process -Id $app.Id -Force; [void]$app.WaitForExit(10000) }
        $script:run = $app
        $script:log = [IO.File]::ReadAllText($log)
        Write-Mark $script:log
        # Crash and error reports Windows wrote in the meantime, by any program.
        $script:crashes = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000, 1001, 1002, 1026; StartTime = $began } -ErrorAction SilentlyContinue |
                ForEach-Object { "$($_.ProviderName): $($_.Message -replace '\s+', ' ')" })
        $filesAfter = Get-FileList
        $valuesAfter = Get-RegistryList

        $script:newFiles = @($filesAfter | Where-Object { -not $files.Contains($_) } | Sort-Object)
        # Who made each new temp file: its owner and how it begins. Read now, because some vanish again by themselves.
        $me = [Security.Principal.WindowsIdentity]::GetCurrent().Name
        $script:others = @{}
        $about = @(foreach ($path in @($script:newFiles | Where-Object { $_ -match '\\Temp\\' -and $_ -notmatch '\\Packages\\' })) {
                $owner = 'unknown'
                $text = ''
                try {
                    $owner = (Get-Acl -LiteralPath $path -ErrorAction Stop).Owner
                    if (Test-Path -LiteralPath $path -PathType Leaf) { $text = (Get-Content -LiteralPath $path -TotalCount 40 -ErrorAction Stop) -join ' ' }
                }
                catch { $text = "Not readable: $($_.Exception.Message)" }
                if ($text.Length -gt 1500) { $text = $text.Substring(0, 1500) }
                # Windows writes this report when a program fails, with the number of that program in the name. It is
                # someone else's only when the number, the owner and the text all say so.
                if ($path -match '\\Windows\\Temp\\FailureReportMetadata_(\d+)\.txt$' -and [int]$Matches[1] -ne $app.Id -and [int]$Matches[1] -ne $PID -and
                    $owner -eq 'NT AUTHORITY\SYSTEM' -and $text -notlike 'Not readable*' -and $text -notmatch 'powershell|ez.?util') { $script:others[$path] = $true }
                "$path | owner $owner | $text"
            })
        foreach ($line in $about) { Write-Mark $line }
        Write-Mark "This test is $me, program $PID. The app was program $($app.Id)."
        $script:newValues = @(foreach ($k in $valuesAfter.Keys) {
                if (-not $values.ContainsKey($k)) { "new: $k = $($valuesAfter[$k])" }
                elseif ($values[$k] -ne $valuesAfter[$k]) { "changed: $k = $($valuesAfter[$k])" }
            }) + @(foreach ($k in $values.Keys) { if (-not $valuesAfter.ContainsKey($k)) { "gone: $k" } }) | Sort-Object
        [IO.File]::WriteAllLines((Join-Path $env:EZUTIL_OUT 'leftovers.txt'), [string[]](@('FILES') + $script:newFiles + @('', 'REGISTRY') + $script:newValues + @('', 'NEW TEMP FILES') + $about + @('', 'ERROR REPORTS') + $script:crashes))
    }
    AfterAll {
        foreach ($n in $script:names) { Set-ItemProperty -LiteralPath $script:mouse -Name $n -Value $script:first.$n }
        Remove-Item -LiteralPath $script:work -Recurse -Force
    }

    It 'uses the app from start to finish' {
        $script:inTime | Should -BeTrue -Because "it has to end within six minutes. $script:log"
        $script:run.ExitCode | Should -Be 0 -Because $script:log
    }

    It 'leaves no program running' {
        $script:running | Should -BeNullOrEmpty
    }

    It 'changes the setting that was picked' {
        foreach ($n in $script:names) { (Get-ItemProperty -LiteralPath $script:mouse).$n | Should -Be '0' }
    }

    # Windows is always busy with its own files and keys, above all on a fresh machine. So these two
    # look at the places a script can write to, and leftovers.txt lists everything else to read by eye.
    It 'does not crash' {
        $script:run.ExitCode | Should -Be 0
        @($script:crashes | Where-Object { $_ -match 'powershell|ez.?util' }) | Should -BeNullOrEmpty
    }

    It 'leaves no file or folder' {
        $me = [regex]::Escape($env:USERPROFILE)
        $found = @($script:newFiles | Where-Object { -not $script:others[$_] } | Where-Object {
                $_ -match 'ez.?util' -or
                # Temp folders. wsu*.tmp is Windows' own store and update service. WER\Temp is where Windows
                # writes error reports of any program; "does not crash" checks that none is ours. NotifyIcon is the
                # picture of a message next to the clock, here from Windows Security. This app has no such icon.
                ($_ -match '\\Temp\\' -and $_ -notmatch '\\(Packages|Windows\\WER)\\' -and $_ -notmatch '\\(wsu[0-9A-F]+\.tmp|NotifyIconGeneratedAumid_\d+\.png)$') -or
                # The top of the drive, the public folders, and the person's own folders.
                $_ -match '^.:\\[^\\]+$' -or $_ -match '^.:\\Users\\Public\\' -or $_ -match "^$me\\(?!AppData(\\|$))" -or
                # A new folder of its own next to the other programs. Firefox and the Start menu made these two.
                ($_ -match '\\(AppData\\(Local|LocalLow|Roaming)|ProgramData)\\[^\\]+$' -and $_ -notmatch '\\(Mozilla|PlaceholderTileLogoFolder)$') -or
                # What installing PowerShell modules leaves.
                $_ -match '\\(PackageManagement|PowerShellGet)(\\|$)'
            })
        $found | Should -BeNullOrEmpty
    }

    It 'changes nothing else in the registry' {
        # Every value the app can write: all tweaks, and what the other parts use for a moment.
        $own = @{}
        foreach ($a in @((Get-Content (Join-Path (Split-Path -Parent $PSScriptRoot) 'config/tweaks.json') -Raw | ConvertFrom-Json).tweaks | ForEach-Object { $_.actions })) {
            if ($a.type -like 'registry*') { $own[($a.path -replace '^HKCU:', 'HKEY_CURRENT_USER' -replace '^HKLM:', 'HKEY_LOCAL_MACHINE') + ' | ' + $a.name] = 1 }
        }
        $own['HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore | SystemRestorePointCreationFrequency'] = 1
        # Windows installs and updates its own Store apps at any moment, and lists each one here. This app only
        # changes the mouse in this test, and never writes to this list.
        $store = '\\Software\\RegisteredApplications(\\PackagedApps)?( = $| \| [^=]+ = "Software\\\\Classes\\\\Local Settings\\\\.+\\\\Repository\\\\Packages\\\\Microsoft\.)'
        $found = @($script:newValues | Where-Object {
                $place = $_ -replace '^(new|changed|gone): ' -replace ' = .*$'
                $own.ContainsKey($place) -or $_ -match 'ez.?util' -or
                $_ -match 'StateFlags0777|EdgeUpdateDev|\\(User )?Shell Folders( |$)|OverlayTestMode' -or
                # Policies, and any key that is not Microsoft's. Firefox is on the test machine, and its own
                # scheduled task can write its key at any moment.
                $place -match '^HKEY_LOCAL_MACHINE\\SOFTWARE\\(Policies\\|[^\\]+$)' -or
                ($place -match '^HKEY_CURRENT_USER\\(?!Software\\(Classes|Microsoft|Mozilla)(\\| |$))' -and $_ -notmatch $store)
            })
        $picked = '\\Control Panel\\Mouse \| Mouse(Speed|Threshold[12]) = "0"$'
        @($found | Where-Object { $_ -match $picked }).Count | Should -Be 3
        @($found | Where-Object { $_ -notmatch $picked }) | Should -BeNullOrEmpty
    }
}
