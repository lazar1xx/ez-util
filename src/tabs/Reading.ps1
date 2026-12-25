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

    # A short window has less air between things, so the buttons at the end stay in sight.
    $tall = 46; $air = 16; $digits = 46; $inside = '26,24'
    if ($ui.Short) { $tall = 38; $air = 10; $digits = 34; $inside = '24,16' }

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
        $b.MinHeight = $tall
        if ($i) { $b.Margin = '0,2,0,0' }
        [void]$rows.Children.Add($b)
    }

    $detail = New-EuStack
    Add-EuChild $detail @((New-EuHeading $item.name -Size 21 -Line 26)) $air
    if ($item.big) {
        $big = New-EuHeading $item.big -Size $digits -Line $digits -Color ic -Tracking -0.03
        Add-EuChild $detail @($big) $air
    }
    Add-EuChild $detail @((New-EuText $item.caption -Line 22 -Color sub)) $air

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
    Add-EuChild $detail @($steps) $air
    if ($item.note) { Add-EuChild $detail @((New-EuText $item.note -Size 14 -Line 21 -Color sub)) $air }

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
    Add-EuChild $detail @($actions) $air

    $body = New-EuGrid -Columns '292', '16', '*'
    Add-EuCell $body (New-EuScroll $rows) 0
    $scroll = New-EuScroll $detail
    Add-EuCell $body (New-EuBorder -Child $scroll -Background raise -Radius 14 -Padding $inside) 2

    New-EuPage -Children @($head, $body) -Gap 18 -Margin '28,24,28,24'
}
