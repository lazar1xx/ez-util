# The cleanup actions. Each one removes only what Windows can make again, apart from the Recycle Bin.

function Format-EuSize {
    param([long]$Bytes)
    $culture = [Globalization.CultureInfo]::InvariantCulture
    if ($Bytes -ge 1GB) { return 'about ' + ($Bytes / 1GB).ToString('0.#', $culture) + ' GB' }
    if ($Bytes -ge 1MB) { return 'about ' + [math]::Round($Bytes / 1MB).ToString($culture) + ' MB' }
    'less than 1 MB'
}

# Empties a folder but keeps the folder itself. Files in use stay. Links and junctions are never
# entered or touched. Anything created or changed after -Before stays, since it may be ours.
function Clear-EuFolder {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [datetime]$Before = [datetime]::MaxValue
    )
    $freed = [long]0
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) { return $freed }
    $link = [IO.FileAttributes]::ReparsePoint
    $top = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    if ($top.Attributes -band $link) { return $freed }

    $pending = New-Object System.Collections.Generic.Stack[object]
    $pending.Push($top)
    $folders = New-Object System.Collections.Generic.List[object]
    while ($pending.Count) {
        $folder = $pending.Pop()
        try { $items = @($folder.GetFileSystemInfos()) }
        catch { continue }
        foreach ($item in $items) {
            if ($item.Attributes -band $link) { continue }
            if ($item.Name -like 'easy-util*') { continue }
            if ($item -is [IO.DirectoryInfo]) {
                $pending.Push($item)
                $folders.Add($item)
                continue
            }
            if ($item.LastWriteTime -ge $Before -or $item.CreationTime -ge $Before) { continue }
            try {
                $size = $item.Length
                if ($item.IsReadOnly) { $item.IsReadOnly = $false }
                $item.Delete()
                $freed += $size
            }
            catch { Write-Verbose "In use: $($item.Name)" }
        }
    }
    # Deepest first. Delete() without "recursive" only removes an empty folder.
    for ($i = $folders.Count - 1; $i -ge 0; $i--) {
        if ($folders[$i].CreationTime -ge $Before) { continue }
        try { $folders[$i].Delete() }
        catch { Write-Verbose "Not empty: $($folders[$i].Name)" }
    }
    $freed
}

function Get-EuFreeSpace {
    param([string]$Path)
    (New-Object IO.DriveInfo -ArgumentList ([IO.Path]::GetPathRoot($Path))).AvailableFreeSpace
}

function Clear-EuTempFile {
    param([string]$Name)
    $user = Get-EuUser
    $folders = @("$($user.LocalAppData)\Temp", "$env:SystemRoot\Temp")
    if ($global:Eu.Preview) {
        foreach ($folder in $folders) { Invoke-EuWrite -Kind cleanup -Target $folder }
        return New-EuResult -Name $Name -Status done -Group clean
    }
    $started = (Get-Process -Id $PID).StartTime
    $freed = [long]0
    $part = 0
    foreach ($folder in $folders) {
        Set-EuProgress -Part ($part++ / $folders.Count)
        $freed += [long](Invoke-EuWrite -Kind cleanup -Target $folder -Do { Clear-EuFolder -Path $folder -Before $started })
    }
    New-EuResult -Name $Name -Status done -Group clean -Detail "Freed $(Format-EuSize $freed). Files in use were left."
}

# How many things are in the signed-in account's Recycle Bin.
function Get-EuRecycleCount {
    @((New-Object -ComObject Shell.Application).NameSpace(10).Items()).Count
}

function Clear-EuBin {
    param([string]$Name)
    if (-not $global:Eu.Preview -and -not (Get-EuUser).Same) {
        return New-EuResult -Name $Name -Status skipped -Group clean -Detail (ConvertTo-EuText "This app runs as another account. Empty your Recycle Bin from its icon on the desktop.")
    }
    try {
        Invoke-EuWrite -Kind cleanup -Target 'Recycle Bin' -Do { Clear-RecycleBin -Force -ErrorAction Stop }
    }
    catch {
        # Windows PowerShell reports an error for a bin that is already empty.
        $count = -1
        try { $count = Get-EuRecycleCount } catch { Write-Verbose $_.Exception.Message }
        if ($count -eq 0) { return New-EuResult -Name $Name -Status skipped -Group clean -Detail 'It was already empty.' }
        return New-EuResult -Name $Name -Status failed -Group clean -Detail 'Windows could not empty the Recycle Bin.'
    }
    New-EuResult -Name $Name -Status done -Group clean
}

