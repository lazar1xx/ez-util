# Emptying the OneDrive folder: is there anything in it, getting files that are only online,
# and deleting the originals once each copy has been compared.

# Small files OneDrive and Windows make by themselves. They hold nothing of the person.
function Test-EuOwnFile {
    param([string]$Name)
    $Name -in 'desktop.ini', '.849C9593-D756-4E56-8D6E-42412F2A707B', 'Personal Vault.lnk'
}

# True as soon as one real file or a link is found. Online-only files count too.
function Test-EuHasFile {
    param([Parameter(Mandatory = $true)][string]$Path)
    $pending = New-Object System.Collections.Generic.Stack[string]
    $pending.Push($Path)
    while ($pending.Count) {
        foreach ($item in @(Get-ChildItem -LiteralPath $pending.Pop() -Force -ErrorAction Stop)) {
            if ((Test-EuLink $item)) { return $true }
            if ($item.PSIsContainer) { $pending.Push($item.FullName) }
            elseif (-not (Test-EuOwnFile $item.Name)) { return $true }
        }
    }
    $false
}

# For the Review screen: none (OneDrive is not here), empty or files. When in doubt, files.
function Get-EuOneDriveState {
    if ($global:Eu.Preview) { return 'files' }
    try {
        if (-not @(Get-EuOneDriveExe).Count) { return 'none' }
        $user = Get-EuUser
        if (Get-EuOneDriveProblem -Root $user.Root -ProfilePath $user.Profile) { return 'files' }
        foreach ($folder in @(Get-EuOneDriveFolder -Root $user.Root -ProfilePath $user.Profile)) {
            if ((Test-Path -LiteralPath $folder) -and (Test-EuHasFile -Path $folder)) { return 'files' }
        }
        'empty'
    }
    catch { 'files' }
}

# Where the files go that are not in one of the normal folders: a folder in the person's Documents.
function Get-EuOneDriveRestTarget {
    param([string]$Root, [string]$ProfilePath, [string]$Folder, [string[]]$OneDrives)
    $documents = Join-Path $ProfilePath 'Documents'
    $current = Get-EuRegistryValue -Path "$Root\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" -Name 'Personal'
    if ($current.Exists -and $current.Value) {
        $path = Expand-EuUserPath -Path $current.Value -ProfilePath $ProfilePath -OneDrive ([string]($OneDrives | Select-Object -First 1))
        if (-not (Test-EuInFolder -Path $path -Folders $OneDrives)) { $documents = $path }
    }
    Join-Path $documents ('From ' + [IO.Path]::GetFileName($Folder))
}

# Asks OneDrive to keep these files on the PC, and waits until they are. $false when that does not work,
# and then the files that did not arrive get their old marks back.
function Wait-EuOneDriveDownload {
    param([string[]]$Files, [int]$StallSec = 900, [int]$PauseMs = 3000)
    if (-not @(Get-Process -Name OneDrive -ErrorAction SilentlyContinue).Count) { return $false }
    $before = @{}
    $arrived = $false
    try {
        Invoke-EuWrite -Kind download -Target "$($Files.Count) files that are only online" -Do {
            foreach ($file in $Files) {
                # "Always keep on this device" on (0x80000), "free up space" off (0x100000). The rest stays.
                $old = [int][IO.File]::GetAttributes($file)
                $before[$file] = $old -band 0x180027
                $marks = ($old -band 0x27) -bor 0x80000
                [IO.File]::SetAttributes($file, [Enum]::ToObject([IO.FileAttributes], $marks))
            }
        }
        $left = @($Files)
        $clock = [Diagnostics.Stopwatch]::StartNew()
        while ($true) {
            $now = @($left | Where-Object { Test-EuOnlineOnly ([long][IO.File]::GetAttributes($_)) })
            if (-not $now.Count) { $arrived = $true; return $true }
            if ($now.Count -ne $left.Count) { $clock.Restart() }
            $left = $now
            if ($clock.Elapsed.TotalSeconds -gt $StallSec) { return $false }
            if ($global:Eu.Job -and $global:Eu.Job.StopRequested) { return $false }
            Set-EuProgress -Part (0.4 * (1 - $left.Count / $Files.Count))
            Start-Sleep -Milliseconds $PauseMs
        }
    }
    catch { $false }
    finally {
        if (-not $arrived -and $before.Count) {
            Invoke-EuWrite -Kind download -Target 'files that did not arrive, as they were' -Do {
                foreach ($file in @($before.Keys)) {
                    try {
                        if (-not (Test-EuOnlineOnly ([long][IO.File]::GetAttributes($file)))) { continue }
                        $marks = $before[$file]
                        if (-not $marks) { $marks = 0x80 }
                        [IO.File]::SetAttributes($file, [Enum]::ToObject([IO.FileAttributes], $marks))
                    }
                    catch { Write-Verbose "Could not put the marks back on ${file}: $($_.Exception.Message)" }
                }
            }
        }
    }
}

