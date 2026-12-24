# The Apps tab: eight tiles.

function Get-EuAppPicks {
    (Get-EuData 'apps').apps | Where-Object { $global:EuUi.Apps[$_.name] }
}

# Letters stand in for app icons.
function Get-EuAppMark([string]$Name) {
    switch ($Name) {
        'EA app' { 'EA' }
        'Brave' { 'Br' }
        default { $Name.Substring(0, 1) }
    }
}

function New-EuAppsPage {
    $head = New-EuPageHeading 'Apps' 'Tick what you want and install it all in one go.'
    $tiles = @()
    foreach ($a in @((Get-EuData 'apps').apps)) {
        $letters = New-EuHeading (Get-EuAppMark $a.name) -Size 22 -Line 28
        $letters.HorizontalAlignment = 'Center'
        $letters.VerticalAlignment = 'Center'
        $mark = New-EuBorder -Child $letters -Background line2 -Radius 13
        $mark.Width = 52
        $mark.Height = 52
        $mark.HorizontalAlignment = 'Left'
        $mark.VerticalAlignment = 'Top'
        $words = New-EuStack -Children @((New-EuText $a.name -Size 16 -Line 21 -Weight SemiBold), (New-EuText $a.kind -Size 14 -Line 19 -Color sub -Margin '0,1,0,0'))
        $words.VerticalAlignment = 'Bottom'
        $inside = New-EuGrid -Columns '*' -Rows 'Auto', '*'
        Add-EuCell $inside $mark 0 0
        Add-EuCell $inside $words 0 1
        $c = New-EuCheck -Content $inside -Style EuTile -Checked ([bool]$global:EuUi.Apps[$a.name]) -Do app -Arg $a.name -Name $a.name
        $c.MinHeight = 164
        $tiles += $c
    }
    New-EuPage -Children @($head, (New-EuScroll (New-EuColumnGrid -Items $tiles -Count 4 -Gap 12 -RowGap 12))) -Gap 20
}
