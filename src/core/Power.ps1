# One setting inside the current power plan. The choice of plan never changes.

function Get-EuPowercfg {
    if ($env:SystemRoot) { return "$env:SystemRoot\System32\powercfg.exe" }
    'powercfg.exe'
}

function Invoke-EuPowerAction {
    param($Action, [string]$Way)
    if ($Way -eq 'Apply') { $ac = $Action.applyAC; $dc = $Action.applyDC }
    else { $ac = $Action.defaultAC; $dc = $Action.defaultDC }
    $tool = Get-EuPowercfg
    $where = @('SCHEME_CURRENT', $Action.subgroup, $Action.setting)
    [void](Invoke-EuNative -File $tool -Arguments (@('/setacvalueindex') + $where + "$ac") -Target "powercfg plugged in $ac")
    [void](Invoke-EuNative -File $tool -Arguments (@('/setdcvalueindex') + $where + "$dc") -Target "powercfg on battery $dc")
    # Re-reads the current plan so the change counts now.
    [void](Invoke-EuNative -File $tool -Arguments @('/setactive', 'SCHEME_CURRENT') -Target 'powercfg setactive SCHEME_CURRENT')
    'done'
}

# The words in this output are translated, the numbers are not: the last two are plugged in and on battery.
function Get-EuPowerValue {
    param([string]$Subgroup, [string]$Setting)
    $text = & (Get-EuPowercfg) /qh SCHEME_CURRENT $Subgroup $Setting | Out-String
    if ($LASTEXITCODE -ne 0) { throw "powercfg could not read the setting (exit code $LASTEXITCODE)." }
    $numbers = @([regex]::Matches($text, '0x[0-9a-fA-F]{8}') | ForEach-Object { [Convert]::ToInt64($_.Value, 16) })
    if ($numbers.Count -lt 2) { throw 'powercfg did not show the setting.' }
    New-Object psobject -Property @{ AC = $numbers[$numbers.Count - 2]; DC = $numbers[$numbers.Count - 1] }
}

function Test-EuPowerAction {
    param($Action, [string]$Way)
    if ($Way -eq 'Apply') { $ac = $Action.applyAC; $dc = $Action.applyDC }
    else { $ac = $Action.defaultAC; $dc = $Action.defaultDC }
    $now = Get-EuPowerValue -Subgroup $Action.subgroup -Setting $Action.setting
    if ($now.AC -ne $ac -or $now.DC -ne $dc) { 'power setting' }
}
