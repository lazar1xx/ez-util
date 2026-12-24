# Windows Update Blocker, a free tool by Sordum (sordum.org), keeps other programs from switching the
# update services back on. It is not part of this app: it is downloaded from its makers, compared with
# the exact version that was tested, run once and deleted again.

function Get-EuBlockerInfo {
    @{
        Url = 'https://www.sordum.org/files/downloads.php?st-windows-update-blocker'
        File = 'Wub_x64.exe'
        Size = 961600
        Hash = '187EEEE9E518011DE1B87CFB0ED03E12EA551E9011F0C8DEFDD0E4535E672DA2'
    }
}

# A folder only administrators can write to, so nothing can be swapped between the check and the start.
function New-EuGuardedFolder {
    $path = Join-Path "$env:SystemRoot\Temp" ('EZUtil-' + [guid]::NewGuid().ToString('N'))
    $rules = New-Object Security.AccessControl.DirectorySecurity
    $rules.SetSecurityDescriptorSddlForm('O:BAD:P(A;OICI;FA;;;BA)(A;OICI;FA;;;SY)')
    [void][IO.Directory]::CreateDirectory($path, $rules)
    $path
}

# An antivirus can still be looking at the program just after it ended, so this tries for ten seconds.
function Remove-EuGuardedFolder {
    param([Parameter(Mandatory = $true)][string]$Path)
    Invoke-EuWrite -Kind file -Target 'delete the temporary folder' -Do {
        for ($i = 0; $i -lt 20 -and (Test-Path -LiteralPath $Path); $i++) {
            if ($i) { Start-Sleep -Milliseconds 500 }
            try { [IO.Directory]::Delete($Path, $true) }
            catch { Write-Verbose "Could not delete ${Path} yet: $($_.Exception.Message)" }
        }
    }
}

