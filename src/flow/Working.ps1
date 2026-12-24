# Working: the current step, a percentage, one bar and the list of steps.

function New-EuWorkStep([string]$Name) {
    $ring = New-Object Windows.Shapes.Ellipse
    $ring.Width = 18.5
    $ring.Height = 18.5
    $ring.StrokeThickness = 1.5
    $tick = New-Object Windows.Shapes.Path
    $tick.Data = [Windows.Media.Geometry]::Parse('M6.3 10.2l2.5 2.5 4.9-5')
    $tick.StrokeThickness = 2
    $tick.StrokeStartLineCap = 'Round'
    $tick.StrokeEndLineCap = 'Round'
    $tick.StrokeLineJoin = 'Round'
    $icon = New-Object Windows.Controls.Grid
    $icon.Width = 20
    $icon.Height = 20
    [void]$icon.Children.Add($ring)
    [void]$icon.Children.Add($tick)
    $text = New-EuText $Name -Line 20
    $g = New-EuGrid -Columns '20', '12', '*'
    Add-EuCell $g $icon 0
    Add-EuCell $g $text 2
    @{ Row = $g; Ring = $ring; Tick = $tick; Text = $text; State = '' }
}

function Set-EuWorkStep($Step, [string]$State) {
    if ($Step.State -eq $State) { return }
    $Step.State = $State
    $fill = $null
    $line = 'ckline'
    $tick = $null
    $text = 'sub'
    if ($State -eq 'done') { $fill = 'ck'; $line = 'ck'; $tick = 'tick'; $text = 'tx' }
    if ($State -eq 'now') { $line = 'ck'; $text = 'tx' }
    if ($fill) { Set-EuColor $Step.Ring ([Windows.Shapes.Shape]::FillProperty) $fill } else { $Step.Ring.Fill = $null }
    Set-EuColor $Step.Ring ([Windows.Shapes.Shape]::StrokeProperty) $line
    if ($tick) { Set-EuColor $Step.Tick ([Windows.Shapes.Shape]::StrokeProperty) $tick } else { $Step.Tick.Stroke = $null }
    Set-EuColor $Step.Text ([Windows.Controls.TextBlock]::ForegroundProperty) $text
    $weight = 'Normal'
    if ($State -eq 'now') { $weight = 'SemiBold' }
    $Step.Text.FontWeight = $weight
    $family = 'Segoe UI Variable Text, Segoe UI'
    if ($State -eq 'now') { $family = 'Segoe UI' }
    $Step.Text.FontFamily = New-Object Windows.Media.FontFamily $family
}

function New-EuWorkPage {
    $ui = $global:EuUi
    $now = New-EuHeading '' -Size 30 -Line 36 -Tracking -0.01
    $words = New-EuStack -Gap 4 -Children @($now, (New-EuText (ConvertTo-EuText "Keep this window open until it's done.") -Line 22 -Color sub))
    $words.VerticalAlignment = 'Bottom'
    $pct = New-EuHeading '0%' -Size 46 -Line 50 -Color ic -Tracking -0.03
    $pct.Margin = '24,0,0,0'
    $pct.VerticalAlignment = 'Bottom'
    $top = New-EuGrid -Columns '*', 'Auto'
    Add-EuCell $top $words 0
    Add-EuCell $top $pct 1

    # The bar is two columns whose widths are the done and the remaining part.
    $bar = New-EuGrid -Columns '*', '*'
    $fill = New-EuBorder -Background ic -Radius 6
    $track = New-EuBorder -Background line2 -Radius 6
    [Windows.Controls.Grid]::SetColumnSpan($track, 2)
    Add-EuCell $bar $track 0
    Add-EuCell $bar $fill 0
    $bar.Height = 12
    Set-EuName $bar 'Progress'

    $list = New-EuStack
    $steps = @()
    $job = $global:Eu.Job
    if ($job) {
        foreach ($s in @($job.Steps)) {
            $step = New-EuWorkStep $s.Name
            Add-EuChild $list @($step.Row) 14
            $steps += $step
        }
    }
    $ui.Work = @{ Now = $now; Percent = $pct; Bar = $bar; Fill = $fill; Steps = $steps }
    Update-EuWork

    $all = New-EuStack -Gap 30 -Children @((New-EuStack -Gap 18 -Children @($top, $bar)), $list)
    $all.VerticalAlignment = 'Center'
    $all.Margin = '88,24'
    New-EuScroll $all
}

function Update-EuWork {
    $ui = $global:EuUi
    $work = $ui.Work
    $job = $global:Eu.Job
    if (-not $work -or -not $job) { return }

    $steps = @($job.Steps)
    $current = [string]$job.Now
    for ($i = 0; $i -lt $work.Steps.Count -and $i -lt $steps.Count; $i++) {
        Set-EuWorkStep $work.Steps[$i] $steps[$i].State
        if (-not $current -and $steps[$i].State -eq 'now') { $current = $steps[$i].Name }
    }
    Set-EuHeadingText $work.Now $current

    $target = [Math]::Max(0.0, [Math]::Min(100.0, [double]$job.Percent))
    $shown = $target
    if ($ui.Motion -and $ui.Run) {
        $shown = $ui.Run.Shown + ($target - $ui.Run.Shown) * 0.4
        if ([Math]::Abs($target - $shown) -lt 0.3) { $shown = $target }
        $ui.Run.Shown = $shown
    }
    Set-EuHeadingText $work.Percent ('{0}%' -f [int][Math]::Floor($shown))
    $work.Fill.Visibility = 'Visible'
    if ($shown -le 0) { $work.Fill.Visibility = 'Hidden' }
    $work.Bar.ColumnDefinitions[0].Width = New-Object Windows.GridLength ([Math]::Max($shown, 0.001)), ([Windows.GridUnitType]::Star)
    $work.Bar.ColumnDefinitions[1].Width = New-Object Windows.GridLength ([Math]::Max(100 - $shown, 0.001)), ([Windows.GridUnitType]::Star)
}
