# Working: the steps in the left panel, and one large percentage with a bar on the page.

function New-EuWorkStep([string]$Name) {
    $tick = New-EuIcon (Get-EuIconData 'Done') 18 sidetx -Thickness 2.4
    $dot = New-Object Windows.Shapes.Ellipse
    $dot.Width = 9
    $dot.Height = 9
    $dot.StrokeThickness = 1.5
    $mark = New-EuGrid
    $mark.VerticalAlignment = 'Center'
    [void]$mark.Children.Add($tick)
    [void]$mark.Children.Add($dot)
    $text = New-EuText $Name -Line 20
    $g = New-EuGrid -Columns '18', '12', '*'
    Add-EuCell $g $mark 0
    Add-EuCell $g $text 2
    $row = New-EuBorder -Child $g -Radius 8 -Padding '12,9'
    @{ Row = $row; Tick = $tick; Dot = $dot; Text = $text; State = '' }
}

function Set-EuWorkStep($Step, [string]$State) {
    if ($Step.State -eq $State) { return }
    $Step.State = $State
    $done = $State -eq 'done'
    $now = $State -eq 'now'
    $Step.Tick.Visibility = 'Collapsed'
    $Step.Dot.Visibility = 'Visible'
    if ($done) { $Step.Tick.Visibility = 'Visible'; $Step.Dot.Visibility = 'Collapsed' }
    $ink = 'sidesub'
    if ($done -or $now) { $ink = 'sidetx' }
    Set-EuColor $Step.Text ([Windows.Controls.TextBlock]::ForegroundProperty) $ink
    Set-EuColor $Step.Dot ([Windows.Shapes.Shape]::StrokeProperty) $ink
    $Step.Dot.Fill = $null
    $Step.Row.Background = $null
    $weight = 'Normal'
    $family = 'Segoe UI Variable Text, Segoe UI'
    if ($now) {
        Set-EuColor $Step.Dot ([Windows.Shapes.Shape]::FillProperty) sidetx
        Set-EuColor $Step.Row ([Windows.Controls.Border]::BackgroundProperty) pick
        $weight = 'SemiBold'
        $family = 'Segoe UI'
    }
    $Step.Text.FontWeight = $weight
    $Step.Text.FontFamily = New-Object Windows.Media.FontFamily $family
}

function New-EuWorkPage {
    $ui = $global:EuUi
    $steps = @()
    $job = $global:Eu.Job
    if ($job) { $steps = @(foreach ($s in @($job.Steps)) { New-EuWorkStep $s.Name }) }
    Set-EuSide -Title 'Working' -Text "Keep this window open until it's done." -Items @($steps | ForEach-Object { $_.Row })

    $pct = New-EuHeading '0%' -Size 96 -Line 100 -Color acc -Tracking -0.04
    $now = New-EuHeading '' -Size 24 -Line 30
    $now.Margin = '0,10,0,26'

    # The bar is two columns whose widths are the done and the remaining part.
    $bar = New-EuGrid -Columns '*', '*'
    $fill = New-EuBorder -Background acc -Radius 3
    $track = New-EuBorder -Background line -Radius 3
    [Windows.Controls.Grid]::SetColumnSpan($track, 2)
    Add-EuCell $bar $track 0
    Add-EuCell $bar $fill 0
    $bar.Height = 6
    Set-EuName $bar 'Progress'

    $ui.Work = @{ Now = $now; Percent = $pct; Bar = $bar; Fill = $fill; Steps = $steps }
    Update-EuWork

    $all = New-EuStack -Children @($pct, $now, $bar)
    $all.VerticalAlignment = 'Center'
    $all.Margin = '36,0,36,48'
    New-EuLimit $all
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
