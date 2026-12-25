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
# With -Only, just the files with such a name go, and every folder stays.
function Clear-EuFolder {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [datetime]$Before = [datetime]::MaxValue,
        [string]$Only = ''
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
            if ($item.Name -like 'ez-util*') { continue }
            if ($item -is [IO.DirectoryInfo]) {
                $pending.Push($item)
                $folders.Add($item)
                continue
            }
            if ($Only -and $item.Name -notlike $Only) { continue }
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
    if ($Only) { return $freed }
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
    $run = Invoke-EuTool -File (Get-EuSystemTool 'Dism.exe') -Arguments '/Online', '/Cleanup-Image', '/StartComponentCleanup' -Ok 0, 3010, (Get-EuPendingCode) -Kind cleanup -ExpectSec 300 -TimeoutSec 3600
    if ($run.ExitCode -eq (Get-EuPendingCode)) { return New-EuResult -Name $Name -Status failed -Group clean -Restart -Detail (Get-EuPendingText) }
    if ($run.ExitCode -eq 3010) { return New-EuResult -Name $Name -Status done -Group clean -Restart -Detail 'Restart the PC to finish.' }
    New-EuResult -Name $Name -Status done -Group clean
}

# Old error reports, crash files, and update files kept for other PCs. Windows makes all of these
# again when it needs them. This does not start Disk Cleanup: that program does its work but often
# stays open until someone moves the mouse (tested on both machines).
function Clear-EuSystemFile {
    param([string]$Name)
    $user = Get-EuUser
    $reports = foreach ($base in "$env:ProgramData\Microsoft\Windows\WER", "$($user.LocalAppData)\Microsoft\Windows\WER") {
        "$base\ReportArchive"
        "$base\ReportQueue"
    }
    $crashes = "$env:SystemRoot\Minidump", "$env:SystemRoot\LiveKernelReports"
    $big = "$env:SystemRoot\MEMORY.DMP"

    $drive = "$env:SystemDrive\"
    $free = [long]0
    if (-not $global:Eu.Preview) { $free = Get-EuFreeSpace $drive }
    foreach ($folder in $reports) { [void](Invoke-EuWrite -Kind cleanup -Target $folder -Do { Clear-EuFolder -Path $folder }) }
    foreach ($folder in $crashes) { [void](Invoke-EuWrite -Kind cleanup -Target "$folder\*.dmp" -Do { Clear-EuFolder -Path $folder -Only '*.dmp' }) }
    Invoke-EuWrite -Kind cleanup -Target $big -Do {
        if (Test-Path -LiteralPath $big -PathType Leaf) {
            try { Remove-Item -LiteralPath $big -Force -ErrorAction Stop }
            catch { Write-Verbose "In use: $big" }
        }
    }
    Set-EuProgress -Part 0.5
    $problem = ''
    try {
        Invoke-EuWrite -Kind cleanup -Target 'update files kept for other PCs' -Do {
            Delete-DeliveryOptimizationCache -Force -ErrorAction Stop | Out-Null
        }
    }
    catch { $problem = 'Windows kept its shared update files. The rest was cleared.' }
    if ($problem) { return New-EuResult -Name $Name -Status failed -Group clean -Detail $problem }
    $detail = ''
    if (-not $global:Eu.Preview) { $detail = "Freed $(Format-EuSize ([math]::Max([long]0, (Get-EuFreeSpace $drive) - $free)))." }
    New-EuResult -Name $Name -Status done -Group clean -Detail $detail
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
