# Removing Microsoft Edge. Another browser goes in first, and WebView2 stays.
# The unlock method (an AllowUninstall value and an empty MicrosoftEdge.exe) comes from
# Win11Debloat and WinUtil (MIT). The code here is our own.

function Get-EuProgramFolder {
    @(${env:ProgramFiles(x86)}, $env:ProgramFiles) | Where-Object { $_ }
}

function Get-EuEdgeExe {
    foreach ($base in @(Get-EuProgramFolder)) {
        $path = "$base\Microsoft\Edge\Application\msedge.exe"
        if (Test-Path -LiteralPath $path) { return $path }
    }
}

# The uninstaller of the newest Edge version on the PC.
function Get-EuEdgeSetup {
    foreach ($base in @(Get-EuProgramFolder)) {
        $folder = "$base\Microsoft\Edge\Application"
        if (-not (Test-Path -LiteralPath $folder)) { continue }
        $versions = @(Get-ChildItem -LiteralPath $folder -Directory | Where-Object { $_.Name -match '^\d+(\.\d+){3}$' } |
                Sort-Object { [version]$_.Name } -Descending)
        foreach ($version in $versions) {
            $path = "$($version.FullName)\Installer\setup.exe"
            if (Test-Path -LiteralPath $path) { return $path }
        }
    }
}

# A browser counts when its program is there and has a version. No window is opened.
function Get-EuBrowserPath {
    param([Parameter(Mandatory = $true)][ValidateSet('Chrome', 'Brave')][string]$Browser)
    $exe = 'chrome.exe'
    $tail = 'Google\Chrome\Application'
    if ($Browser -eq 'Brave') { $exe = 'brave.exe'; $tail = 'BraveSoftware\Brave-Browser\Application' }
    $user = Get-EuUser
    $key = "Microsoft\Windows\CurrentVersion\App Paths\$exe"
    $paths = @()
    foreach ($entry in @("HKLM:\SOFTWARE\$key", "HKLM:\SOFTWARE\WOW6432Node\$key", "$($user.Root)\Software\$key")) {
        if (-not (Test-Path -LiteralPath $entry)) { continue }
        # The key's own (unnamed) value is the program's path.
        $value = [string](Get-Item -LiteralPath $entry).GetValue('')
        if ($value) { $paths += $value.Trim('"') }
    }
    foreach ($base in @(Get-EuProgramFolder) + @($user.LocalAppData)) { $paths += "$base\$tail\$exe" }
    foreach ($path in $paths) {
        if ($path -and (Test-Path -LiteralPath $path -PathType Leaf) -and (Get-Item -LiteralPath $path).VersionInfo.FileVersion) { return $path }
    }
}

function Test-EuWebView {
    $id = '{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}'
    $user = Get-EuUser
    $places = @(
        @{ Key = "HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\$id"; Bases = @(Get-EuProgramFolder) },
        @{ Key = "HKLM:\SOFTWARE\Microsoft\EdgeUpdate\Clients\$id"; Bases = @(Get-EuProgramFolder) },
        @{ Key = "$($user.Root)\Software\Microsoft\EdgeUpdate\Clients\$id"; Bases = @($user.LocalAppData) })
    foreach ($place in $places) {
        $version = Get-EuRegistryValue -Path $place.Key -Name 'pv'
        if (-not $version.Exists -or -not $version.Value -or $version.Value -eq '0.0.0.0') { continue }
        foreach ($base in $place.Bases) {
            if (Test-Path -LiteralPath "$base\Microsoft\EdgeWebView\Application\$($version.Value)\msedgewebview2.exe") { return $true }
        }
    }
    $false
}

