# Removing OneDrive. Every file is copied first, and nothing changes if one of them cannot be copied.
# The old folder is emptied at the very end (OneDriveMove.ps1).

function Expand-EuUserPath {
    param([string]$Path, [string]$ProfilePath, [string]$OneDrive = '')
    $text = $Path -replace '(?i)%USERPROFILE%', $ProfilePath.Replace('$', '$$')
    if ($OneDrive) { $text = $text -replace '(?i)%OneDrive(Consumer|Commercial)?%', $OneDrive.Replace('$', '$$') }
    [Environment]::ExpandEnvironmentVariables($text)
}

# The folders OneDrive syncs for this person. All: also the ones Get-EuOneDriveProblem stops for.
function Get-EuOneDriveFolder {
    param([Parameter(Mandatory = $true)][string]$Root, [Parameter(Mandatory = $true)][string]$ProfilePath, [switch]$All)
    $found = @()
    foreach ($name in 'OneDrive', 'OneDriveConsumer', 'OneDriveCommercial') {
        $value = Get-EuRegistryValue -Path "$Root\Environment" -Name $name
        if ($value.Exists -and $value.Value) { $found += Expand-EuUserPath -Path $value.Value -ProfilePath $ProfilePath }
    }
    $accounts = "$Root\Software\Microsoft\OneDrive\Accounts"
    if (Test-Path -LiteralPath $accounts) {
        foreach ($account in @(Get-ChildItem -LiteralPath $accounts -ErrorAction Stop)) {
            $value = Get-EuRegistryValue -Path "$accounts\$($account.PSChildName)" -Name 'UserFolder'
            if ($value.Exists -and $value.Value) { $found += [string]$value.Value }
        }
    }
    if (Test-Path -LiteralPath $ProfilePath) {
        $found += @(Get-ChildItem -LiteralPath $ProfilePath -Directory -Force -ErrorAction Stop |
                Where-Object { $_.Name -eq 'OneDrive' -or $_.Name -like 'OneDrive - *' } | ForEach-Object { $_.FullName })
    }
    $found = @($found | ForEach-Object { $_.TrimEnd('\', '/') } | Where-Object { $_ } | Sort-Object -Unique)
    if ($All) { return $found }
    @($found | Where-Object { -not (Test-EuTooWide -Folder $_ -ProfilePath $ProfilePath) })
}

# A "OneDrive folder" that is a whole drive or holds the whole profile is a broken setting.
function Test-EuTooWide {
    param([string]$Folder, [string]$ProfilePath)
    $Folder -match '^[A-Za-z]:$' -or (Test-EuInFolder -Path $ProfilePath -Folders $Folder)
}

# The first folder on the way to Path that is a link to another place, if there is one.
function Get-EuLinkInPath {
    param([string]$Path)
    while ($Path) {
        $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
        if ($item -and (Test-EuLink $item)) { return $Path }
        $Path = [IO.Path]::GetDirectoryName($Path)
    }
}

# Why the OneDrive folder must be left alone, in words for the person. Nothing when all is well.
function Get-EuOneDriveProblem {
    param([Parameter(Mandatory = $true)][string]$Root, [Parameter(Mandatory = $true)][string]$ProfilePath)
    foreach ($folder in @(Get-EuOneDriveFolder -Root $Root -ProfilePath $ProfilePath -All)) {
        if (Test-EuTooWide -Folder $folder -ProfilePath $ProfilePath) { return "OneDrive is set to $folder, which holds more than OneDrive. Nothing was changed." }
        # A drive that is not plugged in, or that is locked, does not mean there are no files.
        $drive = [IO.Path]::GetPathRoot($folder)
        if ($drive -and -not (Test-Path -LiteralPath $drive)) { return "Your OneDrive folder is on $drive, and that drive cannot be opened now. Nothing was changed." }
        $link = Get-EuLinkInPath -Path $folder
        if ($link) { return "$link is a link to another place, so your OneDrive files were left where they are. Nothing was changed." }
    }
}

function Test-EuInFolder {
    param([string]$Path, [string[]]$Folders)
    $text = $Path.TrimEnd('\', '/') + '/'
    $text = $text.Replace('\', '/')
    foreach ($folder in @($Folders)) {
        if ($text.StartsWith($folder.TrimEnd('\', '/').Replace('\', '/') + '/', [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    $false
}

# The normal folders that point into OneDrive, and where each should point instead. After those,
# everything else in the OneDrive folder, which goes into a folder in Documents.
function Get-EuOneDrivePlan {
    param([Parameter(Mandatory = $true)][string]$Root, [Parameter(Mandatory = $true)][string]$ProfilePath)
    $shell = "$Root\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders"
    $oneDrives = @(Get-EuOneDriveFolder -Root $Root -ProfilePath $ProfilePath)
    # The long names are second entries Windows may keep for the same folders.
    $known = @(
        @{ Leaf = 'Desktop'; Value = 'Desktop'; Also = '{754AC886-DF64-4CBA-86B5-F7FBF4FBCEF5}' },
        @{ Leaf = 'Documents'; Value = 'Personal'; Also = '{F42EE2D3-909F-4907-8871-4C22FC0BF756}' },
        @{ Leaf = 'Pictures'; Value = 'My Pictures'; Also = '{0DDD015D-B06C-45D5-8C4C-F59713854639}' },
        @{ Leaf = 'Music'; Value = 'My Music'; Also = '{A0C69A99-21C8-4671-8703-7934162FCF1D}' },
        @{ Leaf = 'Videos'; Value = 'My Video'; Also = '{35286A68-3C57-41A1-BBB1-0EAE73D76C95}' },
        @{ Leaf = 'Downloads'; Value = '{374DE290-123F-4565-9164-39C4925E467B}'; Also = '{7D83EE9B-2244-4E70-B1F5-5393042AF1E4}' })
    $all = @()
    foreach ($folder in $known) {
        $sources = @()
        $values = @()
        foreach ($name in $folder.Value, $folder.Also) {
            $current = Get-EuRegistryValue -Path $shell -Name $name
            if (-not $current.Exists -or -not $current.Value) { continue }
            $path = Expand-EuUserPath -Path $current.Value -ProfilePath $ProfilePath -OneDrive ([string]($oneDrives | Select-Object -First 1))
            if (Test-EuInFolder -Path $path -Folders $oneDrives) {
                $values += $name
                $sources += $path.TrimEnd('\', '/')
            }
        }
        foreach ($source in @($sources | Sort-Object -Unique)) {
            $all += $source
            New-Object psobject -Property @{
                Leaf = $folder.Leaf; Values = $values; Source = $source; Target = (Join-Path $ProfilePath $folder.Leaf); Rest = $false; Skip = @()
            }
        }
    }
    foreach ($folder in $oneDrives) {
        if (-not (Test-Path -LiteralPath $folder -PathType Container)) { continue }
        New-Object psobject -Property @{
            Leaf = [IO.Path]::GetFileName($folder); Values = @(); Source = $folder; Rest = $true; Skip = $all
            Target = (Get-EuOneDriveRestTarget -Root $Root -ProfilePath $ProfilePath -Folder $folder -OneDrives $oneDrives)
        }
    }
}

# Offline, RecallOnOpen and RecallOnDataAccess: the file is listed but its contents are in the cloud.
function Test-EuOnlineOnly {
    param([long]$Attributes)
    ($Attributes -band 0x441000) -ne 0
}

function Test-EuLink {
    param($Item)
    # OneDrive's own folders are reparse points too, so only real links count.
    ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint) -and ([string]$Item.LinkType -in 'Junction', 'SymbolicLink')
}

# Every folder and file below Path. Links are counted and not followed. Any read error stops it.
# Skip: folders to leave out, because they are looked at by themselves.
function Get-EuFolderContent {
    param([Parameter(Mandatory = $true)][string]$Path, [string[]]$Skip = @())
    $files = New-Object System.Collections.Generic.List[object]
    $folders = New-Object System.Collections.Generic.List[string]
    $links = 0
    # Relative paths are built from names, so a short (8.3) form of the path cannot upset them.
    $pending = New-Object System.Collections.Generic.Stack[object]
    $pending.Push(@($Path, ''))
    while ($pending.Count) {
        $current = $pending.Pop()
        foreach ($item in @(Get-ChildItem -LiteralPath $current[0] -Force -ErrorAction Stop)) {
            $relative = $item.Name
            if ($current[1]) { $relative = Join-Path $current[1] $item.Name }
            if (Test-EuLink $item) { $links++ }
            elseif ($item.PSIsContainer) {
                if ($Skip -contains $item.FullName) { continue }
                $folders.Add($relative)
                $pending.Push(@($item.FullName, $relative))
            }
            else { $files.Add((New-Object psobject -Property @{ Path = $item.FullName; Relative = $relative; Length = $item.Length; Attributes = [long]$item.Attributes })) }
        }
    }
    New-Object psobject -Property @{ Files = $files; Folders = $folders; Links = $links }
}

function Test-EuSameFile {
    param([string]$First, [string]$Second)
    if ((Get-Item -LiteralPath $First -Force).Length -ne (Get-Item -LiteralPath $Second -Force).Length) { return $false }
    (Get-FileHash -LiteralPath $First -ErrorAction Stop).Hash -eq (Get-FileHash -LiteralPath $Second -ErrorAction Stop).Hash
}

# Where a file should be copied to. Never over another file: Copy is false when it is already there.
function Get-EuCopyTarget {
    param([string]$Source, [string]$Wanted, [hashtable]$Taken)
    $folder = [IO.Path]::GetDirectoryName($Wanted)
    $stem = [IO.Path]::GetFileNameWithoutExtension($Wanted)
    $extension = [IO.Path]::GetExtension($Wanted)
    $path = $Wanted
    $number = 1
    while ($true) {
        if (-not $Taken.ContainsKey($path)) {
            if (-not (Test-Path -LiteralPath $path)) { return New-Object psobject -Property @{ Path = $path; Copy = $true } }
            if ((Test-Path -LiteralPath $path -PathType Leaf) -and (Test-EuSameFile -First $Source -Second $path)) {
                return New-Object psobject -Property @{ Path = $path; Copy = $false }
            }
        }
        $label = ' (from OneDrive)'
        if ($number -gt 1) { $label = " (from OneDrive $number)" }
        $number++
        $path = Join-Path $folder "$stem$label$extension"
    }
}

# Copies each Source into its Target. Status is ok, online, space, link or failed. Copies says what went where.
function Copy-EuFolderSet {
    param([object[]]$Folders)
    $names = New-Object System.Collections.Generic.List[string]
    $copies = New-Object System.Collections.Generic.List[object]
    $links = 0
    $result = { param($status) New-Object psobject -Property @{ Status = $status; Names = @($names | Select-Object -First 3); Links = $links; Copies = $copies } }

    # Look at everything before copying anything.
    $sets = @()
    $online = New-Object System.Collections.Generic.List[string]
    $onlineNames = @()
    $size = @{ All = [long]0; Online = [long]0 }
    foreach ($folder in @($Folders)) {
        # Windows points to a folder that is not there, for example on a drive that is not plugged in.
        if (-not (Test-Path -LiteralPath $folder.Source -PathType Container)) {
            $names.Add($folder.Leaf)
            return & $result 'failed'
        }
        try {
            $content = Get-EuFolderContent -Path $folder.Source -Skip @($folder.Skip | Where-Object { $_ })
            # A link on either side could lead back to the original, and then there would be no copy at all.
            $link = @($folder.Source, $folder.Target | ForEach-Object { Get-EuLinkInPath -Path $_ })
            foreach ($relative in $content.Folders) {
                if ($link.Count) { break }
                $item = Get-Item -LiteralPath (Join-Path $folder.Target $relative) -Force -ErrorAction SilentlyContinue
                if ($item -and (Test-EuLink $item)) { $link += $item.FullName }
            }
        }
        catch {
            $names.Add($folder.Leaf)
            return & $result 'failed'
        }
        if ($link.Count) {
            $names.Add($link[0])
            return & $result 'link'
        }
        $links += $content.Links
        if ($folder.Rest) {
            $content.Files = @($content.Files | Where-Object { -not (Test-EuOwnFile ([IO.Path]::GetFileName($_.Path))) })
            if (-not $content.Files.Count) { continue }
        }
        foreach ($file in $content.Files) {
            $size.All += $file.Length
            if (-not (Test-EuOnlineOnly $file.Attributes)) { continue }
            $size.Online += $file.Length
            $online.Add($file.Path)
            if ($onlineNames.Count -lt 3) { $onlineNames += "$($folder.Leaf)\$($file.Relative)" }
        }
        $sets += New-Object psobject -Property @{ Folder = $folder; Content = $content }
    }
    if ($online.Count) {
        # The files need room twice: once where OneDrive puts them, and once for the copy.
        try { $free = Get-EuFreeSpace -Path $online[0] }
        catch { return & $result 'space' }
        if ($size.All + $size.Online + 200MB -gt $free) { return & $result 'space' }
        if (-not (Wait-EuOneDriveDownload -Files $online.ToArray())) {
            foreach ($name in $onlineNames) { $names.Add($name) }
            return & $result 'online'
        }
    }

    $taken = @{}
    $bytes = [long]0
    try {
        foreach ($set in $sets) {
            foreach ($file in $set.Content.Files) {
                $wanted = Join-Path $set.Folder.Target $file.Relative
                # Windows keeps its own folder settings file. It is not one of the user's files.
                if ([IO.Path]::GetFileName($wanted) -eq 'desktop.ini' -and (Test-Path -LiteralPath $wanted)) { continue }
                $to = Get-EuCopyTarget -Source $file.Path -Wanted $wanted -Taken $taken
                $taken[$to.Path] = $true
                if ($to.Copy) { $bytes += $file.Length }
                $copies.Add((New-Object psobject -Property @{ From = $file.Path; To = $to.Path; Copy = $to.Copy; Length = $file.Length; Name = "$($set.Folder.Leaf)\$($file.Relative)" }))
            }
        }
    }
    catch {
        $names.Add('a file that could not be read')
        return & $result 'failed'
    }

    if ($sets.Count) {
        try { $free = Get-EuFreeSpace -Path $sets[0].Folder.Target }
        catch { return & $result 'space' }
        if ($bytes + 200MB -gt $free) { return & $result 'space' }
    }

    foreach ($set in $sets) {
        $to = $set.Folder.Target
        $inside = @($set.Content.Folders)
        try {
            Invoke-EuWrite -Kind copy -Target "folders in $to" -Do {
                [void][IO.Directory]::CreateDirectory($to)
                foreach ($relative in $inside) { [void][IO.Directory]::CreateDirectory((Join-Path $to $relative)) }
            }
        }
        catch {
            $names.Add($set.Folder.Leaf)
            return & $result 'failed'
        }
    }
    $count = 0
    foreach ($copy in $copies) {
        if ($names.Count -ge 3) { break }
        if ($count % 20 -eq 0) { Set-EuProgress -Part (0.4 + 0.3 * $count / $copies.Count) }
        $count++
        try {
            if ($copy.Copy) {
                $from = $copy.From
                $to = $copy.To
                # $false: an existing file is never written over.
                Invoke-EuWrite -Kind copy -Target $to -Do { [IO.File]::Copy($from, $to, $false) }
                if (-not $global:Eu.Preview -and -not (Test-EuSameFile -First $from -Second $to)) { throw 'The copy is not the same.' }
            }
            if ((Get-Item -LiteralPath $copy.To -Force -ErrorAction Stop).Length -ne $copy.Length) { throw 'The copy has the wrong size.' }
        }
        catch { $names.Add($copy.Name) }
    }
    if ($names.Count) { return & $result 'failed' }
    & $result 'ok'
}

# Copies the files home, and only when every one arrived points the folders home too.
function Copy-EuOneDriveFile {
    param([Parameter(Mandatory = $true)][string]$Root, [Parameter(Mandatory = $true)][string]$ProfilePath)
    $plan = @(Get-EuOneDrivePlan -Root $Root -ProfilePath $ProfilePath)
    $copied = Copy-EuFolderSet -Folders $plan
    $copied | Add-Member -MemberType NoteProperty -Name Folders -Value @($plan | Where-Object { -not $_.Rest } | ForEach-Object { $_.Leaf } | Sort-Object -Unique)
    # Only named when something was really put there.
    $rest = @($plan | Where-Object { $_.Rest } | ForEach-Object { $_.Target } | Where-Object { $to = $_; @($copied.Copies | Where-Object { Test-EuInFolder -Path $_.To -Folders $to } | Select-Object -First 1).Count })
    $copied | Add-Member -MemberType NoteProperty -Name Rest -Value $rest
    if ($copied.Status -ne 'ok') { return $copied }
    $explorer = "$Root\Software\Microsoft\Windows\CurrentVersion\Explorer"
    foreach ($folder in @($plan | Where-Object { -not $_.Rest })) {
        $homeFolder = $folder.Target
        Invoke-EuWrite -Kind file -Target $homeFolder -Do { [void][IO.Directory]::CreateDirectory($homeFolder) }
        foreach ($name in $folder.Values) {
            Set-EuRegistryValue -Path "$explorer\User Shell Folders" -Name $name -Value "%USERPROFILE%\$($folder.Leaf)" -ValueKind ExpandString
            Set-EuRegistryValue -Path "$explorer\Shell Folders" -Name $name -Value $homeFolder -ValueKind String
        }
    }
    $copied
}

# The program files that show OneDrive is installed.
function Get-EuOneDriveExe {
    $user = Get-EuUser
    $paths = @("$($user.LocalAppData)\Microsoft\OneDrive\OneDrive.exe")
    foreach ($base in @(Get-EuProgramFolder)) { $paths += "$base\Microsoft OneDrive\OneDrive.exe" }
    @($paths | Where-Object { Test-Path -LiteralPath $_ })
}

# OneDrive's own uninstall command, as File and Arguments.
function Get-EuOneDriveUninstaller {
    $user = Get-EuUser
    $tail = 'Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe'
    foreach ($key in "$($user.Root)\Software\$tail", "HKLM:\SOFTWARE\$tail", "HKLM:\SOFTWARE\WOW6432Node\$tail") {
        $value = Get-EuRegistryValue -Path $key -Name 'UninstallString'
        if ($value.Exists -and [string]$value.Value -match '^\s*"?(.+?OneDriveSetup\.exe)"?\s*(.*)$') {
            $file = $Matches[1]
            $rest = @($Matches[2] -split '\s+' | Where-Object { $_ })
            if (Test-Path -LiteralPath $file) { return New-Object psobject -Property @{ File = $file; Arguments = $rest } }
        }
    }
    foreach ($folder in 'System32', 'SysWOW64') {
        $file = "$env:SystemRoot\$folder\OneDriveSetup.exe"
        if (Test-Path -LiteralPath $file) { return New-Object psobject -Property @{ File = $file; Arguments = @('/uninstall') } }
    }
}

# True when Everyone is refused something in the folder. -Ours: exactly the block this app sets.
function Test-EuDeleteBlock {
    param([string]$Path, [switch]$Ours)
    $rules = (Get-Acl -LiteralPath $Path -ErrorAction Stop).GetAccessRules($true, $false, [Security.Principal.SecurityIdentifier])
    $found = @($rules | Where-Object { [string]$_.AccessControlType -eq 'Deny' -and $_.IdentityReference.Value -eq 'S-1-1-0' })
    # Delete (0x10000) and delete inside (0x40). Windows may add "synchronize" (0x100000).
    if ($Ours) { $found = @($found | Where-Object { ([int]$_.FileSystemRights -band -bnot 0x100000) -eq 0x10040 }) }
    $found.Count -gt 0
}

# Takes off a block an earlier try could not, for example because the PC lost power.
function Remove-EuOldDeleteBlock {
    param([string[]]$Folders)
    foreach ($folder in @($Folders)) {
        if (-not (Test-Path -LiteralPath $folder) -or -not (Test-EuDeleteBlock -Path $folder -Ours)) { continue }
        Invoke-EuNative -File (Get-EuSystemTool 'icacls.exe') -Arguments $folder, '/remove:d', '*S-1-1-0' -Kind acl -Target "unblock deleting in $folder" | Out-Null
        $folder
    }
}

# OneDrive's uninstaller can sit in a folder anyone can write to, so only Microsoft's own file runs.
function Test-EuMicrosoftFile {
    param([string]$Path)
    $sign = Get-AuthenticodeSignature -LiteralPath $Path -ErrorAction Stop
    [string]$sign.Status -eq 'Valid' -and $sign.SignerCertificate.Subject -match '(^|, )O=Microsoft Corporation(,|$)'
}

# Runs the uninstaller while deleting is blocked inside the OneDrive folders. The block always comes off.
function Invoke-EuOneDriveUninstall {
    param($Uninstaller, [string[]]$Folders)
    $blocked = @()
    $stuck = @()
    $icacls = Get-EuSystemTool 'icacls.exe'
    try {
        foreach ($folder in @($Folders)) {
            if (-not (Test-Path -LiteralPath $folder)) { continue }
            # A block that was there before is not ours to add or remove.
            if (Test-EuDeleteBlock -Path $folder) { continue }
            $blocked += $folder
            Invoke-EuNative -File $icacls -Arguments $folder, '/deny', '*S-1-1-0:(OI)(CI)(DE,DC)' -Kind acl -Target "block deleting in $folder" | Out-Null
        }
        Invoke-EuTool -File $Uninstaller.File -Arguments $Uninstaller.Arguments -Kind uninstall -AnyExit -ExpectSec 60 -TimeoutSec 600 | Out-Null
        for ($i = 0; $i -lt 90 -and (Get-EuOneDriveExe); $i++) { Start-Sleep -Seconds 1 }
    }
    finally {
        foreach ($folder in $blocked) {
            try {
                Invoke-EuNative -File $icacls -Arguments $folder, '/remove:d', '*S-1-1-0' -Kind acl -Target "unblock deleting in $folder" | Out-Null
                if (Test-EuDeleteBlock -Path $folder) { $stuck += $folder }
            }
            catch { $stuck += $folder }
        }
        if ($stuck.Count) { throw "Deleting is still blocked in $($stuck -join ', '). Restart the PC, then ask someone to help before deleting there." }
    }
}

function Remove-EuOneDrive {
    $left = 'OneDrive was left alone'
    if ($global:Eu.Preview) {
        foreach ($step in 'copy files to the normal folders', 'point the folders home', 'stop OneDrive', 'run the OneDrive uninstaller', 'empty the old OneDrive folder', 'delete what its uninstaller leaves') {
            Invoke-EuWrite -Kind onedrive -Target $step
        }
        return New-EuResult -Name 'OneDrive' -Status done -Group app
    }
    $user = Get-EuUser
    # The uninstaller works for the account that runs it, which is then not the person at the PC.
    if (-not $user.Same) { return New-EuResult -Name $left -Status failed -Group app -Detail 'This app runs as another account than yours. Nothing was changed.' }
    $folders = @(Get-EuOneDriveFolder -Root $user.Root -ProfilePath $user.Profile)
    $old = @(Remove-EuOldDeleteBlock -Folders $folders)
    if (-not @(Get-EuOneDriveExe).Count) {
        $why = 'OneDrive is not on this PC.'
        if ($old.Count) { $why += ' You can delete files in the old OneDrive folder again.' }
        return New-EuResult -Name 'OneDrive' -Status skipped -Group app -Detail $why
    }
    $uninstaller = Get-EuOneDriveUninstaller
    if (-not $uninstaller -or -not (Test-EuMicrosoftFile -Path $uninstaller.File)) {
        return New-EuResult -Name $left -Status failed -Group app -Detail (ConvertTo-EuText "OneDrive's own uninstaller is missing. Nothing was changed.")
    }

    $problem = Get-EuOneDriveProblem -Root $user.Root -ProfilePath $user.Profile
    if ($problem) { return New-EuResult -Name $left -Status failed -Group app -Detail $problem }

    $copied = Copy-EuOneDriveFile -Root $user.Root -ProfilePath $user.Profile
    if ($copied.Status -eq 'link') {
        return New-EuResult -Name $left -Status failed -Group app -Detail "$($copied.Names[0]) is a link to another place, so your files were left where they are. Nothing was changed."
    }
    if ($copied.Status -eq 'online') {
        return New-EuResult -Name $left -Status failed -Group app -Detail (ConvertTo-EuText "Some files are only online and could not be downloaded, such as $($copied.Names[0]). Open OneDrive, check that you're signed in, then try again. Nothing was lost.")
    }
    if ($copied.Status -eq 'space') {
        return New-EuResult -Name $left -Status failed -Group app -Detail 'There is not enough free space to copy your files. Nothing was lost.'
    }
    if ($copied.Status -ne 'ok') {
        return New-EuResult -Name $left -Status failed -Group app -Detail "These could not be copied: $($copied.Names -join ', '). Nothing was moved or deleted."
    }

    # Copying can take long, so look once more that this is still Microsoft's own program.
    if (-not (Test-EuMicrosoftFile -Path $uninstaller.File)) {
        return New-EuResult -Name $left -Status failed -Group app -Detail (ConvertTo-EuText "Your files were copied back, but OneDrive's own uninstaller changed in the meantime, so OneDrive stays.")
    }

    Invoke-EuWrite -Kind process -Target 'stop OneDrive' -Do {
        Get-Process -Name OneDrive -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    }
    Invoke-EuOneDriveUninstall -Uninstaller $uninstaller -Folders $folders
    if (@(Get-EuOneDriveExe).Count) {
        return New-EuResult -Name 'OneDrive' -Status failed -Group app -Restart -Detail 'Your files are in their normal folders, but OneDrive would not uninstall.'
    }
    # OneDrive is gone, so emptying its folder changes nothing online.
    $kept = @()
    $used = @(Get-EuFolderStillUsed -Root $user.Root -ProfilePath $user.Profile -Folders $folders)
    if ($used.Count) { $kept = @($folders | Where-Object { Test-Path -LiteralPath $_ }) }
    else { $kept = @(Clear-EuOneDriveFolder -Copies $copied.Copies -Folders $folders) }

    $busy = @()
    $rest = ''
    try { $busy = @(Clear-EuOneDriveRest) }
    catch { $rest = " Some of OneDrive's own settings could not be deleted." }

    $places = @(@($copied.Folders) + @($copied.Rest) | Where-Object { $_ })
    $detail = 'There were no files in it.'
    if ($places.Count) { $detail = "Your files are now in $($places -join ', '). What is at onedrive.com stays there. A restore point does not move them back." }
    if ($copied.Folders -contains 'Desktop') { $detail += ' Your desktop can look empty until you restart.' }
    if ($kept.Count) { $detail += " Something is left in $($kept -join ', '), so look there before you delete it." }
    if ($busy.Count) { $rest += " Windows still uses some of OneDrive's own program files. After a restart you can delete $($busy -join ', ')." }
    $detail += ConvertTo-EuText $rest
    New-EuResult -Name 'OneDrive' -Status done -Group app -Restart -Detail $detail
}
