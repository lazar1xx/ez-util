# The Fix-it tab: repairs on the left, "put things back" on the right.

function New-EuFixColumn([string]$Title, $Items) {
    $list = New-EuStack
    $heading = New-EuHeading $Title -Size 20 -Line 25
    $heading.Margin = '0,0,0,12'
    [void]$list.Children.Add($heading)
    foreach ($f in @($Items)) {
        $color = 'sub'
        if ($f.warning) { $color = 'warn' }
        $b = New-EuButton -Text $f.button -Style EuSecond -Do fix -Arg $f.id -Name ($f.button + ': ' + $f.name) -Padding '14,0'
        $b.MinWidth = 84
        [void]$list.Children.Add((New-EuActionRow -Title $f.name -Note $f.note -Button $b -MinHeight 73 -NoteColor $color -NoteLine 19))
    }
    $list.VerticalAlignment = 'Top'
    $list
}

function New-EuFixPage {
    $data = Get-EuData 'repairs'
    $head = New-EuPageHeading 'Fix-it' 'Something not working? Each button does one repair.'
    $cols = New-EuColumnGrid -Count 2 -Gap 32 -Items @(
        (New-EuFixColumn 'Repairs' $data.repairs),
        (New-EuFixColumn 'Put things back' $data.putBack)
    )
    New-EuPage -Children @($head, (New-EuScroll $cols)) -Gap 20 -Margin '28,24,28,24'
}

function Start-EuFix([string]$Id) {
    if ($Id -eq 'restore-points') { Open-EuLink 'rstrui.exe'; return }
    Start-EuRun -Plan (New-EuPlan -Kind fix -Ids $Id) -Kind fix
}
