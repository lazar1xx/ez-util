# The Cleanup tab: Quick clean, Deep clean and two Windows pages.

function Get-EuCleanPicks {
    $clean = (Get-EuData 'repairs').cleanup
    @($clean.quick) + @($clean.deep) | Where-Object { $global:EuUi.Clean[$_.id] }
}

function New-EuCleanCard([string]$Title, [string]$Text, $Items) {
    $name = New-EuHeading $Title -Size 20 -Line 25
    $desc = New-EuText $Text -Size 14 -Line 20 -Color sub -Margin '0,3,0,0'
    $list = New-EuStack -Children @($name, $desc)
    $first = $true
    foreach ($i in @($Items)) {
        $words = New-EuStack -Children @((New-EuText $i.name -Line 20 -Weight SemiBold), (New-EuText $i.note -Size 14 -Line 20 -Color sub))
        $c = New-EuCheck -Content $words -Style EuCheckCard -Checked $global:EuUi.Clean[$i.id] -Do clean -Arg $i.id -Name $i.name
        $c.MinHeight = 64
        $c.Padding = '0,8'
        if ($first) { $c.Margin = '0,14,0,0'; $first = $false }
        [void]$list.Children.Add($c)
    }
    New-EuBorder -Child $list -Background raise -Radius 14 -Padding '20,20,20,10'
}

# A line with a title, a quiet note and one button.
function New-EuActionRow {
    param([string]$Title, [string]$Note, $Button, [double]$MinHeight, [string]$NoteColor = 'sub', [double]$NoteLine = 20)
    $words = New-EuStack -Children @((New-EuText $Title -Line 20 -Weight SemiBold), (New-EuText $Note -Size 14 -Line $NoteLine -Color $NoteColor))
    $words.VerticalAlignment = 'Center'
    $words.Margin = '0,6,14,6'
    $g = New-EuGrid -Columns '*', 'Auto'
    Add-EuCell $g $words 0
    $Button.VerticalAlignment = 'Center'
    Add-EuCell $g $Button 1
    $b = New-EuBorder -Child $g -Brush line -Thickness '0,1,0,0'
    $b.MinHeight = $MinHeight
    $b
}

function New-EuCleanupPage {
    $clean = (Get-EuData 'repairs').cleanup
    $head = New-EuPageHeading 'Cleanup' 'Frees up space. Your Downloads and personal files are never touched.'
    $cards = New-EuColumnGrid -Count 2 -Gap 14 -Items @(
        (New-EuCleanCard 'Quick clean' 'Safe to run any time' $clean.quick),
        (New-EuCleanCard 'Deep clean' 'For slow or full PCs. This can take a while' $clean.deep)
    )
    $open = New-EuStack
    foreach ($o in @($clean.open)) {
        $b = New-EuButton -Text $o.button -Style EuSecond -Do open -Arg (@($o.how)[0]) -Name ($o.button + ': ' + $o.name) -Padding '18,0'
        [void]$open.Children.Add((New-EuActionRow -Title $o.name -Note $o.note -Button $b -MinHeight 67))
    }
    $rest = New-EuScroll (New-EuStack -Gap 18 -Children @($cards, $open))
    New-EuPage -Children @($head, $rest) -Gap 18
}
