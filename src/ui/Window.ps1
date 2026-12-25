# Builds the window from the embedded XAML and shows it.

function Get-EuSystemTheme {
    try {
        $path = Resolve-EuPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
        $light = (Get-ItemProperty -LiteralPath $path -Name AppsUseLightTheme -ErrorAction Stop).AppsUseLightTheme
        if ($light -eq 0) { return 'Dark' }
        return 'Light'
    }
    catch { return 'Light' }
}

# Animation lengths are written as {{names}} in the XAML, so motion can be turned off.
function Import-EuXaml([string]$Name) {
    $text = Get-EuXaml $Name
    $fast = '0:0:0.16'
    $press = '0.985'
    if (-not $global:EuUi.Motion) { $fast = '0:0:0'; $press = '1' }
    $text = $text.Replace('{{fast}}', $fast).Replace('{{press}}', $press)
    try { [Windows.Markup.XamlReader]::Parse($text) }
    catch { throw (New-Object System.Exception ("XAML '$Name' did not load: $($_.Exception.Message)", $_.Exception)) }
}

function Set-EuTheme([ValidateSet('Dark', 'Light')][string]$Theme) {
    $ui = $global:EuUi
    $new = Import-EuXaml "Theme.$Theme"
    $merged = $ui.Root.Resources.MergedDictionaries
    if ($ui.ThemeDictionary) {
        $merged[$merged.IndexOf($ui.ThemeDictionary)] = $new
    }
    else { $merged.Add($new) }
    $ui.ThemeDictionary = $new
    $ui.Theme = $Theme
    # Shows around the content when the window is maximized.
    $ui.Window.Background = $new['bg']
}

function New-EuWindow {
    param([ValidateSet('Dark', 'Light')][string]$Theme)
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    if (-not $Theme) { $Theme = Get-EuSystemTheme }

    $global:EuUi = @{ Tab = 'Start'; View = 'tab'; Ids = @{}; Drawn = ''; ThemeDictionary = $null; CloseAfter = $false; Run = $null; Scale = 1.0; Short = $false; Narrow = $false }
    $ui = $global:EuUi
    # Motion is off when Windows animations are off, and in pictures.
    $ui.Motion = [bool][Windows.SystemParameters]::ClientAreaAnimation -and -not $global:Eu.Preview

    $w = Import-EuXaml 'Window'
    $ui.Window = $w
    foreach ($n in 'Root', 'Zoom', 'Main', 'Ask', 'AppName', 'Tabs', 'Side', 'SideEnd', 'Page', 'Foot', 'FootHead', 'FootText', 'FootBack', 'FootGo', 'MinButton', 'MaxButton', 'CloseButton') {
        $ui[$n] = $w.FindName($n)
    }
    Set-EuTheme $Theme
    $ui.Root.Resources.MergedDictionaries.Add((Import-EuXaml 'Controls'))
    $w.Title = $global:Eu.Name
    $ui.AppName.Content = New-EuHeading $global:Eu.Name -Size 16 -Line 20 -Color sidetx
    $w.Icon = New-EuAppIcon $ui.ThemeDictionary

    $ui.MinButton.Add_Click({ $global:EuUi.Window.WindowState = 'Minimized' })
    $ui.MaxButton.Add_Click({
            $win = $global:EuUi.Window
            if ($win.WindowState -eq 'Maximized') { $win.WindowState = 'Normal' } else { $win.WindowState = 'Maximized' }
        })
    $ui.CloseButton.Add_Click({ $global:EuUi.Window.Close() })
    $w.Add_StateChanged({
            # A maximized window reaches past the screen edges by the frame width.
            $m = 0
            if ($global:EuUi.Window.WindowState -eq 'Maximized') { $m = 7 }
            $global:EuUi.Root.Margin = "$m"
        })
    $ui.Root.Add_SizeChanged({ Set-EuFit $global:EuUi.Root.ActualWidth $global:EuUi.Root.ActualHeight })
    $ui.FootGo.Add_Click({ Invoke-EuAction $this })
    Set-EuClick $ui.FootBack 'back'

    # Space already works on boxes and tabs; this adds Enter.
    $w.Add_PreviewKeyDown({
            $k = $_
            $el = $k.OriginalSource
            if ($k.Key -eq 'Escape' -and $global:EuUi.Ask.Visibility -eq 'Visible') {
                Hide-EuCloseAsk
                $k.Handled = $true
            }
            if ($k.Key -eq 'Return' -and $el -is [Windows.Controls.Primitives.ToggleButton]) {
                if ($el -is [Windows.Controls.RadioButton]) { $el.IsChecked = $true }
                else { $el.IsChecked = -not $el.IsChecked }
                $el.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
                $k.Handled = $true
            }
        })

    Reset-EuPicks
    Initialize-EuNav
    Update-EuView
    $w
}