# The folders of this person that Windows still looks for inside the old OneDrive folder.
function Get-EuFolderStillUsed {
    param([string]$Root, [string]$ProfilePath, [string[]]$Folders)
    $shell = "$Root\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders"
    if (-not (Test-Path -LiteralPath $shell)) { return }
    foreach ($name in @((Get-Item -LiteralPath $shell -ErrorAction Stop).GetValueNames())) {
        $value = [string](Get-EuRegistryValue -Path $shell -Name $name).Value
        if (-not $value) { continue }
        $path = Expand-EuUserPath -Path $value -ProfilePath $ProfilePath -OneDrive ([string]($Folders | Select-Object -First 1))
        if (Test-EuInFolder -Path $path -Folders $Folders) { $name }
    }
}

# Deletes folders that are empty, from the inside out. Never a folder with something in it.
function Remove-EuEmptyFolder {
    param([Parameter(Mandatory = $true)][string]$Path)
    $inside = @((Get-EuFolderContent -Path $Path).Folders | Sort-Object { ($_ -split '[\\/]').Count } -Descending | ForEach-Object { Join-Path $Path $_ })
    foreach ($folder in $inside + $Path) {
        $items = @(Get-ChildItem -LiteralPath $folder -Force -ErrorAction Stop)
        if (@($items | Where-Object { $_.PSIsContainer -or -not (Test-EuOwnFile $_.Name) }).Count) { continue }
        Invoke-EuWrite -Kind file -Target "delete the empty folder $folder" -Do {
            foreach ($item in $items) {
                [IO.File]::SetAttributes($item.FullName, [IO.FileAttributes]::Normal)
                [IO.File]::Delete($item.FullName)
            }
            # Windows marks its own folders as read-only, and then refuses to delete them.
            (Get-Item -LiteralPath $folder -Force).Attributes = [IO.FileAttributes]::Directory
            # $false: fails when something is inside after all.
            [IO.Directory]::Delete($folder, $false)
        }
    }
}

# Deletes From when To holds exactly the same. Both stay open meanwhile: nobody can change the original,
# and if both names lead to one and the same file, Windows refuses to delete it.
function Remove-EuOriginal {
    param([Parameter(Mandatory = $true)][string]$From, [Parameter(Mandatory = $true)][string]$To)
    $copy = [IO.File]::Open($To, 'Open', 'Read', 'Read')
    try {
        $original = [IO.File]::Open($From, 'Open', 'Read', 'Read, Delete')
        try {
            if (-not (Test-EuSameFile -First $From -Second $To)) { return }
            Invoke-EuWrite -Kind file -Target "delete $From" -Do {
                [IO.File]::SetAttributes($From, [IO.FileAttributes]::Normal)
                [IO.File]::Delete($From)
            }
        }
        finally { $original.Dispose() }
    }
    finally { $copy.Dispose() }
}

