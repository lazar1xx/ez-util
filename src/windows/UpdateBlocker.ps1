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

# The settings its makers ship with it. Two are stricter: UsoSvc and BITS go fully off, like in our own switch.
function Get-EuBlockerSetting {
    @'
[Main]
Language=Auto
LastSelected=1
SetTaskScheduler=1
SetRegNoAutoUpdate=1
SetRegNoTrayIcon=1
SetImagePath=1
ProcessBlockOptions=1
ProcessCloseOptions=1

[Service_List]
wuauserv=2,4
dosvc=2,4
WaaSMedicSvc=3,4
UsoSvc=2,4
BITS=3,4
InstallService=3,4

[TaskScheduler_List]
Microsoft\Windows\WindowsUpdate\*=1,2
Microsoft\Windows\UpdateOrchestrator\Schedule Maintenance Work=0,2
Microsoft\Windows\UpdateOrchestrator\Schedule Wake To Work=0,2
Microsoft\Windows\UpdateOrchestrator\Schedule Work=0,2
Microsoft\Windows\UpdateOrchestrator\*=1,2
Microsoft\Windows\WaaSMedic\PerformRemediation=1,2

[Block_Process_List]
WaaSMedic.exe=1,2
WaasMedicAgent.exe=1,2
Windows10Upgrade.exe=1,2
Windows10UpgraderApp.exe=1,2
UpdateAssistant.exe=1,2
UsoClient.exe=1,2
remsh.exe=1,2
EOSnotify.exe=1,2
SihClient.exe=1,2
InstallAgent.exe=1,2
MusNotification.exe=1,2
MusNotificationUx.exe=1,2
MoNotificationUx.exe=1,2
upfc.exe=1,0
dismHost.exe=1,0

[Close_Process_List]
MusNotifyIcon.exe=0,1
MusNotification.exe=0,1
MusNotificationUx.exe=0,1
MoNotificationUx.exe=0,1
MoUsoCoreWorker.exe=0,1

[Service_Check]
SU10Guard=4,3
WinUpdStopSvc=4,3
PushToInstall=3,3
TrustedInstaller=3,3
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
    }
    catch {
        $why = Get-EuBlockText $_.Exception
        if ($why) { return 'your antivirus or Windows stopped it' }
        $_.Exception.Message
    }
    finally {
        if ($folder -and (Test-Path -LiteralPath $folder)) {
            try { Invoke-EuWrite -Kind file -Target 'delete the temporary folder' -Do { [IO.Directory]::Delete($folder, $true) } }
            catch { Write-Verbose "Could not delete ${folder}: $($_.Exception.Message)" }
        }
    }
}
