# Turns one entry of tweaks.json into changes, and back again.

function Get-EuTweak {
    param([Parameter(Mandatory = $true)][string]$Id)
    $tweak = @((Get-EuData 'tweaks').tweaks | Where-Object { $_.id -eq $Id })
    if (-not $tweak.Count) { throw "There is no setting called $Id." }
    $tweak[0]
}

function Get-EuActionName {
    param($Action)
    switch ($Action.type) {
        'registry' { $Action.name }
        'registryListItem' { $Action.key }
        'service' { "the $($Action.name) service" }
        'task' { "the tasks in $($Action.path)" }
        'powercfg' { 'the power setting' }
        'dns' { 'the DNS address' }
        'netAdapterProperty' { 'the network adapter setting' }
        default { [string]$Action.type }
    }
}

function Invoke-EuTweak {
    param(
        [Parameter(Mandatory = $true)][string]$Id,
        [ValidateSet('Apply', 'Default')][string]$Way = 'Apply'
    )
    $ErrorActionPreference = 'Stop'
    $tweak = Get-EuTweak -Id $Id
    $worked = 0
    $skipped = 0
    $errors = @()
    $notes = @()
    # Windows Update is locked while it is off, so the lock comes off first and goes on last.
    $locks = $Id -eq 'windows-update' -and (Get-Command Invoke-EuUpdateBlocker -ErrorAction SilentlyContinue)
    if ($locks -and -not $global:Eu.Preview) {
        try { Unlock-EuUpdateService }
        catch { $errors += "the lock on Windows Update: $($_.Exception.Message.TrimEnd('.'))" }
    }

    foreach ($action in @($tweak.actions)) {
        try {
            $answer = @(switch ($action.type) {
                    'registry' { Invoke-EuRegistryAction -Action $action -Way $Way }
                    'registryListItem' { Invoke-EuRegistryAction -Action $action -Way $Way }
                    'service' { Invoke-EuServiceAction -Action $action -Way $Way }
                    'task' { Invoke-EuTaskAction -Action $action -Way $Way }
                    'powercfg' { Invoke-EuPowerAction -Action $action -Way $Way }
                    'dns' { Invoke-EuDnsAction -Action $action -Way $Way }
                    'netAdapterProperty' { Invoke-EuAdapterAction -Action $action -Way $Way }
                    default { throw "EZ Util does not know how to do this: $($action.type)" }
                })
            if ($answer -contains 'skipped') { $skipped++ } else { $worked++ }
            $notes += @($answer | Where-Object { $_ -ne 'done' -and $_ -ne 'skipped' })
        }
        catch { $errors += "$(Get-EuActionName $action): $($_.Exception.Message)" }
    }

    # Another program can switch a service back on while we work (seen with Windows Update). So look
    # once more when everything else is off. The check after the job still decides whether it worked.
    if ($Way -eq 'Apply' -and -not $global:Eu.Preview) {
        foreach ($action in @($tweak.actions | Where-Object { $_.type -eq 'service' })) {
            try { if (Test-EuServiceAction -Action $action -Way $Way) { [void](Invoke-EuServiceAction -Action $action -Way $Way) } }
            catch { $errors += "$(Get-EuActionName $action): $($_.Exception.Message)" }
        }
    }

    if ($Id -eq 'mouse-acceleration' -and $worked) {
        $values = @{}
        foreach ($action in @($tweak.actions)) { $values[$action.name] = [int](Get-EuWanted -Action $action -Way $Way).Value }
        try { Set-EuMouseSpeed -Speed $values.MouseSpeed -Threshold1 $values.MouseThreshold1 -Threshold2 $values.MouseThreshold2 }
        catch { $errors += $_.Exception.Message }
    }
    if ($worked -and @($tweak.actions | Where-Object { $_.path -match '\\(Themes|Explorer)(\\|$)' }).Count) {
        $global:Eu.Broadcast = $true
    }
    if ($Id -eq 'windows-update' -and $Way -eq 'Default' -and (Get-Command Repair-EuUpdateDefault -ErrorAction SilentlyContinue)) {
        try {
            foreach ($extra in @(Repair-EuUpdateDefault)) {
                if ($extra.Status -eq 'failed') { $errors += "$($extra.Name): $($extra.Detail)" }
                elseif ($extra.Detail) { $notes += $extra.Detail }
            }
        }
        catch { $errors += $_.Exception.Message }
    }

    if ($locks -and $Way -eq 'Apply' -and -not $errors.Count) {
        $why = Invoke-EuUpdateBlocker
        if ($why) { $notes += "The extra lock was not added: $($why.TrimEnd('.')). Another program can turn updates back on." }
        elseif (-not $global:Eu.Preview) { $notes += 'Locked with Windows Update Blocker by Sordum.' }
    }
    elseif ($locks -and -not $global:Eu.Preview) { $notes += @(Get-EuBlockerLeftover) }

    $status = 'done'
    $detail = $notes -join ' '
    if ($errors.Count) {
        $status = 'failed'
        $detail = "Could not change $($errors -join '; ')"
        if (-not $detail.EndsWith('.')) { $detail += '.' }
        if ($worked) { $detail += ' The rest was changed.' }
        if ($notes.Count) { $detail += ' ' + ($notes -join ' ') }
    }
    elseif (-not $worked) {
        $status = 'skipped'
        if (-not $detail) { $detail = 'There was nothing to change on this PC.' }
    }
    New-EuResult -Name $tweak.name -Status $status -Detail $detail -Group setting -Restart:([bool]$tweak.restart) -Id $Id
}

# Reads back what was just written. Returns the names that do not match, or nothing.
function Test-EuTweak {
    param(
        [Parameter(Mandatory = $true)][string]$Id,
        [ValidateSet('Apply', 'Default')][string]$Way = 'Apply'
    )
    # Preview writes nothing, so there is nothing to read back.
    if ($global:Eu.Preview) { return }
    $ErrorActionPreference = 'Stop'
    foreach ($action in @((Get-EuTweak -Id $Id).actions)) {
        try {
            switch ($action.type) {
                'registry' { Test-EuRegistryAction -Action $action -Way $Way }
                'registryListItem' { Test-EuRegistryAction -Action $action -Way $Way }
                'service' { Test-EuServiceAction -Action $action -Way $Way }
                'task' { Test-EuTaskAction -Action $action -Way $Way }
                'powercfg' { Test-EuPowerAction -Action $action -Way $Way }
                'dns' { Test-EuDnsAction -Action $action -Way $Way }
                'netAdapterProperty' { Test-EuAdapterAction -Action $action -Way $Way }
                default { Get-EuActionName $action }
            }
        }
        catch { "$(Get-EuActionName $action) (could not check: $($_.Exception.Message))" }
    }
}
