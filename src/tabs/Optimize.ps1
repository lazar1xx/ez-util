# The Optimize tab: Safe, Gaming and Custom.

# "Windows default" is on: the ticked rows go back instead.
function Test-EuUndo {
    $global:EuUi.Mode -eq 'Custom' -and $global:EuUi.Way -ne 'Apply'
}

function Get-EuTweakTitle($Tweak) { ("{0} {1}" -f $Tweak.name, $Tweak.state).Trim() }

# The rows of Safe and Gaming. Gaming ends with the row that stands for the Debloat list.
function Get-EuPresetRows([string]$Mode) {
    $rows = @((Get-EuData 'tweaks').tweaks | Where-Object { @($_.presets) -contains $Mode })
    if ($Mode -eq 'Gaming') {
        $rows += [pscustomobject]@{ id = 'debloat'; name = 'Debloat Windows'; state = ''; note = 'Removes Edge, OneDrive, Copilot and more'; label = ''; warning = ''; unproven = $false; windowsDefault = '' }
    }
    $rows
}

function Test-EuTweakOn($Tweak) {
    $ui = $global:EuUi
    if ($ui.Mode -eq 'Custom') { return [bool]$ui.Custom[$Tweak.id] }
    -not $ui.Flipped[$Tweak.id]
}

# What is ticked for the current mode (in Custom, across all groups).
function Get-EuChosenTweaks {
    if ($global:EuUi.Mode -eq 'Custom') { $pool = @((Get-EuData 'tweaks').tweaks) }
    else { $pool = @(Get-EuPresetRows $global:EuUi.Mode) }
    $pool | Where-Object { Test-EuTweakOn $_ }
}

function Get-EuOptimizeCount { @(Get-EuChosenTweaks).Count }

# The second line of a row: warning, Windows default or the normal note.
function Set-EuTweakNote($Block, $Tweak, [bool]$On) {
    $text = $Tweak.note
    $color = 'sub'
    if (Test-EuUndo) { $text = 'Goes back to: ' + $Tweak.windowsDefault }
    elseif ($On -and $Tweak.warning -and -not $Tweak.unproven -and $global:EuUi.Mode -eq 'Custom') {
        $text = $Tweak.warning
        $color = 'warn'
    }
    $Block.Text = $text
    Set-EuColor $Block ([Windows.Controls.TextBlock]::ForegroundProperty) $color
}

function New-EuTweakRow($Tweak) {
    $undo = Test-EuUndo
    $on = Test-EuTweakOn $Tweak
    $title = Get-EuTweakTitle $Tweak
    if ($undo) { $title = $Tweak.name }

    $tag = $null
    if ($Tweak.label -and -not $undo) {
        $color = 'sub'
        if ($Tweak.label -eq 'Warning') { $color = 'warn' }
        $tag = New-EuText $Tweak.label -Size 13 -Line 18 -Color $color
    }
    $note = New-EuText '' -Size 14 -Line 20
    Set-EuTweakNote $note $Tweak $on
    New-EuCheckRow -Content (New-EuRowWords $title $note $tag) -Checked $on -Do tweak -Arg @{ Tweak = $Tweak; Note = $note } -Name $title
}

function Set-EuTweakPick($Control, $Arg) {
    $ui = $global:EuUi
    $on = [bool]$Control.IsChecked
    if ($ui.Mode -eq 'Custom') { $ui.Custom[$Arg.Tweak.id] = $on }
    else { $ui.Flipped[$Arg.Tweak.id] = -not $on }
    Set-EuTweakNote $Arg.Note $Arg.Tweak $on
    Update-EuFooter
}

function New-EuOptimizePage {
    $ui = $global:EuUi
    $modes = foreach ($m in @(@('Safe', 'Low-risk settings only'), @('Gaming', 'Safe, debloat and gaming'), @('Custom', 'Choose every tweak yourself'))) {
        New-EuChoice $m[0] $m[1] ($ui.Mode -eq $m[0]) mode $m[0] EuModes
    }
    Set-EuSide -Title 'Optimize' -Text 'Pick how far you want to go. You see every change before it happens.' -Items $modes

    $parts = @()
    if ($ui.Mode -eq 'Custom') {
        $groups = New-EuStack -Across
        foreach ($g in @((Get-EuData 'tweaks').groups)) {
            $b = New-EuRadio -Content $g -Style EuTab -Checked ($g -eq $ui.Group) -Do group -Arg $g -Name $g -Group EuGroups
            $b.Height = 40
            $gap = 20
            if ($ui.Narrow) { $gap = 13 }
            Add-EuChild $groups @($b) $gap
        }
        $bar = New-EuGrid -Columns '*', 'Auto'
        Add-EuCell $bar $groups 0
        Add-EuCell $bar (New-EuSwitch -Options @(@('Apply', 'Apply'), @('Windows default', 'Windows default')) -Now $ui.Way -Do way) 1
        $parts += $bar
        $tweaks = @((Get-EuData 'tweaks').tweaks | Where-Object { $_.group -eq $ui.Group })
    }
    else { $tweaks = @(Get-EuPresetRows $ui.Mode) }

    $parts += New-EuList @(foreach ($t in $tweaks) { New-EuTweakRow $t })
    New-EuPage -Children $parts -Gap 16
}
