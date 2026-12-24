# An experiment, not part of the checks: what Windows Update Blocker changes, whether /E and our own way
# back undo it, and whether it holds. Runs when the commit message has [wub] in it. Output goes to the log.
param([ValidateSet('diff', 'hold')][string]$What = 'diff')
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true') { throw 'This changes Windows, so it only runs on the test machines.' }
$root = Split-Path -Parent $PSScriptRoot
& (Join-Path $root 'build.ps1') | Out-Null
. (Join-Path $root 'dist/ez-util.lib.ps1')
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072
Initialize-Eu
$global:Eu.Restore = 'declined'
$total = [Diagnostics.Stopwatch]::StartNew()
function Note([string]$Text) { Write-Host ('{0,4}s {1}' -f [int]$total.Elapsed.TotalSeconds, $Text) }
$names = 'wuauserv', 'BITS', 'UsoSvc', 'WaaSMedicSvc', 'DoSvc', 'InstallService', 'PushToInstall', 'TrustedInstaller'

if ($What -eq 'hold') {
    $from = Get-Date
    Note "our own switch: $((Invoke-EuTweak -Id 'windows-update' -Way Apply | Out-String).Trim())"
    Note "the blocker says: [$(Invoke-EuUpdateBlocker)]"
    for ($i = 0; $i -le 8; $i++) {
        Note "not kept: $(@(Test-EuTweak -Id 'windows-update' -Way Apply) -join ', ')"
        if ($i -lt 8) { Start-Sleep -Seconds 60 }
    }
    foreach ($n in $names) { try { $s = Get-Service -Name $n; Note "$n $($s.StartType) $($s.Status)" } catch { Note "$n missing" } }
    foreach ($e in @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 7040; StartTime = $from } -ErrorAction SilentlyContinue)) { Note "$($e.TimeCreated.ToString('HH:mm:ss')) by $($e.UserId): $($e.Message)" }
    exit 0
}

Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.IO; using Microsoft.Win32; using System.Security.AccessControl; using System.Runtime.InteropServices; using Microsoft.Win32.SafeHandles;
public static class EuLook {
    public static void Read(string file, Dictionary<string,string> d) {
        string key = "", name = null;
        foreach (string line in File.ReadLines(file)) {
            if (line.StartsWith("[")) { key = line.Trim('[', ']'); d[key] = ""; name = null; }
            else if (line.StartsWith("\"") || line.StartsWith("@")) {
                int cut = line[0] == '@' ? 1 : line.IndexOf("\"=", 1) + 1;
                if (cut > 0) { name = key + " | " + line.Substring(0, cut).Trim('"'); d[name] = line.Substring(cut + 1); }
            }
            else if (name != null && line.StartsWith("  ")) d[name] += line.Trim();
        }
    }
    public static void Rights(string path, Dictionary<string,string> d) {
        try {
            using (RegistryKey k = Registry.LocalMachine.OpenSubKey(path, RegistryKeyPermissionCheck.ReadSubTree, RegistryRights.ReadPermissions | RegistryRights.ReadKey)) {
                if (k == null) return;
                d["ACL " + path] = k.GetAccessControl(AccessControlSections.Access | AccessControlSections.Owner).GetSecurityDescriptorSddlForm(AccessControlSections.Access | AccessControlSections.Owner);
                foreach (string s in k.GetSubKeyNames()) Rights(path + "\\" + s, d);
            }
        } catch (Exception e) { d["ACL " + path] = "unreadable: " + e.Message; }
    }
    [DllImport("advapi32.dll", CharSet = CharSet.Unicode)]
    static extern int RegQueryInfoKeyW(SafeRegistryHandle k, IntPtr c, IntPtr cl, IntPtr r, IntPtr sk, IntPtr ms, IntPtr mc, IntPtr v, IntPtr mn, IntPtr mv, IntPtr sd, out long time);
    // Every key that was written to since a moment, wherever it is.
    public static void Since(RegistryKey k, string path, long from, List<string> found) {
        long t; if (RegQueryInfoKeyW(k.Handle, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, out t) == 0 && t >= from) found.Add(DateTime.FromFileTimeUtc(t).ToString("HH:mm:ss.f") + " " + path);
        string[] names; try { names = k.GetSubKeyNames(); } catch { return; }
        foreach (string n in names) { try { using (RegistryKey s = k.OpenSubKey(n)) if (s != null) Since(s, path + "\\" + n, from, found); } catch { } }
    }
    public static List<string> Diff(Dictionary<string,string> a, Dictionary<string,string> b, HashSet<string> skip) {
        var o = new List<string>();
        foreach (var p in a) { string v; if (skip != null && skip.Contains(p.Key)) continue; if (!b.TryGetValue(p.Key, out v)) o.Add("gone    " + p.Key + " = " + p.Value); else if (v != p.Value) o.Add("changed " + p.Key + "\n        from " + p.Value + "\n        to   " + v); }
        foreach (var p in b) if (!a.ContainsKey(p.Key) && (skip == null || !skip.Contains(p.Key))) o.Add("new     " + p.Key + " = " + p.Value);
        o.Sort(StringComparer.OrdinalIgnoreCase); return o;
    }
}
'@
$work = Join-Path $env:RUNNER_TEMP 'look'
New-Item -ItemType Directory -Path $work -Force | Out-Null
function Get-State {
    $d = New-Object 'System.Collections.Generic.Dictionary[string,string]'
    foreach ($hive in 'HKLM\SYSTEM\CurrentControlSet\Services', 'HKLM\SOFTWARE\Policies', 'HKLM\SOFTWARE\WOW6432Node\Policies', 'HKLM\SOFTWARE\Microsoft\WindowsUpdate', 'HKLM\SOFTWARE\Microsoft\WindowsSelfHost',
        'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options', 'HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\Image File Execution Options',
        'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Svchost', 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\TaskCache\Tree',
        'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies', 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate', 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
        'HKCU\Software\Policies', 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies', 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run') {
        $file = "$work\x.reg"
        [IO.File]::Delete($file)
        & "$env:SystemRoot\System32\cmd.exe" /d /c "reg.exe export `"$hive`" `"$file`" /y >nul 2>&1"
        if (Test-Path $file) { [EuLook]::Read($file, $d) }
    }
    foreach ($top in 'HKLM:\SOFTWARE', 'HKCU:\Software') { foreach ($k in (Get-Item $top).GetSubKeyNames()) { $d["TOP $top\$k"] = '' } }
    foreach ($n in $names) {
        [EuLook]::Rights("SYSTEM\CurrentControlSet\Services\$n", $d)
        $d["SD $n"] = ((& "$env:SystemRoot\System32\sc.exe" sdshow $n) -join '').Trim()
        $d["SERVICE $n"] = try { [string](Get-Service -Name $n -ErrorAction Stop).StartType } catch { 'missing' }
    }
    [EuLook]::Rights('SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate', $d)
    foreach ($f in 'WaaSMedic.exe', 'WaasMedicAgent.exe', 'Windows10Upgrade.exe', 'Windows10UpgraderApp.exe', 'UpdateAssistant.exe', 'UsoClient.exe', 'remsh.exe', 'EOSnotify.exe', 'SihClient.exe', 'InstallAgent.exe', 'MusNotification.exe', 'MusNotificationUx.exe', 'MoNotificationUx.exe', 'upfc.exe', 'dismHost.exe') {
        [EuLook]::Rights("SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\$f", $d)
    }
    [EuLook]::Rights('SOFTWARE\Microsoft\WindowsUpdate', $d)
    foreach ($t in @(Get-ScheduledTask -TaskPath '\Microsoft\Windows\WindowsUpdate\*', '\Microsoft\Windows\UpdateOrchestrator\*', '\Microsoft\Windows\WaaSMedic\*', '\Microsoft\Windows\InstallService\*' -ErrorAction SilentlyContinue)) {
        $d["TASK $($t.TaskPath)$($t.TaskName)"] = [string]($t.State -ne 'Disabled')
        $d["TASK RIGHTS $($t.TaskPath)$($t.TaskName)"] = try { (Get-Acl -Path "$env:SystemRoot\System32\Tasks$($t.TaskPath)$($t.TaskName)" -ErrorAction Stop).Sddl } catch { 'unreadable' }
    }
    foreach ($f in [IO.Directory]::GetFiles("$env:SystemRoot\System32")) { $d["FILE $f"] = [string](New-Object IO.FileInfo $f).Length }
    Note "looked at $($d.Count) things"
    , $d
}
$quiet = 'Diagnostics|\\Tracing|\\Notifications\\Data|\\bam\\|EventLog|\\W32Time\\|AppModel|\\Appx|StateRepository|DynamicInfo|Windows Defender|\\Perflib|\\Search\\|CloudStore|\\Services\\Tcpip|\\DeviceContainers|DeliveryOptimization\\(Usage|Config)'
function Show-Difference([string]$Title, $Old, $New, $Skip) {
    $all = @([EuLook]::Diff($Old, $New, $Skip) | Where-Object { ($_ -split "`n")[0] -notmatch $quiet })
    Note "=== $Title ($($all.Count))"
    foreach ($line in @($all | Select-Object -First 250)) { Write-Host $line.Substring(0, [Math]::Min($line.Length, 1500)) }
}