# The logo on a tile, for the taskbar.
function New-EuAppIcon($Colors) {
    $tile = New-Object Windows.Media.RectangleGeometry (New-Object Windows.Rect 0, 0, 32, 32), 7, 7
    $group = New-Object Windows.Media.DrawingGroup
    [void]$group.Children.Add((New-Object Windows.Media.GeometryDrawing $Colors['side'], $null, $tile))
    $mark = New-Object Windows.Media.DrawingGroup
    $mark.Transform = New-Object Windows.Media.TranslateTransform 4, 4
    $pen = New-Object Windows.Media.Pen $Colors['sidetx'], 1.8
    $pen.LineJoin = 'Round'
    foreach ($data in 'M12,2.5 L20.5,7.25 V16.75 L12,21.5 L3.5,16.75 V7.25 Z', 'M12,12 V2.5 M12,12 L20.5,16.75 M12,12 L3.5,16.75') {
        [void]$mark.Children.Add((New-Object Windows.Media.GeometryDrawing $null, $pen, ([Windows.Media.Geometry]::Parse($data))))
    }
    $dot = New-Object Windows.Media.EllipseGeometry (New-Object Windows.Point 12, 12), 2.4, 2.4
    [void]$mark.Children.Add((New-Object Windows.Media.GeometryDrawing $Colors['sidetx'], $null, $dot))
    [void]$group.Children.Add($mark)
    New-Object Windows.Media.DrawingImage $group
}

# Windows 11 rounds the corners when asked. Built without compiling, so no file is made.
function Set-EuRoundCorners($Window) {
    try {
        $asm = [AppDomain]::CurrentDomain.DefineDynamicAssembly((New-Object Reflection.AssemblyName 'EuNative'), [Reflection.Emit.AssemblyBuilderAccess]::Run)
        $type = $asm.DefineDynamicModule('EuNative').DefineType('EuDwm', 'Public, Class')
        $method = $type.DefinePInvokeMethod('DwmSetWindowAttribute', 'dwmapi.dll', 'Public, Static, PinvokeImpl', [Reflection.CallingConventions]::Standard,
            [int], [type[]]@([IntPtr], [int], [int].MakeByRefType(), [int]), [Runtime.InteropServices.CallingConvention]::Winapi, [Runtime.InteropServices.CharSet]::Auto)
        $method.SetImplementationFlags('PreserveSig')
        $dwm = $type.CreateType()
        $handle = (New-Object Windows.Interop.WindowInteropHelper $Window).Handle
        $round = 2
        [void]$dwm::DwmSetWindowAttribute($handle, 33, [ref]$round, 4)
    }
    catch { Write-Verbose "Corners stay square: $($_.Exception.Message)" }
}

