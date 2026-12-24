# Headings are drawn from the letter shapes in config/heading-font.json, so no font
# file is needed. A see-through TextBlock keeps the words for screen readers.

function Get-EuHeadingFont {
    if ($global:EuUi.Font) { return $global:EuUi.Font }
    $data = Get-EuData 'heading-font'
    # These tables tell capital and small letters apart; @{} would not.
    $letters = New-Object System.Collections.Hashtable
    foreach ($l in $data.letters) { $letters[[string]$l.c] = @{ Width = [double]$l.w; Path = [string]$l.d; Shape = $null } }
    $pairs = New-Object System.Collections.Hashtable
    foreach ($p in $data.pairs) { $pairs[$p.Substring(0, 2)] = [double]::Parse($p.Substring(3), [Globalization.CultureInfo]::InvariantCulture) }
    $global:EuUi.Font = @{
        Letters = $letters; Pairs = $pairs
        Units = [double]$data.unitsPerEm; Ascent = [double]$data.ascent; Descent = [double]$data.descent
    }
    $global:EuUi.Font
}

# The shapes of one line of text, in font units. Nothing when a letter is missing.
function Get-EuHeadingShape([string]$Text, [double]$Tracking) {
    $font = Get-EuHeadingFont
    $group = New-Object Windows.Media.GeometryGroup
    $group.FillRule = 'Nonzero'
    $x = 0.0
    $last = ''
    foreach ($char in $Text.ToCharArray()) {
        $c = [string]$char
        if (-not $font.Letters.ContainsKey($c)) { return }
        if ($last -and $font.Pairs.ContainsKey($last + $c)) { $x += $font.Pairs[$last + $c] }
        $letter = $font.Letters[$c]
        if ($letter.Path) {
            if (-not $letter.Shape) { $letter.Shape = [Windows.Media.Geometry]::Parse('F1 ' + $letter.Path) }
            $copy = $letter.Shape.Clone()
            $copy.Transform = New-Object Windows.Media.TranslateTransform $x, 0
            [void]$group.Children.Add($copy)
        }
        $x += $letter.Width + $Tracking * $font.Units
        $last = $c
    }
    @{ Group = $group; Width = [Math]::Max(0.0, $x) }
}

# Changes the words of a heading. Cheap, because each letter is read only once.
function Set-EuHeadingText($Element, [string]$Text) {
    $h = $Element.Tag
    if ($h.Last -ceq $Text) { return }
    $h.Last = $Text
    $h.Label.Text = $Text
    $shape = Get-EuHeadingShape $Text $h.Tracking
    if ($shape) {
        $font = Get-EuHeadingFont
        $scale = $h.Size / $font.Units
        $baseline = ($h.Line - ($font.Ascent + $font.Descent) * $scale) / 2 + $font.Ascent * $scale
        $move = New-Object Windows.Media.TransformGroup
        [void]$move.Children.Add((New-Object Windows.Media.ScaleTransform $scale, $scale))
        [void]$move.Children.Add((New-Object Windows.Media.TranslateTransform 0, $baseline))
        $shape.Group.Transform = $move
        $h.Path.Data = $shape.Group
        $h.Label.Opacity = 0
        $h.Canvas.Width = $shape.Width * $scale
    }
    else {
        # A letter the data does not have: show ordinary text instead.
        $h.Path.Data = $null
        $h.Label.Opacity = 1
        $h.Label.Measure((New-Object Windows.Size ([double]::PositiveInfinity), ([double]::PositiveInfinity)))
        $h.Canvas.Width = $h.Label.DesiredSize.Width
    }
}

# Shrinks to fit when the space is narrower than the words.
function New-EuHeading {
    param([string]$Text, [double]$Size, [string]$Color = 'tx', [double]$Line = 0, [double]$Tracking = 0)
    if ($Line -le 0) { $Line = [Math]::Round($Size * 1.25) }

    $path = New-Object Windows.Shapes.Path
    $path.UseLayoutRounding = $false
    $path.SnapsToDevicePixels = $false
    Set-EuColor $path ([Windows.Shapes.Shape]::FillProperty) $Color

    $label = New-EuText '' -Size $Size -Line $Line -Color $Color -Head
    $label.TextWrapping = 'NoWrap'

    $canvas = New-Object Windows.Controls.Canvas
    $canvas.Height = $Line
    [void]$canvas.Children.Add($path)
    [void]$canvas.Children.Add($label)

    $view = New-Object Windows.Controls.Viewbox
    $view.StretchDirection = 'DownOnly'
    $view.HorizontalAlignment = 'Left'
    $view.Child = $canvas
    $view.Tag = @{ Path = $path; Label = $label; Canvas = $canvas; Size = $Size; Line = $Line; Tracking = $Tracking; Last = $null }
    Set-EuHeadingText $view $Text
    $view
}