$a = Get-State
Start-Sleep -Seconds 20
$b = Get-State
$noise = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($line in [EuLook]::Diff($a, $b, $null)) { [void]$noise.Add((($line -split "`n")[0].Substring(8) -split ' = ')[0]) }
Note "by itself: $($noise.Count)"

$from = [DateTime]::UtcNow.ToFileTimeUtc()
Note "the blocker says: [$(Invoke-EuUpdateBlocker)]"
$found = New-Object System.Collections.Generic.List[string]
[EuLook]::Since([Microsoft.Win32.Registry]::LocalMachine.OpenSubKey('SOFTWARE'), 'SOFTWARE', $from, $found)
[EuLook]::Since([Microsoft.Win32.Registry]::LocalMachine.OpenSubKey('SYSTEM\CurrentControlSet'), 'SYSTEM', $from, $found)
[EuLook]::Since([Microsoft.Win32.Registry]::CurrentUser, 'HKCU', $from, $found)
Note "=== keys written since it started ($($found.Count))"
foreach ($line in @($found | Select-Object -First 200)) { Write-Host $line }
Note "files left in Windows\Temp: $(@(Get-ChildItem "$env:SystemRoot\Temp" -Filter 'EZUtil*').Count)"
Start-Sleep -Seconds 3
$c = Get-State
Show-Difference 'after /D /P' $b $c $noise
foreach ($n in 'wuauserv', 'BITS', 'UsoSvc', 'DoSvc') {
    try { Set-Service -Name $n -StartupType Manual -ErrorAction Stop; Note "$n could be set to Manual by an administrator" } catch { Note "$n refused Manual: $($_.Exception.Message)" }
}
Note "our own way back, on top of the blocker: $((Invoke-EuTweak -Id 'windows-update' -Way Default | Out-String).Trim())"

$folder = New-EuGuardedFolder
$ProgressPreference = 'SilentlyContinue'
Invoke-WebRequest -Uri (Get-EuBlockerInfo).Url -UseBasicParsing -TimeoutSec 60 -OutFile "$folder\w.zip"
[IO.File]::WriteAllBytes("$folder\Wub_x64.exe", (Get-EuBlockerProgram -Zip "$folder\w.zip"))
[IO.File]::WriteAllText("$folder\Wub.ini", (Get-EuBlockerSetting), [Text.Encoding]::Unicode)
$run = Invoke-EuTool -File "$folder\Wub_x64.exe" -Arguments '/E' -TimeoutSec 120 -AnyExit
Note "/E ended with $($run.ExitCode), too slow: $($run.TimedOut), files: $(@(Get-ChildItem $folder).Name -join ', ')"
Start-Sleep -Seconds 3
$e = Get-State
Show-Difference 'after /E, compared with the start' $b $e $noise
Note "our own way back, after /E: $((Invoke-EuTweak -Id 'windows-update' -Way Default | Out-String).Trim())"
Show-Difference 'after /E and our own way back, compared with the start' $b (Get-State) $noise
exit 0
