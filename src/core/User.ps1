# Which person is signed in, so settings go to them and not to another administrator.

function Get-EuCurrentSid {
    [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
}

# The owner of the desktop in this session. Nothing when the desktop is not running.
function Get-EuExplorerSid {
    $session = (Get-Process -Id $PID).SessionId
    $desktop = @(Get-CimInstance -ClassName Win32_Process -Filter "Name='explorer.exe' AND SessionId=$session" -ErrorAction Stop)
    if (-not $desktop.Count) { return }
    $sid = (Invoke-CimMethod -InputObject $desktop[0] -MethodName GetOwnerSid -ErrorAction Stop).Sid
    if (-not $sid) { throw 'The desktop has no owner.' }
    $sid
}

function Get-EuProfilePath {
    param([Parameter(Mandatory = $true)][string]$Sid)
    $key = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\$Sid"
    (Get-ItemProperty -LiteralPath $key -Name ProfileImagePath -ErrorAction Stop).ProfileImagePath
}

function Get-EuUser {
    if ($global:Eu.User) { return $global:Eu.User }
    # Preview writes nothing, so it does not matter who is signed in.
    if ($global:Eu.Preview) {
        return New-Object psobject -Property ([ordered]@{ Sid = ''; Root = 'HKCU:'; Profile = $env:USERPROFILE; LocalAppData = $env:LOCALAPPDATA; Same = $true })
    }
    $me = Get-EuCurrentSid
    # Without the desktop there is nothing to compare with, so the current account is used.
    # When Windows cannot say whose desktop it is, stop: a guess could change the wrong person's settings.
    try { $other = Get-EuExplorerSid }
    catch { throw 'Windows could not say who is signed in. Restart the PC and try again.' }
    if ($other -and $other -ne $me) {
        $profilePath = Get-EuProfilePath -Sid $other
        $user = New-Object psobject -Property ([ordered]@{
                Sid = $other; Root = "Registry::HKEY_USERS\$other"; Profile = $profilePath
                LocalAppData = "$profilePath\AppData\Local"; Same = $false
            })
    }
    else {
        $user = New-Object psobject -Property ([ordered]@{
                Sid = $me; Root = 'HKCU:'; Profile = $env:USERPROFILE
                LocalAppData = $env:LOCALAPPDATA; Same = $true
            })
    }
    $global:Eu.User = $user
    $user
}

function Resolve-EuPath {
    param([Parameter(Mandatory = $true)][string]$Path)
    if ($Path -notmatch '^HKCU:\\') { return $Path }
    (Get-EuUser).Root + $Path.Substring(5)
}