# Only after OneDrive is gone, so nothing is deleted online. An original goes only when its copy is
# exactly the same. Returns the names of what stayed behind.
function Clear-EuOneDriveFolder {
    param([object[]]$Copies, [string[]]$Folders)
    $count = 0
    $list = @($Copies | Where-Object { $_ })
    foreach ($copy in $list) {
        if ($count % 20 -eq 0) { Set-EuProgress -Part (0.8 + 0.2 * $count / $list.Count) }
        $count++
        $from = $copy.From
        try {
            if (-not (Test-Path -LiteralPath $from -PathType Leaf)) { continue }
            if (-not (Test-EuInFolder -Path $from -Folders $Folders)) { continue }
            if (-not (Test-Path -LiteralPath $copy.To -PathType Leaf)) { continue }
            Remove-EuOriginal -From $from -To $copy.To
        }
        catch { Write-Verbose "Kept ${from}: $($_.Exception.Message)" }
    }
    foreach ($folder in @($Folders)) {
        if (-not (Test-Path -LiteralPath $folder)) { continue }
        try { Remove-EuEmptyFolder -Path $folder }
        catch { Write-Verbose "Kept ${folder}: $($_.Exception.Message)" }
        if (Test-Path -LiteralPath $folder) { $folder }
    }
}

# What OneDrive's own uninstaller leaves: its settings, its tasks, its log folder and the start entry that
# would install it again. Only of this person, and only after OneDrive is gone. Returns folders in use.
function Clear-EuOneDriveRest {
    $user = Get-EuUser
    foreach ($name in 'OneDrive', 'OneDriveSetup') { Remove-EuRegistryValue -Path "$($user.Root)\Software\Microsoft\Windows\CurrentVersion\Run" -Name $name }
    foreach ($name in 'OneDrive', 'OneDriveConsumer', 'OneDriveCommercial') { Remove-EuRegistryValue -Path "$($user.Root)\Environment" -Name $name }
    $key = "$($user.Root)\Software\Microsoft\OneDrive"
    if (Test-Path -LiteralPath $key) {
        Invoke-EuWrite -Kind registry -Target $key -Do { Remove-Item -LiteralPath $key -Recurse -Force -ErrorAction Stop }
    }
    foreach ($task in @(Get-ScheduledTask -TaskName "OneDrive*$($user.Sid)" -ErrorAction SilentlyContinue)) {
        Invoke-EuWrite -Kind task -Target "delete $($task.TaskName)" -Do { $task | Unregister-ScheduledTask -Confirm:$false -ErrorAction Stop }
    }
    $folders = @("$($user.LocalAppData)\Microsoft\OneDrive", "$($user.LocalAppData)\OneDrive")
    # This one is shared, so it stays while another person on the PC still has OneDrive.
    $people = Split-Path -Parent $user.Profile
    if (-not @(Get-ChildItem -Path "$people\*\AppData\Local\Microsoft\OneDrive\OneDrive.exe" -Force -ErrorAction SilentlyContinue).Count) {
        $folders += "$env:ProgramData\Microsoft OneDrive"
    }
    foreach ($folder in $folders) {
        if (-not (Test-Path -LiteralPath $folder)) { continue }
        # OneDrive's own helper programs can still be running from here for a moment.
        Invoke-EuWrite -Kind process -Target "stop programs in $folder" -Do {
            Get-Process -ErrorAction SilentlyContinue | Where-Object { [string]$_.Path -like "$folder\*" } | Stop-Process -Force -ErrorAction SilentlyContinue
        }
        Invoke-EuWrite -Kind onedrive -Target "delete $folder" -Do {
            for ($i = 0; $i -lt 5 -and (Test-Path -LiteralPath $folder); $i++) {
                if ($i) { Start-Sleep -Seconds 1 }
                $null = Clear-EuFolder -Path $folder
                try { [IO.Directory]::Delete($folder, $false) }
                catch { Write-Verbose "Kept ${folder}: $($_.Exception.Message)" }
            }
        }
        if (Test-Path -LiteralPath $folder) { $folder }
    }
}