# Lets Edge's own uninstaller run. Returns what was made, so exactly that can be undone.
function Enable-EuEdgeRemoval {
    param([hashtable]$Made)
    $key = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdateDev'
    $folder = "$env:SystemRoot\SystemApps\Microsoft.MicrosoftEdge_8wekyb3d8bbwe"
    $file = "$folder\MicrosoftEdge.exe"
    $Made.Key = $key
    $Made.Folder = $folder
    $Made.File = $file
    if ($global:Eu.Preview) {
        Set-EuRegistryValue -Path $key -Name 'AllowUninstall' -Value '' -ValueKind String
        Invoke-EuWrite -Kind file -Target $file
        $Made.MadeValue = $true
        $Made.MadeFile = $true
        return
    }
    $Made.MadeKey = -not (Test-Path -LiteralPath $key)
    if (-not (Get-EuRegistryValue -Path $key -Name 'AllowUninstall').Exists) {
        $Made.MadeValue = $true
        Set-EuRegistryValue -Path $key -Name 'AllowUninstall' -Value '' -ValueKind String
    }
    # On Windows 10 the folder of the old Edge can still be there, locked by Windows. Then the uninstaller
    # gets its chance without the file. The rights on that folder are never changed.
    try {
        if (-not (Test-Path -LiteralPath $folder)) {
            Invoke-EuWrite -Kind file -Target $folder -Do { New-Item -Path $folder -ItemType Directory -ErrorAction Stop | Out-Null }
            $Made.MadeFolder = $true
        }
        if (-not (Test-Path -LiteralPath $file)) {
            Invoke-EuWrite -Kind file -Target $file -Do { New-Item -Path $file -ItemType File -ErrorAction Stop | Out-Null }
            $Made.MadeFile = $true
        }
    }
    catch { Write-Verbose "Went on without $file. $($_.Exception.Message)" }
}

function Disable-EuEdgeRemoval {
    param([hashtable]$Made)
    if ($Made.MadeFolder) {
        $path = $Made.Folder
        if (Test-Path -LiteralPath $path) {
            Invoke-EuWrite -Kind file -Target "delete $path" -Do { Remove-Item -LiteralPath $path -Recurse -Force -ErrorAction Stop }
        }
    }
    elseif ($Made.MadeFile) {
        $path = $Made.File
        if ($global:Eu.Preview -or (Test-Path -LiteralPath $path)) {
            Invoke-EuWrite -Kind file -Target "delete $path" -Do { Remove-Item -LiteralPath $path -Force -ErrorAction Stop }
        }
    }
    if ($Made.MadeValue) { Remove-EuRegistryValue -Path $Made.Key -Name 'AllowUninstall' }
    if ($Made.MadeKey -and (Test-Path -LiteralPath $Made.Key)) {
        $path = $Made.Key
        $key = Get-Item -LiteralPath $path
        if (-not $key.ValueCount -and -not $key.SubKeyCount) {
            Invoke-EuWrite -Kind registry -Target "delete $path" -Do { Remove-Item -LiteralPath $path -ErrorAction Stop }
        }
    }
}

# Runs Edge's own uninstaller and waits until Edge is gone. Never --delete-profile.
function Invoke-EuEdgeSetup {
    param([string]$Setup)
    $run = Invoke-EuTool -File $Setup -Arguments '--uninstall', '--system-level', '--force-uninstall' -Kind uninstall -AnyExit -ExpectSec 90 -TimeoutSec 300
    if (-not $global:Eu.Preview) {
        # The uninstaller may hand over to a copy of itself and return early.
        $wait = 180
        if (@(0, 19, 29) -notcontains $run.ExitCode) { $wait = 20 }
        for ($i = 0; $i -lt $wait -and (Get-EuEdgeExe); $i++) {
            Set-EuProgress -Part ([math]::Min(0.95, 0.5 + $i / 360))
            Start-Sleep -Seconds 1
        }
    }
    $run.ExitCode
}

function Get-EuShortcutTarget {
    param([string]$Path)
    (New-Object -ComObject WScript.Shell).CreateShortcut($Path).TargetPath
}