function Clear-EuOldUpdate {
    param([string]$Name)
    # Never /ResetBase: it would stop updates from being uninstalled.
    $run = Invoke-EuTool -File (Get-EuSystemTool 'Dism.exe') -Arguments '/Online', '/Cleanup-Image', '/StartComponentCleanup' -Ok 0, 3010 -Kind cleanup -ExpectSec 300 -TimeoutSec 3600
    if ($run.ExitCode -eq 3010) { return New-EuResult -Name $Name -Status done -Group clean -Restart -Detail 'Restart the PC to finish.' }
    New-EuResult -Name $Name -Status done -Group clean
}

# What Disk Cleanup may remove. Downloads, the Recycle Bin, old Windows installs,
# drivers and Defender files are not on this list. Neither are "Upgrade Discarded Files" and
# "Old ChkDsk Files": those can hold pieces of someone's own files.
function Get-EuDiskCleanupList {
    'Active Setup Temp Folders', 'D3D Shader Cache', 'Delivery Optimization Files', 'Downloaded Program Files',
    'Internet Cache Files', 'Setup Log Files', 'System error memory dump files',
    'System error minidump files', 'Temporary Setup Files', 'Thumbnail Cache', 'Update Cleanup',
    'Windows Error Reporting Files', 'Windows Upgrade Log Files'
}

function Clear-EuSystemFile {
    param([string]$Name)
    $number = 777
    $flag = 'StateFlags0777'
    $base = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches'
    $tool = Get-EuSystemTool 'cleanmgr.exe'
    $handlers = @(Get-EuDiskCleanupList)
    if (-not $global:Eu.Preview) {
        if (-not (Test-Path -LiteralPath $tool)) { return New-EuResult -Name $Name -Status skipped -Group clean -Detail 'Disk Cleanup is not on this PC.' }
        $handlers = @($handlers | Where-Object { Test-Path -LiteralPath "$base\$_" })
        if (-not $handlers.Count) { return New-EuResult -Name $Name -Status skipped -Group clean -Detail 'Disk Cleanup has nothing to offer on this PC.' }
    }
    $drive = "$env:SystemDrive\"
    $free = [long]0
    try {
        # A value left from before would make Disk Cleanup remove something we did not choose.
        if (-not $global:Eu.Preview) { Remove-EuDiskPreset -Base $base -Flag $flag }
        foreach ($handler in $handlers) { Set-EuRegistryValue -Path "$base\$handler" -Name $flag -Value 2 -ValueKind DWord }
        if (-not $global:Eu.Preview) { $free = Get-EuFreeSpace $drive }
        $run = Invoke-EuTool -File $tool -Arguments "/sagerun:$number" -Kind cleanup -ShowWindow -AnyExit -ExpectSec 300 -TimeoutSec 1200
    }
    finally {
        if ($global:Eu.Preview) {
            foreach ($handler in $handlers) { Remove-EuRegistryValue -Path "$base\$handler" -Name $flag }
        }
        else { Remove-EuDiskPreset -Base $base -Flag $flag }
    }
    if ($run.TimedOut) { return New-EuResult -Name $Name -Status failed -Group clean -Detail 'Disk Cleanup took too long and was stopped.' }
    if ($run.ExitCode -ne 0) { return New-EuResult -Name $Name -Status failed -Group clean -Detail "Disk Cleanup stopped with code $($run.ExitCode)." }
    $detail = ''
    if (-not $global:Eu.Preview) { $detail = "Freed $(Format-EuSize ([math]::Max([long]0, (Get-EuFreeSpace $drive) - $free)))." }
    New-EuResult -Name $Name -Status done -Group clean -Detail $detail
}

# Takes our preset out of every Disk Cleanup entry.
function Remove-EuDiskPreset {
    param([string]$Base, [string]$Flag)
    foreach ($key in @(Get-ChildItem -LiteralPath $Base -ErrorAction Stop)) {
        if (@($key.GetValueNames()) -contains $Flag) {
            Remove-EuRegistryValue -Path "$Base\$($key.PSChildName)" -Name $Flag
        }
    }
}

function Invoke-EuCleanup {
    param([Parameter(Mandatory = $true)][string]$Id)
    $data = (Get-EuData 'repairs').cleanup
    $item = @(@($data.quick) + @($data.deep) | Where-Object { $_.id -eq $Id })
    if (-not $item.Count) { throw "There is no cleanup called $Id." }
    $name = [string]$item[0].name
    switch ($Id) {
        'temp-files' { Clear-EuTempFile -Name $name }
        'recycle-bin' { Clear-EuBin -Name $name }
        'old-updates' { Clear-EuOldUpdate -Name $name }
        'system-files' { Clear-EuSystemFile -Name $name }
    }
}
