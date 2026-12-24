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

    $top = New-EuGrid -Columns '*', 'Auto'
    Add-EuCell $top (New-EuText $title -Line 20 -Weight SemiBold) 0
    if ($Tweak.label -and -not $undo) {
        $color = 'sub'
        if ($Tweak.label -eq 'Warning') { $color = 'warn' }
        $tag = New-EuText $Tweak.label -Size 13 -Line 18 -Color $color -Margin '10,1,0,0'
        Add-EuCell $top $tag 1
    }
    $note = New-EuText '' -Size 14 -Line 20
    Set-EuTweakNote $note $Tweak $on

    $arg = @{ Tweak = $Tweak; Note = $note }
    $c = New-EuCheck -Content (New-EuStack -Children @($top, $note)) -Style EuCheck -Checked $on -Do tweak -Arg $arg -Name $title
    $c.MinHeight = 62
    $c.Padding = '0,11'
    if ($global:EuUi.Short) {
        $c.MinHeight = 52
        $c.Padding = '0,6'
    }
    $c.VerticalContentAlignment = 'Top'
    $c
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
    $head = New-EuPageHeading 'Optimize' 'Pick how far you want to go. You see every change before it happens.'

    $cards = @()
    foreach ($m in @(@('Safe', 'Low-risk settings only'), @('Gaming', 'Safe, debloat and gaming'), @('Custom', 'Choose every tweak yourself'))) {
        $on = $ui.Mode -eq $m[0]
        $sub = 'sub'
        if ($on) { $sub = 'accsub' }
        $ink = 'tx'
        if ($on) { $ink = 'onacc' }
        $name = New-EuHeading $m[0] -Size 20 -Line 25 -Color $ink
        $words = @($name, (New-EuText $m[1] -Size 14 -Line 19 -Color $sub -Margin '0,3,0,0'))
        $tall = 78
        if ($ui.Short) { $words = @($name); $tall = 46 }
        $b = New-EuRadio -Content (New-EuStack -Children $words) -Style EuMode -Checked $on -Do mode -Arg $m[0] -Name $m[0] -Group EuModes
        $b.MinHeight = $tall
        $cards += $b
    }
    $parts = @($head, (New-EuColumnGrid -Items $cards -Count 3 -Gap 12))

    if ($ui.Mode -eq 'Custom') {
        $groups = New-EuStack -Across
        foreach ($g in @((Get-EuData 'tweaks').groups)) {
            $b = New-EuRadio -Content $g -Style EuChip -Checked ($g -eq $ui.Group) -Do group -Arg $g -Name $g -Group EuGroups
            $b.Height = 44
            Add-EuChild $groups @($b) 4
        }
        $ways = New-EuStack -Across
        foreach ($way in 'Apply', 'Windows default') {
            $b = New-EuRadio -Content $way -Style EuSeg -Checked ($way -eq $ui.Way) -Do way -Arg $way -Name $way -Group EuWays
            $b.Height = 40
            [void]$ways.Children.Add($b)
        }
        $bar = New-EuGrid -Columns '*', 'Auto'
        Add-EuCell $bar $groups 0
        $box = New-EuBorder -Child $ways -Background raise -Radius 12 -Padding '3'
        Add-EuCell $bar $box 1
        $parts += $bar
        $tweaks = @((Get-EuData 'tweaks').tweaks | Where-Object { $_.group -eq $ui.Group })
    }
    else { $tweaks = @(Get-EuPresetRows $ui.Mode) }

    $rows = @(foreach ($t in $tweaks) { New-EuTweakRow $t })
    $parts += New-EuScroll (New-EuColumnGrid -Items $rows -Count 2 -Gap 28)
    New-EuPage -Children $parts -Gap 16
}