# Everything that only matters once the window is on screen.
function Add-EuWindowEvents($w) {
    $w.Add_SourceInitialized({ Set-EuRoundCorners $global:EuUi.Window })

    # Reads the job's progress.
    $timer = New-Object Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(80)
    $timer.Add_Tick({ Update-EuRun })
    $global:EuUi.Timer = $timer
    $timer.Start()

    # Follows the Windows dark or light setting while open.
    $themeTimer = New-Object Windows.Threading.DispatcherTimer
    $themeTimer.Interval = [TimeSpan]::FromSeconds(2)
    $themeTimer.Add_Tick({
            $now = Get-EuSystemTheme
            if ($now -ne $global:EuUi.Theme) { Set-EuTheme $now }
        })
    $themeTimer.Start()

    $global:EuUi.ThemeTimer = $themeTimer

    # Closing during a job asks first, then stops after the current step.
    $w.Add_Closing({
            $e = $_
            $job = $global:Eu.Job
            if ($job -and ($job.State -eq 'running' -or $job.State -eq 'asking')) {
                $e.Cancel = $true
                if (-not $global:EuUi.CloseAfter) { Show-EuCloseAsk }
            }
        })
    $w.Add_Closed({
            $global:EuUi.Timer.Stop()
            $global:EuUi.ThemeTimer.Stop()
        })
}

# How large everything is drawn in a window of this size, and whether that window is short or narrow.
# The design is 1040 x 700. Below 940 x 620 things shrink a little. Above the design they grow, but
# more slowly than the window, so a big screen shows more and is still easy to read.
function Get-EuFit([double]$Width, [double]$Height) {
    $scale = 1.0
    $big = [Math]::Min($Width / 1040, $Height / 700)
    $small = [Math]::Min($Width / 940, $Height / 620)
    if ($big -gt 1) { $scale = [Math]::Min(1 + ($big - 1) * 0.6, 2.2) }
    elseif ($small -lt 1) { $scale = [Math]::Max($small, 0.85) }
    # Small steps, so the text does not flicker while someone drags the edge.
    $scale = [Math]::Floor($scale * 40 + 0.001) / 40
    @{ Scale = $scale; Short = ($Height / $scale) -lt 640; Narrow = ($Width / $scale) -lt 1030 }
}

function Set-EuFit([double]$Width, [double]$Height) {
    $ui = $global:EuUi
    if (-not $ui -or $Width -lt 1 -or $Height -lt 1) { return }
    $fit = Get-EuFit $Width $Height
    if ($fit.Scale -ne $ui.Scale) {
        $ui.Scale = $fit.Scale
        $ui.Zoom.LayoutTransform = New-Object Windows.Media.ScaleTransform $fit.Scale, $fit.Scale
        # The part of the title bar that moves the window grows with it.
        $chrome = [Windows.Shell.WindowChrome]::GetWindowChrome($ui.Window)
        if ($chrome -and -not $chrome.IsFrozen) { $chrome.CaptionHeight = 48 * $fit.Scale }
    }
    if ($fit.Short -ne $ui.Short -or $fit.Narrow -ne $ui.Narrow) {
        $ui.Short = $fit.Short
        $ui.Narrow = $fit.Narrow
        if ($ui.Drawn) { Update-EuView }
    }
}

# The window when the app opens, for the room the screen has: all of a small one, most of a big one.
function Get-EuStartSize([double]$Width, [double]$Height) {
    $grow = [Math]::Max(1.0, [Math]::Min($Width / 1040, $Height / 700) * 0.72)
    @{
        Width = [Math]::Min([Math]::Round(1040 * $grow), $Width); Height = [Math]::Min([Math]::Round(700 * $grow), $Height)
        MinWidth = [Math]::Min(800, $Width); MinHeight = [Math]::Min(530, $Height)
    }
}

function Show-EuApp {
    $w = New-EuWindow
    $area = [Windows.SystemParameters]::WorkArea
    $size = Get-EuStartSize $area.Width $area.Height
    $w.MinWidth = $size.MinWidth
    $w.MinHeight = $size.MinHeight
    $w.Width = $size.Width
    $w.Height = $size.Height

    Add-EuWindowEvents $w
    try { [void]$w.ShowDialog() }
    finally {
        Remove-Variable -Name EuUi -Scope Global -ErrorAction SilentlyContinue
    }
}
