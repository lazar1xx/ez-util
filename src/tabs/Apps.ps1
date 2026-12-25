# The Apps tab: one list.

function Get-EuAppPicks {
    (Get-EuData 'apps').apps | Where-Object { $global:EuUi.Apps[$_.name] }
}

function New-EuAppsPage {
    Set-EuSide -Title 'Apps' -Text 'Tick what you want and install it all in one go.'
    $rows = foreach ($a in @((Get-EuData 'apps').apps)) {
        New-EuCheckRow -Content (New-EuRowWords $a.name $a.kind) -Checked ([bool]$global:EuUi.Apps[$a.name]) -Do app -Arg $a.name -Name $a.name
    }
    New-EuPage -Children @(New-EuList $rows)
}
