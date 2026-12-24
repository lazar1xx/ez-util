# The Debloat tab: three big cards and two lists.

function Get-EuDebloatEntries {
    $data = Get-EuData 'debloat'
    @($data.special) + @($data.commonJunk) + @($data.usefulToSome)
}

function Get-EuDebloatPicks {
    Get-EuDebloatEntries | Where-Object { $global:EuUi.Debloat[$_.name] }
}

function New-EuDebloatPage {
    $ui = $global:EuUi
    $data = Get-EuData 'debloat'
    $head = New-EuPageHeading 'Debloat' 'Common junk is already ticked. Untick anything you want to keep.'

    $cards = @()
    foreach ($a in @($data.special)) {
        $name = New-EuHeading $a.name -Size 18 -Line 22
        $name.Margin = '0,0,28,0'
        $words = @($name, (New-EuText (ConvertTo-EuText $a.note) -Size 14 -Line 19 -Color sub -Margin '0,6,0,0'))
        $tall = 112
        if ($ui.Short) { $words = @($name); $tall = 52 }
        $c = New-EuCheck -Content (New-EuStack -Children $words) -Style EuBigCard -Checked $ui.Debloat[$a.name] -Do debloat -Arg $a.name -Name $a.name
        $c.MinHeight = $tall
        $cards += $c
    }

    $tabs = New-EuStack -Across
    foreach ($t in @(@('commonJunk', 'Common junk'), @('usefulToSome', 'Useful to some people'))) {
        $b = New-EuRadio -Content $t[1] -Style EuChip -Checked ($ui.DebloatTab -eq $t[0]) -Do debtab -Arg $t[0] -Name $t[1] -Group EuDebloat
        $b.Height = 44
        $b.Padding = '14,0'
        Add-EuChild $tabs @($b) 4
    }

    $rows = @()
    foreach ($a in @($data.($ui.DebloatTab))) {
        $c = New-EuCheck -Content (New-EuText $a.name -Line 20) -Style EuCheck -Checked $ui.Debloat[$a.name] -Do debloat -Arg $a.name -Name $a.name
        $c.MinHeight = 45
        $rows += $c
    }
    $list = New-EuScroll (New-EuColumnGrid -Items $rows -Count 3 -Gap 24)

    New-EuPage -Children @($head, (New-EuColumnGrid -Items $cards -Count 3 -Gap 12), $tabs, $list) -Gap 16
}
