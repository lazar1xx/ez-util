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

# A title that goes on to the next line when the left panel is too narrow for it.
function New-EuSideTitle([string]$Text) {
    $units = (Get-EuHeadingFont).Units
    $lines = @()
    foreach ($word in $Text.Split(' ')) {
        $shape = $null
        if ($lines.Count) { $shape = Get-EuHeadingShape "$($lines[-1]) $word" -0.01 }
        if ($shape -and $shape.Width * 34 / $units -le 244) { $lines[-1] = "$($lines[-1]) $word" }
        else { $lines += $word }
    }
    New-EuStack -Children @(foreach ($l in $lines) { New-EuHeading $l -Size 34 -Line 40 -Tracking -0.01 -Color sidetx })
}

# Fills the left panel: a title, a quiet line, the choices, and at the bottom the buttons of a
# screen that has its own. The other screens use the main button (Set-EuFooter).
function Set-EuSide {
    param([string]$Title, [string]$Text = '', [object[]]$Items = @(), [object[]]$Buttons = @())
    $ui = $global:EuUi
    $short = $ui.Short
    $all = New-EuStack -Children @(New-EuSideTitle (ConvertTo-EuText $Title))
    # A short window has no room for the line above a long list. While working it always stays.
    if ($Text -and -not ($short -and $Items.Count -gt 6 -and $ui.View -eq 'tab')) {
        [void]$all.Children.Add((New-EuText (ConvertTo-EuText $Text) -Size 14 -Line 20 -Color sidesub -Margin '0,6,0,0'))
    }
    if ($Items.Count) {
        $list = New-EuStack -Gap 2 -Children $Items
        $list.Margin = '-12,20,-12,0'
        if ($short) { $list.Margin = '-12,12,-12,0' }
        [void]$all.Children.Add($list)
    }
    $all.Margin = '28,26,28,0'
    if ($short) { $all.Margin = '28,12,28,0' }
    $ui.Side.Content = New-EuScroll $all
    if ($Buttons.Count) { $ui.SideEnd.Content = New-EuStack -Gap 10 -Children $Buttons }
}

# A choice in the left panel, with a line that explains it.
function New-EuChoice([string]$Name, [string]$Note, [bool]$On, [string]$Do, $Arg, [string]$Group) {
    $words = New-EuStack -Children @((New-EuText $Name -Line 20 -Weight SemiBold), (New-EuText $Note -Size 13 -Line 18 -Color sidesub))
    $b = New-EuRadio -Content $words -Style EuMode -Checked $On -Do $Do -Arg $Arg -Name $Name -Group $Group
    $b.MinHeight = 58
    $b
}

# Two choices next to each other, one of them on.
function New-EuSwitch([object[]]$Options, [string]$Now, [string]$Do) {
    $sides = New-EuStack -Across
    foreach ($option in $Options) {
        $b = New-EuRadio -Content $option[1] -Style EuSeg -Checked ($Now -eq $option[0]) -Do $Do -Arg $option[0] -Name $option[1] -Group "EuSwitch$Do"
        $b.Height = 32
        [void]$sides.Children.Add($b)
    }
    New-EuBorder -Child $sides -Brush line2 -Thickness '1' -Radius 9 -Padding '3'
}

# The name of a row, its note on the same line, and something small at the end. In a row without a
# box the name is 36 wider, so all notes start at the same place.
function New-EuRowWords {
    param($Name, $Note, $Tail = $null, [string]$NameColor = '', [double]$NameWidth = 200)
    if ($Name -is [string]) { $Name = New-EuText $Name -Line 20 -Weight SemiBold -Color $NameColor }
    if ($Note -is [string]) { $Note = New-EuText $Note -Size 14 -Line 20 -Color sub }
    $g = New-EuGrid -Columns $NameWidth, '16', '*', 'Auto'
    Add-EuCell $g $Name 0
    Add-EuCell $g $Note 2
    if ($Tail) {
        $m = $Tail.Margin
        $m.Left = 16
        $Tail.Margin = $m
        Add-EuCell $g $Tail 3
    }
    foreach ($part in $g.Children) { $part.VerticalAlignment = 'Center' }
    $g
}

# A row with a box. The whole row can be clicked.
function New-EuCheckRow {
    param($Content, [bool]$Checked, [string]$Do, $Arg, [string]$Name)
    $c = New-EuCheck -Content $Content -Style EuCheck -Checked $Checked -Do $Do -Arg $Arg -Name $Name
    $c.MinHeight = 56
    $c.Padding = '0,9'
    if ($global:EuUi.Short) {
        $c.MinHeight = 46
        $c.Padding = '0,2'
    }
    $c
}

# A row without a box. Something can stand in front, such as a step's number.
function New-EuPlainRow {
    param($Content, $Lead = $null, [double]$MinHeight = 56, [string]$Padding = '0,9')
    if ($Lead) {
        $g = New-EuGrid -Columns '20', '16', '*'
        Add-EuCell $g $Lead 0
        Add-EuCell $g $Content 2
        $Content = $g
    }
    $b = New-EuBorder -Child $Content -Brush line -Thickness '0,1,0,0' -Padding $Padding
    $b.MinHeight = $MinHeight
    $b
}

# Rows under each other, with a line above each one and below the last.
function New-EuList([object[]]$Rows) {
    if ($Rows.Count) { $Rows[-1].BorderThickness = '0,1,0,1' }
    New-EuStack -Children $Rows
}

# A small title above a list, with an optional quiet note next to it.
function New-EuSection([string]$Title, [string]$Note, $Body) {
    $name = New-EuHeading $Title -Size 18 -Line 24
    $top = New-EuStack -Across -Children @($name)
    if ($Note) {
        $words = New-EuText $Note -Size 14 -Line 20 -Color sub -Margin '12,0,0,1'
        $words.VerticalAlignment = 'Bottom'
        [void]$top.Children.Add($words)
    }
    New-EuStack -Gap 10 -Children @($top, $Body)
}

# On a wide screen a page stops growing and stays at the left, near the choices.
function New-EuLimit($Content) {
    $g = New-EuGrid -Columns '*', '*'
    $g.ColumnDefinitions[0].Width = New-Object Windows.GridLength 10000, ([Windows.GridUnitType]::Star)
    $g.ColumnDefinitions[0].MaxWidth = 1000
    Add-EuCell $g $Content 0
    $g
}

# The right side of the window: parts under each other, scrolling when they do not fit.
function New-EuPage {
    param([object[]]$Children, [double]$Gap = 26)
    $ui = $global:EuUi
    if ($ui.Short) { $Gap = [Math]::Min($Gap, 18) }
    $all = New-EuStack -Gap $Gap -Children $Children
    $edge = 36
    if ($ui.Narrow) { $edge = 24 }
    $all.Margin = "$edge,26,$edge,16"
    if ($ui.Short) { $all.Margin = "$edge,10,$edge,10" }
    New-EuScroll (New-EuLimit $all)
}
