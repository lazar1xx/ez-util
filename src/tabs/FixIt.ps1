# The Fix-it tab: repairs, or the buttons that put things back.

function New-EuFixPage {
    $ui = $global:EuUi
    $lists = @(@('repairs', 'Repairs', 'When something is broken'), @('putBack', 'Put things back', 'Restore points, updates, Edge'))
    $choices = foreach ($l in $lists) { New-EuChoice $l[1] $l[2] ($ui.FixTab -eq $l[0]) fixtab $l[0] EuFixTabs }
    Set-EuSide -Title 'Fix-it' -Text 'Something not working? Each button does one repair.' -Items $choices

    $rows = foreach ($f in @((Get-EuData 'repairs').($ui.FixTab))) {
        $color = 'sub'
        if ($f.warning) { $color = 'warn' }
        $b = New-EuButton -Text $f.button -Style EuSecond -Do fix -Arg $f.id -Name ($f.button + ': ' + $f.name) -Height 36
        $b.MinWidth = 84
        New-EuPlainRow (New-EuRowWords $f.name (New-EuText $f.note -Size 14 -Line 20 -Color $color) $b -NameWidth 236)
    }
    New-EuPage -Children @(New-EuList $rows)
}

function Start-EuFix([string]$Id) {
    if ($Id -eq 'restore-points') { Open-EuLink 'rstrui.exe'; return }
    Start-EuRun -Plan (New-EuPlan -Kind fix -Ids $Id) -Kind fix
}
