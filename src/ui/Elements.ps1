# Small helpers that build parts of the window. Colors are always resource keys,
# so swapping the theme dictionary recolors everything.

function Set-EuColor($Element, $Property, [string]$Key) {
    $Element.SetResourceReference($Property, $Key)
}

function Set-EuStyle($Element, [string]$Key) {
    $Element.SetResourceReference([Windows.FrameworkElement]::StyleProperty, $Key)
}

function Set-EuName($Element, [string]$Name) {
    [Windows.Automation.AutomationProperties]::SetName($Element, $Name)
}

function New-EuText {
    param([string]$Text, [double]$Size = 15, [double]$Line = 0, [string]$Weight = '', [string]$Color = '', [switch]$Head, [string]$Margin = '')
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = $Text
    $t.FontSize = $Size
    if ($Line -le 0) { $Line = [Math]::Round($Size * 1.34) }
    $t.LineHeight = $Line
    $t.LineStackingStrategy = 'BlockLineHeight'
    $t.TextWrapping = 'Wrap'
    if ($Head) {
        $t.FontFamily = New-Object Windows.Media.FontFamily 'Segoe UI Variable Display, Segoe UI'
        $t.FontWeight = 'SemiBold'
    }
    if ($Weight) { $t.FontWeight = $Weight }
    # SemiBold needs the family that has a real semibold face.
    if ($Weight -eq 'SemiBold' -and -not $Head) { $t.FontFamily = New-Object Windows.Media.FontFamily 'Segoe UI' }
    if ($Color) { Set-EuColor $t ([Windows.Controls.TextBlock]::ForegroundProperty) $Color }
    if ($Margin) { $t.Margin = $Margin }
    $t
}

function New-EuStack {
    param([object[]]$Children, [switch]$Across, [double]$Gap = 0)
    $s = New-Object Windows.Controls.StackPanel
    if ($Across) { $s.Orientation = 'Horizontal' }
    Add-EuChild $s $Children $Gap
    $s
}

# Adds children with the same space between them.
function Add-EuChild($Panel, [object[]]$Children, [double]$Gap = 0) {
    foreach ($c in $Children) {
        if ($null -eq $c) { continue }
        if ($Gap -gt 0 -and $Panel.Children.Count -gt 0) {
            $m = $c.Margin
            if ($Panel.Orientation -eq 'Horizontal') { $m.Left = $m.Left + $Gap } else { $m.Top = $m.Top + $Gap }
            $c.Margin = $m
        }
        [void]$Panel.Children.Add($c)
    }
}

function New-EuGridLength([string]$Spec) {
    if ($Spec -eq 'Auto') { return [Windows.GridLength]::Auto }
    if ($Spec -eq '*') { return New-Object Windows.GridLength 1, ([Windows.GridUnitType]::Star) }
    New-Object Windows.GridLength ([double]$Spec)
}

function New-EuGrid {
    param([string[]]$Columns = @(), [string[]]$Rows = @())
    $g = New-Object Windows.Controls.Grid
    foreach ($c in $Columns) {
        $d = New-Object Windows.Controls.ColumnDefinition
        $d.Width = New-EuGridLength $c
        [void]$g.ColumnDefinitions.Add($d)
    }
    foreach ($r in $Rows) {
        $d = New-Object Windows.Controls.RowDefinition
        $d.Height = New-EuGridLength $r
        [void]$g.RowDefinitions.Add($d)
    }
    $g
}

function Add-EuCell($Grid, $Element, [int]$Column = 0, [int]$Row = 0) {
    [Windows.Controls.Grid]::SetColumn($Element, $Column)
    [Windows.Controls.Grid]::SetRow($Element, $Row)
    [void]$Grid.Children.Add($Element)
}

