# Start, Myths and Guides: a list on the left, details on the right.

function New-EuReadingPage([string]$Tab) {
    $ui = $global:EuUi
    $list = @((Get-EuData 'content').$Tab)
    $at = [int]$ui.Pick[$Tab]
    $item = $list[$at]

    switch ($Tab) {
        'Start' { $head = New-EuPageHeading 'Check your hardware first' 'A setup mistake here can cost more FPS than most Windows tweaks give back.' }
        'Myths' { $head = New-EuPageHeading 'Myths' 'Popular tweaks this app skips, and the reason for each one.' }
        default { $head = New-EuPageHeading 'Guides' 'Things worth doing by hand, in plain steps.' }
    }

    $rows = New-EuStack
    for ($i = 0; $i -lt $list.Count; $i++) {
        $r = $list[$i]
        $line = New-EuGrid -Columns '*', 'Auto'
        $name = New-EuText $r.name -Line 20
        $name.VerticalAlignment = 'Center'
        Add-EuCell $line $name 0
        $side = New-EuText ([string]$r.side) -Size 13 -Color sub -Weight Normal -Margin '10,0,0,0'
        $side.VerticalAlignment = 'Center'
        Add-EuCell $line $side 1
        $b = New-EuRadio -Content $line -Style EuListRow -Checked ($i -eq $at) -Do pick -Arg $i -Name $r.name -Group EuList
        $b.MinHeight = 46
        if ($i) { $b.Margin = '0,2,0,0' }
        [void]$rows.Children.Add($b)
    }

    $detail = New-EuStack
    Add-EuChild $detail @((New-EuHeading $item.name -Size 21 -Line 26)) 16
    if ($item.big) {
        $big = New-EuHeading $item.big -Size 46 -Line 46 -Color ic -Tracking -0.03
        Add-EuChild $detail @($big) 16
    }
    Add-EuChild $detail @((New-EuText $item.caption -Line 22 -Color sub)) 16

    # The step list keeps its place even when empty, as in the design.
    $steps = New-EuStack
    $n = 0
    foreach ($s in @($item.steps)) {
        $n++
        $line = New-EuGrid -Columns '16', '12', '*'
        Add-EuCell $line (New-EuText "$n" -Line 22 -Weight SemiBold -Color sub) 0
        Add-EuCell $line (New-EuText $s -Line 22) 2
        Add-EuChild $steps @($line) 10
    }
    Add-EuChild $detail @($steps) 16
    if ($item.note) { Add-EuChild $detail @((New-EuText $item.note -Size 14 -Line 21 -Color sub)) 16 }

    $actions = New-Object Windows.Controls.WrapPanel
    foreach ($text in @($item.buttons)) {
        if (-not $text) { continue }
        $b = New-EuButton -Text $text -Style EuSecond -Do open -Arg (Get-EuButtonTarget $text) -Padding '18,0'
        $b.Margin = '0,0,10,0'
        [void]$actions.Children.Add($b)
    }
    if ($item.link) {
        $label = 'See the test'
        if ($item.link -match 'microsoft\.com|ea\.com') { $label = 'See the source' }
        if ($Tab -eq 'Guides') { $label = 'Where this comes from' }
        $words = New-EuText $label -Line 20
        $words.TextDecorations = [Windows.TextDecorations]::Underline
        $b = New-EuButton -Text $label -Style EuLink -Do open -Arg $item.link
        $b.Content = $words
        [void]$actions.Children.Add($b)
    }
    Add-EuChild $detail @($actions) 16

    $body = New-EuGrid -Columns '292', '16', '*'
    Add-EuCell $body (New-EuScroll $rows) 0
    $scroll = New-EuScroll $detail
    Add-EuCell $body (New-EuBorder -Child $scroll -Background raise -Radius 14 -Padding '26,24') 2

    New-EuPage -Children @($head, $body) -Gap 18 -Margin '28,24,28,24'
}
