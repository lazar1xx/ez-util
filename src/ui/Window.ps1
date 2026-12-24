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

    $global:EuUi = @{ Tab = 'Start'; View = 'tab'; Ids = @{}; Drawn = ''; ThemeDictionary = $null; CloseAfter = $false; Run = $null }
    $ui = $global:EuUi
    # Motion is off when Windows animations are off, and in pictures.
    $ui.Motion = [bool][Windows.SystemParameters]::ClientAreaAnimation -and -not $global:Eu.Preview

    $w = Import-EuXaml 'Window'
    $ui.Window = $w
    foreach ($n in 'Root', 'Main', 'Ask', 'AppName', 'Nav', 'Slide', 'Tabs', 'Page', 'Foot', 'FootHead', 'FootText', 'FootBack', 'FootGo', 'MinButton', 'MaxButton', 'CloseButton') {
        $ui[$n] = $w.FindName($n)
    }
    Set-EuTheme $Theme
    $ui.Root.Resources.MergedDictionaries.Add((Import-EuXaml 'Controls'))
    $w.Title = $global:Eu.Name
    $ui.AppName.Content = New-EuHeading $global:Eu.Name -Size 16 -Line 20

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

function Show-EuApp {
    $w = New-EuWindow
    $area = [Windows.SystemParameters]::WorkArea
    $w.MinWidth = [Math]::Min(940, $area.Width)
    $w.MinHeight = [Math]::Min(620, $area.Height)
    $w.Width = [Math]::Min(1040, $area.Width)
    $w.Height = [Math]::Min(700, $area.Height)

    Add-EuWindowEvents $w
    try { [void]$w.ShowDialog() }
    finally {
        Remove-Variable -Name EuUi -Scope Global -ErrorAction SilentlyContinue
    }
}