# The program out of the downloaded zip, as bytes. Anything but the tested version is an error.
function Get-EuBlockerProgram {
    param([Parameter(Mandatory = $true)][string]$Zip)
    $info = Get-EuBlockerInfo
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $archive = $null
    try {
        try { $archive = [IO.Compression.ZipFile]::OpenRead($Zip) }
        catch { throw 'its website did not give the file' }
        $entry = @($archive.Entries | Where-Object { $_.Name -eq $info.File })
        if ($entry.Count -ne 1 -or $entry[0].Length -ne $info.Size) { throw 'the download is not the version this app knows' }
        $memory = New-Object IO.MemoryStream
        $stream = $entry[0].Open()
        try { $stream.CopyTo($memory) } finally { $stream.Dispose() }
        $bytes = $memory.ToArray()
    }
    finally { if ($archive) { $archive.Dispose() } }
    $sha = [Security.Cryptography.SHA256]::Create()
    try { $hash = [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-', '') } finally { $sha.Dispose() }
    if ($hash -ne $info.Hash) { throw 'the download is not the version this app knows' }
    , $bytes
}

# Only the lock, and only on the four services this app already turns off. With the settings its makers
# ship, the tool also blocks downloads of the Store and Xbox, points Windows to an update server that does
# not exist and loosens the rights of an unrelated service. All of that is left out here.
function Get-EuBlockerSetting {
    @'
[Main]
Language=Auto
LastSelected=1
SetTaskScheduler=0
SetRegNoAutoUpdate=0
SetRegNoTrayIcon=0
SetImagePath=0
ProcessBlockOptions=0
ProcessCloseOptions=0

[Service_List]
wuauserv=3,4
UsoSvc=2,4
BITS=3,4
WaaSMedicSvc=3,4
'@
}

# Downloads the tool, checks it, runs it once and deletes it. Says why it did not work, or nothing.
function Invoke-EuUpdateBlocker {
    $label = 'Windows Update Blocker from sordum.org'
    if ($global:Eu.Preview) {
        Invoke-EuWrite -Kind download -Target $label
        Invoke-EuWrite -Kind native -Target "$label, /D /P"
        return
    }
    $info = Get-EuBlockerInfo
    $folder = $null
    try {
        $folder = Invoke-EuWrite -Kind file -Target 'a temporary folder for administrators only' -Do { New-EuGuardedFolder }
        $zip = Join-Path $folder 'wub.zip'
        $program = Join-Path $folder $info.File
        try {
            Invoke-EuWrite -Kind download -Target $label -Do {
                $ProgressPreference = 'SilentlyContinue'
                Invoke-WebRequest -Uri $info.Url -UseBasicParsing -TimeoutSec 60 -OutFile $zip -ErrorAction Stop
            }
        }
        catch { throw 'its website could not be reached' }
        $bytes = Get-EuBlockerProgram -Zip $zip
        Invoke-EuWrite -Kind file -Target $program -Do {
            [IO.File]::WriteAllBytes($program, $bytes)
            [IO.File]::WriteAllText((Join-Path $folder 'Wub.ini'), (Get-EuBlockerSetting), [Text.Encoding]::Unicode)
        }
        [void](Invoke-EuTool -File $program -Arguments '/D', '/P' -Target "$label, /D /P" -TimeoutSec 120 -ExpectSec 20)
        $locked = @(Get-EuLockedService)
        if (@('wuauserv', 'BITS', 'UsoSvc' | Where-Object { $locked -notcontains $_ }).Count) { throw 'it ran, but the services are not locked' }
    }
    catch {
        $why = Get-EuBlockText $_.Exception
        if ($why) { return 'your antivirus or Windows stopped it' }
        $_.Exception.Message
    }
    finally {
        if ($folder) { Remove-EuGuardedFolder -Path $folder }
    }
}

# --- The way back. It needs no download: these are our own steps. ---

# What each service is on a normal PC. The last two are only locked by the tool itself, when someone
# used it without this app.
function Get-EuLockable {
    [ordered]@{ wuauserv = 'Manual'; BITS = 'Manual'; UsoSvc = 'Automatic'; WaaSMedicSvc = 'Manual'; DoSvc = 'Automatic'; InstallService = 'Manual' }
}

# The services that are locked now.
function Get-EuLockedService {
    foreach ($name in (Get-EuLockable).Keys) {
        if ((Get-EuRegistryValue -Path "HKLM:\SYSTEM\CurrentControlSet\Services\$name" -Name 'WubLock').Exists) { $name }
    }
}

function Add-EuPrivilegeType {
    if ('EuNative.Privilege' -as [type]) { return }
    Add-Type -Namespace EuNative -Name Privilege -MemberDefinition @'
[DllImport("kernel32.dll")] static extern System.IntPtr GetCurrentProcess();
[DllImport("kernel32.dll")] static extern bool CloseHandle(System.IntPtr handle);
[DllImport("advapi32.dll", SetLastError = true)] static extern bool OpenProcessToken(System.IntPtr process, uint access, out System.IntPtr token);
[DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern bool LookupPrivilegeValue(string system, string name, out long id);
[DllImport("advapi32.dll", SetLastError = true)] static extern bool AdjustTokenPrivileges(System.IntPtr token, bool none, ref State state, int size, System.IntPtr old, System.IntPtr oldSize);
[StructLayout(LayoutKind.Sequential, Pack = 1)] struct State { public int Count; public long Id; public int Attributes; }
// Switches one right of this program on or off, such as the right to take over a registry key.
public static bool Set(string name, bool on) {
    System.IntPtr token;
    if (!OpenProcessToken(GetCurrentProcess(), 0x28, out token)) return false;
    try {
        State state = new State(); state.Count = 1; state.Attributes = on ? 2 : 0;
        if (!LookupPrivilegeValue(null, name, out state.Id)) return false;
        return AdjustTokenPrivileges(token, false, ref state, 0, System.IntPtr.Zero, System.IntPtr.Zero) && Marshal.GetLastWin32Error() == 0;
    }
    finally { CloseHandle(token); }
}
'@
}

# Gives a registry key below HKLM the rights of the key above it again, as Windows had it, with the keys
# inside. The lock never changes a key inside that has only rights of its own, so that one stays as it is.
function Reset-EuKeyRight {
    param([Parameter(Mandatory = $true)][string]$Path, [switch]$Inside)
    $rights = [Security.AccessControl.RegistryRights]
    $write = [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree
    $read = [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadSubTree
    $sid = [Security.Principal.SecurityIdentifier]
    $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($Path, $read, $rights::ReadPermissions -bor $rights::ReadKey)
    if (-not $key) { return }
    try {
        $old = $key.GetAccessControl('Access, Owner')
        $names = @($key.GetSubKeyNames())
    }
    finally { $key.Close() }
    if ($Inside -and $old.AreAccessRulesProtected) { return }

    $owner = $old.GetOwner($sid)
    $mine = New-Object Security.AccessControl.RegistrySecurity
    $mine.SetOwner((New-Object Security.Principal.SecurityIdentifier 'S-1-5-32-544'))
    $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($Path, $write, $rights::TakeOwnership)
    try { $key.SetAccessControl($mine) } finally { $key.Close() }
    try {
        $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($Path, $write, $rights::ChangePermissions -bor $rights::ReadPermissions)
        try {
            $new = $key.GetAccessControl('Access')
            $new.SetAccessRuleProtection($false, $false)
            if (-not $Inside) { foreach ($rule in @($new.GetAccessRules($true, $false, $sid))) { $new.RemoveAccessRuleSpecific($rule) } }
            $key.SetAccessControl($new)
        }
        finally { $key.Close() }
    }
    finally {
        $back = New-Object Security.AccessControl.RegistrySecurity
        $back.SetOwner($owner)
        $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($Path, $write, $rights::TakeOwnership)
        try { $key.SetAccessControl($back) } finally { $key.Close() }
    }
    foreach ($name in $names) { Reset-EuKeyRight -Path "$Path\$name" -Inside }
}

# Takes the lock off, so the switch can change the services again. Does nothing when there is no lock.
function Unlock-EuUpdateService {
    $locked = @(Get-EuLockedService)
    if (-not $locked.Count) { return }
    Invoke-EuWrite -Kind registry -Target "take the lock off $($locked -join ', ')" -Do {
        Add-EuPrivilegeType
        $needed = 'SeTakeOwnershipPrivilege', 'SeRestorePrivilege'
        try {
            foreach ($name in $needed) { if (-not [EuNative.Privilege]::Set($name, $true)) { throw 'Windows did not allow taking the lock off.' } }
            foreach ($name in $locked) { Reset-EuKeyRight -Path "SYSTEM\CurrentControlSet\Services\$name" }
        }
        finally { foreach ($name in $needed) { [void][EuNative.Privilege]::Set($name, $false) } }
    }
    $normal = Get-EuLockable
    foreach ($name in $locked) {
        Remove-EuRegistryValue -Path "HKLM:\SYSTEM\CurrentControlSet\Services\$name" -Name 'WubLock'
        # The switch itself takes care of the first three, and Repair-EuUpdateDefault of the fourth.
        if ($name -in 'DoSvc', 'InstallService') { Invoke-EuWrite -Kind service -Target "$name startup $($normal[$name])" -Do { Set-Service -Name $name -StartupType $normal[$name] -ErrorAction Stop } }
    }
}

# Someone may have used the tool without this app. Then more than the lock is changed, and only the tool
# knows all of it.
function Get-EuBlockerLeftover {
    $server = Get-EuRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Name 'WUServer'
    if ([string]$server.Value -eq 'localserver.localdomain.wsus') { 'Windows Update Blocker was also used without EZ Util on this PC. Open it and pick Enable Updates, or updates stay off.' }
}
