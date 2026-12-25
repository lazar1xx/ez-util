# The Debloat tab: the big three on top, then the list picked on the left.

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
    $lists = @(@('commonJunk', 'Common junk', 'Already ticked'), @('usefulToSome', 'Useful to some people', 'Tick what you never use'))
    $choices = foreach ($l in $lists) { New-EuChoice $l[1] $l[2] ($ui.DebloatTab -eq $l[0]) debtab $l[0] EuDebloat }
    Set-EuSide -Title 'Debloat' -Text 'Untick anything you want to keep.' -Items $choices

    $big = foreach ($a in @($data.special)) {
        New-EuCheckRow -Content (New-EuRowWords $a.name (ConvertTo-EuText $a.note)) -Checked $ui.Debloat[$a.name] -Do debloat -Arg $a.name -Name $a.name
    }
    $rows = foreach ($a in @($data.($ui.DebloatTab))) {
        $c = New-EuCheck -Content (New-EuText $a.name -Line 20) -Style EuCheck -Checked $ui.Debloat[$a.name] -Do debloat -Arg $a.name -Name $a.name
        $c.MinHeight = 42
        if ($ui.Short) { $c.MinHeight = 35 }
        $c
    }
    $title = @($lists | Where-Object { $_[0] -eq $ui.DebloatTab })[0][1]
    New-EuPage -Children @((New-EuList $big), (New-EuSection $title '' (New-EuColumnGrid -Items $rows -Count 2 -Gap 32)))
}
