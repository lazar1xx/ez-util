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
    param([string[]]$Services = @('wuauserv', 'BITS', 'UsoSvc', 'WaaSMedicSvc'))
    $text = @'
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

'@
    $start = @{ Automatic = 2; Manual = 3 }
    $normal = Get-EuLockable
    $text + (@($Services | ForEach-Object { "$_=$($start[$normal[$_]]),4" }) -join "`r`n") + "`r`n"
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
    $ran = $false
    try {
        # Taking the lock off gives these services the rights they get from Windows' own rules. A service with
        # rights of its own would lose those, so that one is never locked. Without the first three it makes no sense.
        $services = @('wuauserv', 'BITS', 'UsoSvc', 'WaaSMedicSvc' | Where-Object { Test-EuUsualRight -Service $_ })
        if (@('wuauserv', 'BITS', 'UsoSvc' | Where-Object { $services -notcontains $_ }).Count) { throw 'this version of Windows guards its update services in its own way' }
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
            [IO.File]::WriteAllText((Join-Path $folder 'Wub.ini'), (Get-EuBlockerSetting -Services $services), [Text.Encoding]::Unicode)
        }
        $ran = $true
        [void](Invoke-EuTool -File $program -Arguments '/D', '/P' -Target "$label, /D /P" -TimeoutSec 120 -ExpectSec 20)
        $locked = @(Get-EuLockedService)
        if (@($services | Where-Object { $locked -notcontains $_ }).Count) { throw 'it did not lock every service' }
        Repair-EuLock
    }
    catch {
        $why = $_.Exception.Message
        if (Get-EuBlockText $_.Exception) { $why = 'your antivirus or Windows stopped it' }
        # Never leave half a lock.
        if ($ran) {
            try { Unlock-EuUpdateService }
            catch { $why += ', and what it did lock is still locked' }
        }
        $why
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

# The rights on the registry key of a service, or nothing when there is no such service.
function Get-EuServiceRight {
    param([Parameter(Mandatory = $true)][string]$Service)
    $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey("SYSTEM\CurrentControlSet\Services\$Service",
        [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadSubTree, [Security.AccessControl.RegistryRights]::ReadPermissions)
    if ($key) { try { $key.GetAccessControl('Access') } finally { $key.Close() } }
}

# True when the service only has the rights that come from the key above it, like on the test machines.
function Test-EuUsualRight {
    param([Parameter(Mandatory = $true)][string]$Service)
    try { $rights = Get-EuServiceRight -Service $Service } catch { return $false }
    [bool]$rights -and -not $rights.AreAccessRulesProtected -and
    -not @($rights.GetAccessRules($true, $false, [Security.Principal.SecurityIdentifier])).Count
}

# The services that are locked now: the tool's own mark, or its read-only rights when it was stopped halfway.
function Get-EuLockedService {
    foreach ($name in (Get-EuLockable).Keys) {
        if ((Get-EuRegistryValue -Path "HKLM:\SYSTEM\CurrentControlSet\Services\$name" -Name 'WubLock').Exists) { $name; continue }
        try { $rights = Get-EuServiceRight -Service $name } catch { $name; continue }
        if (-not $rights -or -not $rights.AreAccessRulesProtected) { continue }
        $canWrite = @($rights.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]) |
                Where-Object { [string]$_.AccessControlType -eq 'Allow' -and ($_.RegistryRights -band [Security.AccessControl.RegistryRights]::SetValue) })
        if (-not $canWrite.Count) { $name }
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

# Gives a registry key below HKLM the rights of the key above it again, with the keys inside.
# A key inside that has only rights of its own was never changed by the lock, so it stays as it is.
function Reset-EuKeyRight {
    param([Parameter(Mandatory = $true)][string]$Path, [switch]$Inside)
    $rights = [Security.AccessControl.RegistryRights]
    $write = [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree
    $read = [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadSubTree
    $sid = [Security.Principal.SecurityIdentifier]
    # On a normal PC the service keys belong to Windows itself (SYSTEM).
    $owner = New-Object Security.Principal.SecurityIdentifier 'S-1-5-18'
    $key = $null
    try { $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($Path, $read, $rights::ReadPermissions) }
    catch [Security.SecurityException] { Write-Verbose "Nobody may read $Path, the tool left it like that." }
    if ($key) {
        try { $old = $key.GetAccessControl('Access, Owner') } finally { $key.Close() }
        if ($Inside) {
            if ($old.AreAccessRulesProtected) { return }
            $owner = $old.GetOwner($sid)
        }
    }

    Set-EuKeyOwner -Path $Path -Owner (New-Object Security.Principal.SecurityIdentifier 'S-1-5-32-544')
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
    finally { Set-EuKeyOwner -Path $Path -Owner $owner }
    foreach ($name in @(Get-EuKeyInside -Path $Path)) { Reset-EuKeyRight -Path "$Path\$name" -Inside }
}

function Set-EuKeyOwner {
    param([string]$Path, [Security.Principal.SecurityIdentifier]$Owner)
    $rules = New-Object Security.AccessControl.RegistrySecurity
    $rules.SetOwner($Owner)
    $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($Path, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, [Security.AccessControl.RegistryRights]::TakeOwnership)
    try { $key.SetAccessControl($rules) } finally { $key.Close() }
}

function Get-EuKeyInside {
    param([string]$Path)
    $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($Path)
    if ($key) { try { $key.GetSubKeyNames() } finally { $key.Close() } }
}

# Runs something with the two rights that taking over a registry key needs. Administrators have both,
# but switched off. They are off again afterwards. What runs here sees the variables of this function
# first, so their names must not be used by a caller.
function Invoke-EuWithOwnerRight {
    param([Parameter(Mandatory = $true)][scriptblock]$Do)
    Add-EuPrivilegeType
    $needed = 'SeTakeOwnershipPrivilege', 'SeRestorePrivilege'
    try {
        foreach ($privilege in $needed) { if (-not [EuNative.Privilege]::Set($privilege, $true)) { throw 'Windows did not allow changing the lock.' } }
        & $Do
    }
    finally { foreach ($privilege in $needed) { [void][EuNative.Privilege]::Set($privilege, $false) } }
}

# The tool leaves some keys inside the services so that nobody can even read them. This gives those the
# same read-only rights as the service itself, which is what the tool does with its own settings.
function Repair-EuLock {
    Invoke-EuWrite -Kind registry -Target 'finish the lock' -Do {
        Invoke-EuWithOwnerRight -Do {
            foreach ($service in @(Get-EuLockedService)) {
                $path = "SYSTEM\CurrentControlSet\Services\$service"
                foreach ($inside in @(Get-EuKeyInside -Path $path)) { Reset-EuKeyRight -Path "$path\$inside" -Inside }
            }
        }
    }
}

# Takes the lock off, so the switch can change the services again. Does nothing when there is no lock.
# One service that fails does not keep the others locked. The mark goes last, so a failed one is tried again.
function Unlock-EuUpdateService {
    $normal = Get-EuLockable
    $failed = @()
    foreach ($service in @(Get-EuLockedService)) {
        try {
            Invoke-EuWrite -Kind registry -Target "take the lock off $service" -Do {
                Invoke-EuWithOwnerRight -Do { Reset-EuKeyRight -Path "SYSTEM\CurrentControlSet\Services\$service" }
            }
            # The switch itself takes care of the first three, and Repair-EuUpdateDefault of the fourth.
            if ($service -in 'DoSvc', 'InstallService') {
                Invoke-EuWrite -Kind service -Target "$service startup $($normal[$service])" -Do { Set-Service -Name $service -StartupType $normal[$service] -ErrorAction Stop }
            }
            Remove-EuRegistryValue -Path "HKLM:\SYSTEM\CurrentControlSet\Services\$service" -Name 'WubLock'
        }
        catch {
            Write-Verbose "The lock on ${service}: $($_.Exception.Message)"
            $failed += $service
        }
    }
    if ($failed.Count) { throw "Windows did not allow taking the lock off $($failed -join ', '). Restart the PC and try again." }
}

# Someone may have used the tool without this app. Then more than the lock is changed, and only the tool
# knows all of it.
function Get-EuBlockerLeftover {
    $server = Get-EuRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Name 'WUServer'
    if ([string]$server.Value -eq 'localserver.localdomain.wsus') { 'Windows Update Blocker was also used without EZ Util on this PC. Open it and pick Enable Updates, or updates stay off.' }
}
