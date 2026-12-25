# Start, Myths and Guides: the list stands in the left panel, the details on the page.

function New-EuReadingPage([string]$Tab) {
    $ui = $global:EuUi
    $list = @((Get-EuData 'content').$Tab)
    $at = [int]$ui.Pick[$Tab]
    $item = $list[$at]

    switch ($Tab) {
        'Start' {
            $intro = 'Check your hardware first. A mistake here can cost more FPS than tweaks give back.'
            if ($global:Eu.Windows -eq 10) { $intro = 'Updates first, then your hardware. Mistakes there cost FPS.' }
        }
        'Myths' { $intro = 'Popular tweaks this app skips, and why.' }
        default { $intro = 'Worth doing by hand, in plain steps.' }
    }

    # A short window has less air between things, so the buttons at the end stay in sight.
    $tall = 38; $digits = 60; $step = 48
    if ($ui.Short) { $tall = 31; $digits = 44; $step = 38 }
    # Start has one more row on Windows 10. A little less air, and the panel needs no scroll bar.
    if ($Tab -eq 'Start' -and $list.Count -gt 8) { $tall -= 4 }

    $rows = for ($i = 0; $i -lt $list.Count; $i++) {
        $r = $list[$i]
        $line = New-EuGrid -Columns '*', 'Auto'
        Add-EuCell $line (New-EuText $r.name -Line 20) 0
        Add-EuCell $line (New-EuText ([string]$r.side) -Size 13 -Line 20 -Color sidesub -Weight Normal -Margin '10,0,0,0') 1
        $b = New-EuRadio -Content $line -Style EuListRow -Checked ($i -eq $at) -Do pick -Arg $i -Name $r.name -Group EuList
        $b.MinHeight = $tall
        $b
    }
    Set-EuSide -Title $Tab -Text $intro -Items $rows

    $caption = New-EuText $item.caption -Size 16 -Line 24 -Color sub
    $caption.MaxWidth = 560
    $caption.HorizontalAlignment = 'Left'
    $words = @(New-EuHeading $item.name -Size 26 -Line 32 -Tracking -0.01)
    if ($item.big) { $words += New-EuHeading $item.big -Size $digits -Line ($digits + 2) -Color acc -Tracking -0.03 }
    $words += $caption
    $parts = @(New-EuStack -Gap 14 -Children $words)

    $n = 0
    $steps = @(foreach ($s in @($item.steps)) {
            if (-not $s) { continue }
            $n++
            New-EuPlainRow -Lead (New-EuText "$n" -Line 20 -Weight SemiBold -Color sub) -Content (New-EuText $s -Line 20) -MinHeight $step -Padding "0,$(($step - 21) / 2)"
        })
    if ($steps.Count) { $parts += New-EuList $steps }
    if ($item.note) { $parts += New-EuText $item.note -Size 14 -Line 20 -Color sub }

    $actions = New-Object Windows.Controls.WrapPanel
    foreach ($text in @($item.buttons)) {
        if (-not $text) { continue }
        $b = New-EuButton -Text $text -Style EuSecond -Do open -Arg (Get-EuButtonTarget $text) -Height 40
        $b.Margin = '0,0,18,0'
        [void]$actions.Children.Add($b)
    }
    if ($item.link) {
        $label = 'See the test'
        if ($item.link -match 'microsoft\.com|ea\.com') { $label = 'See the source' }
        if ($Tab -eq 'Guides') { $label = 'Where this comes from' }
        $words = New-EuText $label -Line 20
        $words.TextDecorations = [Windows.TextDecorations]::Underline
        $b = New-EuButton -Text $label -Style EuLink -Do open -Arg $item.link -Height 40
        $b.Content = $words
        [void]$actions.Children.Add($b)
    }
    if ($actions.Children.Count) { $parts += $actions }
    New-EuPage -Children $parts -Gap 20
}