# Equal columns with a gap, filled row by row.
function New-EuColumnGrid {
    param([object[]]$Items, [int]$Count, [double]$Gap = 0, [double]$RowGap = 0)
    $cols = @()
    for ($i = 0; $i -lt $Count; $i++) {
        if ($i) { $cols += [string]$Gap }
        $cols += '*'
    }
    $rows = @()
    $n = [int][Math]::Ceiling(@($Items).Count / $Count)
    for ($i = 0; $i -lt $n; $i++) { $rows += 'Auto' }
    $g = New-EuGrid -Columns $cols -Rows $rows
    for ($i = 0; $i -lt @($Items).Count; $i++) {
        $row = [int][Math]::Floor($i / $Count)
        if ($row -and $RowGap) { $m = $Items[$i].Margin; $m.Top = $RowGap; $Items[$i].Margin = $m }
        Add-EuCell $g $Items[$i] (2 * ($i % $Count)) $row
    }
    $g
}

function New-EuScroll($Content) {
    $s = New-Object Windows.Controls.ScrollViewer
    $s.VerticalScrollBarVisibility = 'Auto'
    $s.HorizontalScrollBarVisibility = 'Disabled'
    $s.Focusable = $false
    # A grid placed straight in the viewer drew its rows 1 px too tall.
    if ($Content -is [Windows.Controls.Grid]) { $Content = New-EuStack -Children @($Content) }
    $s.Content = $Content
    $s
}

function New-EuBorder {
    param($Child, [string]$Background = '', [string]$Brush = '', [string]$Thickness = '', [double]$Radius = 0, [string]$Padding = '', [string]$Margin = '')
    $b = New-Object Windows.Controls.Border
    if ($Background) { Set-EuColor $b ([Windows.Controls.Border]::BackgroundProperty) $Background }
    if ($Brush) { Set-EuColor $b ([Windows.Controls.Border]::BorderBrushProperty) $Brush }
    if ($Thickness) { $b.BorderThickness = $Thickness }
    if ($Radius) { $b.CornerRadius = New-Object Windows.CornerRadius $Radius }
    if ($Padding) { $b.Padding = $Padding }
    if ($Margin) { $b.Margin = $Margin }
    $b.Child = $Child
    $b
}

# A line icon drawn on a square canvas and scaled to the size asked for.
function New-EuIcon {
    param([string]$Data, [double]$Size, [string]$Color, [double]$Thickness = 2, [double]$Box = 24)
    $p = New-Object Windows.Shapes.Path
    $p.Data = [Windows.Media.Geometry]::Parse($Data)
    $p.StrokeThickness = $Thickness
    $p.StrokeStartLineCap = 'Round'
    $p.StrokeEndLineCap = 'Round'
    $p.StrokeLineJoin = 'Round'
    Set-EuColor $p ([Windows.Shapes.Shape]::StrokeProperty) $Color
    $c = New-Object Windows.Controls.Canvas
    $c.Width = $Box
    $c.Height = $Box
    [void]$c.Children.Add($p)
    $v = New-Object Windows.Controls.Viewbox
    $v.Width = $Size
    $v.Height = $Size
    $v.Child = $c
    $v
}

function Get-EuIconData([string]$Name) {
    switch ($Name) {
        'Start' { 'M3 17l2 2 4-4M3 7l2 2 4-4M13 6h8M13 12h8M13 18h8' }
        'Optimize' { 'M13 2L3 14h9l-1 8 10-12h-9l1-8z' }
        'Debloat' { 'M3 6h18M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2M10 11v6M14 11v6' }
        'Cleanup' { 'M14 3l-3 9M7 12h9l3 9H4l3-9zM9 21l1-4M14 21v-4' }
        'Fix-it' { 'M14.7 6.3a1 1 0 0 0 0 1.4l1.6 1.6a1 1 0 0 0 1.4 0l3.77-3.77a6 6 0 0 1-7.94 7.94l-6.91 6.91a2.12 2.12 0 0 1-3-3l6.91-6.91a6 6 0 0 1 7.94-7.94l-3.76 3.76z' }
        'Apps' { 'M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM17 14v6M14 17h6' }
        'Myths' { 'M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20zM9.1 9a3 3 0 0 1 5.8 1c0 2-2.9 3-2.9 3M12 17h.01' }
        'Guides' { 'M2 3h6a4 4 0 0 1 4 4v14a3 3 0 0 0-3-3H2zM22 3h-6a4 4 0 0 0-4 4v14a3 3 0 0 1 3-3h7z' }
        'Triangle' { 'M12 3.5L2.5 20h19L12 3.5zM12 10v4.5M12 17.5v0.01' }
        'Done' { 'M5 12.5l4.5 4.5L19 7' }
        'Skipped' { 'M6 12h12' }
    }
}

