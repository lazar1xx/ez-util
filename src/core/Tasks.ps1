# Scheduled tasks. A missing folder or task is fine.

function Get-EuTask {
    param($Action)
    try { $all = @(Get-ScheduledTask -TaskPath $Action.path -ErrorAction Stop) }
    catch {
        if ($_.CategoryInfo.Category -ne 'ObjectNotFound') { throw }
        return
    }
    $names = @($Action.names)
    $all | Where-Object { $names -contains '*' -or $names -contains $_.TaskName }
}

# Some tasks belong to Windows itself and refuse changes, even from an administrator.
function Test-EuAccessDenied {
    param($ErrorRecord)
    $ErrorRecord.CategoryInfo.Category -eq 'PermissionDenied' -or
    $ErrorRecord.FullyQualifiedErrorId -match '0x80070005' -or
    $ErrorRecord.Exception.HResult -eq -2147024891 -or
    $ErrorRecord.Exception.Message -match 'Access is denied'
}

# Tasks a normal PC keeps switched off. The Windows default leaves them alone.
function Test-EuKeptOff {
    param($Action, [string]$Way, [string]$Name)
    $Way -ne 'Apply' -and @($Action.normallyOff) -contains $Name
}

# Returns 'done' or 'skipped', plus one line naming the tasks Windows refused.
function Invoke-EuTaskAction {
    param($Action, [string]$Way)
    $state = $Action.apply
    if ($Way -ne 'Apply') { $state = $Action.default }

    if ($global:Eu.Preview) {
        foreach ($name in @($Action.names)) {
            if (Test-EuKeptOff -Action $Action -Way $Way -Name $name) { continue }
            Invoke-EuWrite -Kind task -Target "$($Action.path)$name $state"
        }
        return 'done'
    }
    $tasks = @(Get-EuTask -Action $Action)
    if (-not $tasks.Count) { return 'skipped' }

    $refused = @()
    $broken = @()
    foreach ($task in $tasks) {
        $taskName = $task.TaskName
        $taskPath = $task.TaskPath
        if (Test-EuKeptOff -Action $Action -Way $Way -Name $taskName) { continue }
        $global:Eu.Refused.Remove("$taskPath$taskName")
        try {
            Invoke-EuWrite -Kind task -Target "$taskPath$taskName $state" -Do {
                if ($state -eq 'Disabled') { Disable-ScheduledTask -TaskName $taskName -TaskPath $taskPath -ErrorAction Stop | Out-Null }
                else { Enable-ScheduledTask -TaskName $taskName -TaskPath $taskPath -ErrorAction Stop | Out-Null }
            }
        }
        catch {
            if (Test-EuAccessDenied $_) {
                $refused += $taskName
                $global:Eu.Refused["$taskPath$taskName"] = $true
            }
            else { $broken += "$taskName ($($_.Exception.Message))" }
        }
    }
    if ($broken.Count) { throw ($broken -join '; ') }
    'done'
    if ($refused.Count) { "Windows did not let these tasks change: $($refused -join ', ')." }
}

function Test-EuTaskAction {
    param($Action, [string]$Way)
    $state = $Action.apply
    if ($Way -ne 'Apply') { $state = $Action.default }
    foreach ($task in @(Get-EuTask -Action $Action)) {
        if ($global:Eu.Refused.ContainsKey("$($task.TaskPath)$($task.TaskName)")) { continue }
        if (Test-EuKeptOff -Action $Action -Way $Way -Name $task.TaskName) { continue }
        # Windows turns some of its tasks on and off by itself, seconds after we turned them on.
        if ($Way -ne 'Apply' -and @($Action.windowsDecides) -contains $task.TaskName) { continue }
        $off = [string]$task.State -eq 'Disabled'
        if ($off -ne ($state -eq 'Disabled')) { $task.TaskName }
    }
}