# Only shortcuts called Microsoft Edge that start msedge.exe. Ones the user made stay.
function Remove-EuEdgeShortcut {
    $user = Get-EuUser
    $roaming = "$($user.Profile)\AppData\Roaming\Microsoft"
    $desktop = "$($user.Profile)\Desktop"
    $folder = Get-EuRegistryValue -Path "$($user.Root)\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" -Name 'Desktop'
    if ($folder.Exists) { $desktop = Expand-EuUserPath -Path $folder.Value -ProfilePath $user.Profile }
    $folders = @(
        "$env:PUBLIC\Desktop", $desktop, "$env:ProgramData\Microsoft\Windows\Start Menu\Programs",
        "$roaming\Windows\Start Menu\Programs", "$roaming\Internet Explorer\Quick Launch",
        "$roaming\Internet Explorer\Quick Launch\User Pinned\TaskBar")
    foreach ($place in $folders) {
        $path = "$place\Microsoft Edge.lnk"
        if (-not (Test-Path -LiteralPath $path)) { continue }
        try {
            if ((Get-EuShortcutTarget -Path $path) -notmatch '(^|\\)msedge\.exe$') { continue }
            Invoke-EuWrite -Kind file -Target "delete $path" -Do { Remove-Item -LiteralPath $path -Force -ErrorAction Stop }
        }
        catch { Write-Verbose "Shortcut left: $($_.Exception.Message)" }
    }
}

function Remove-EuEdge {
    param([string]$Browser = 'Chrome')
    if ($Browser -ne 'Brave') { $Browser = 'Chrome' }
    $left = 'Edge was left alone'
    $setup = 'setup.exe'
    $added = ''

    if (-not $global:Eu.Preview) {
        if (-not (Get-EuEdgeExe)) { return New-EuResult -Name 'Edge' -Status skipped -Group app -Detail 'Edge is not on this PC.' }
        $setup = Get-EuEdgeSetup
        if (-not $setup) { return New-EuResult -Name $left -Status failed -Group app -Detail (ConvertTo-EuText "Edge's own uninstaller is missing. Nothing was removed.") }
        $other = 'Brave'
        if ($Browser -eq 'Brave') { $other = 'Chrome' }
        if (-not (Get-EuBrowserPath -Browser $Browser) -and -not (Get-EuBrowserPath -Browser $other)) {
            $install = Install-EuApp -Name $Browser
            if ($install.Status -eq 'failed' -or -not (Get-EuBrowserPath -Browser $Browser)) {
                return New-EuResult -Name $left -Status failed -Group app -Detail "$Browser could not be installed, so Edge stays. Nothing was removed."
            }
            $added = "$Browser was installed first. "
        }
    }

    $made = @{}
    $code = 0
    try {
        Enable-EuEdgeRemoval -Made $made
        $code = Invoke-EuEdgeSetup -Setup $setup
        # Open Edge windows can block the uninstaller. Only then are they closed.
        if (-not $global:Eu.Preview -and (Get-EuEdgeExe) -and (Get-Process -Name msedge -ErrorAction SilentlyContinue)) {
            Invoke-EuWrite -Kind process -Target 'close msedge' -Do { Get-Process -Name msedge -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue }
            $code = Invoke-EuEdgeSetup -Setup $setup
        }
    }
    finally { Disable-EuEdgeRemoval -Made $made }

    if ($global:Eu.Preview) { return New-EuResult -Name 'Edge' -Status done -Group app }
    if (Get-EuEdgeExe) {
        return New-EuResult -Name $left -Status failed -Group app -Detail "${added}Windows would not let Edge be removed (code $code)."
    }
    Remove-EuEdgeShortcut

    if (-not (Test-EuWebView)) {
        $webView = Install-EuApp -Name 'WebView2' -Id 'Microsoft.EdgeWebView2Runtime' -Force
        if ($webView.Status -eq 'failed' -or -not (Test-EuWebView)) {
            return New-EuResult -Name 'Edge' -Status failed -Group app -Detail 'Edge is removed, but the WebView2 part some apps need is missing and could not be put back. Use Edge in Fix-it to install Edge again.'
        }
        $added += 'WebView2 was put back. '
    }
    New-EuResult -Name 'Edge' -Status done -Group app -Restart:($code -eq 29) -Detail "${added}A Windows update may bring Edge back."
}