# Controls remember what to do in Tag; one function does it (Actions.ps1).
function Set-EuClick($Control, [string]$Do, $Arg = $null) {
    $Control.Tag = @{ Do = $Do; Arg = $Arg }
    $Control.Add_Click({ Invoke-EuAction $this })
}

# Id is how focus finds the same control again after a redraw.
function Register-EuControl($Control, [string]$Id) {
    $Control.Uid = $Id
    $global:EuUi.Ids[$Id] = $Control
}

function New-EuButton {
    param([string]$Text, [string]$Style, [string]$Do, $Arg = $null, [string]$Name = '', [double]$Height = 44, [string]$Padding = '')
    $b = New-Object Windows.Controls.Button
    $b.Content = $Text
    $b.Height = $Height
    if ($Padding) { $b.Padding = $Padding }
    Set-EuStyle $b $Style
    if (-not $Name) { $Name = $Text }
    Set-EuName $b $Name
    Set-EuClick $b $Do $Arg
    Register-EuControl $b ("$Do|$Name")
    $b
}

function New-EuRadio {
    param($Content, [string]$Style, [bool]$Checked, [string]$Do, $Arg, [string]$Name, [string]$Group)
    $r = New-Object Windows.Controls.RadioButton
    $r.Content = $Content
    $r.GroupName = $Group
    $r.IsChecked = $Checked
    Set-EuStyle $r $Style
    Set-EuName $r $Name
    Set-EuClick $r $Do $Arg
    Register-EuControl $r ("$Do|$Name")
    $r
}

function New-EuCheck {
    param($Content, [string]$Style, [bool]$Checked, [string]$Do, $Arg, [string]$Name)
    $c = New-Object Windows.Controls.CheckBox
    $c.Content = $Content
    $c.IsChecked = $Checked
    $c.HorizontalContentAlignment = 'Stretch'
    Set-EuStyle $c $Style
    Set-EuName $c $Name
    Set-EuClick $c $Do $Arg
    Register-EuControl $c ("$Do|$Name")
    $c
}

# Page title with the quiet line under it. A short window has no room for that line on the tabs.
function New-EuPageHeading([string]$Title, [string]$Text) {
    if ($global:EuUi.Short -and $global:EuUi.View -eq 'tab') { return New-EuHeading (ConvertTo-EuText $Title) -Size 24 -Line 30 -Tracking -0.01 }
    New-EuStack -Gap 4 -Children @(
        (New-EuHeading (ConvertTo-EuText $Title) -Size 30 -Line 36 -Tracking -0.01),
        (New-EuText (ConvertTo-EuText $Text) -Line 22 -Color sub -Margin '0,-2,0,2')
    )
}

# A page: rows stacked with a gap, the last one taking the rest of the height.
function New-EuPage {
    param([object[]]$Children, [double]$Gap, [string]$Margin = '28,24,28,0')
    $rows = @()
    for ($i = 0; $i -lt $Children.Count - 1; $i++) { $rows += 'Auto' }
    $rows += '*'
    $g = New-EuGrid -Columns '*' -Rows $rows
    if ($global:EuUi.Short) {
        $Margin = $Margin -replace ',24,', ',16,'
        $Gap = [Math]::Min($Gap, 12)
    }
    $g.Margin = $Margin
    for ($i = 0; $i -lt $Children.Count; $i++) {
        if ($i) { $m = $Children[$i].Margin; $m.Top = $m.Top + $Gap; $Children[$i].Margin = $m }
        Add-EuCell $g $Children[$i] 0 $i
    }
    $g
}
