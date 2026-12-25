# Pictures every screen at 1040 x 700, without showing the window or changing the machine.
#   .\tests\screens.ps1 -Out C:\out    -> C:\out\screens\dark-Start.png ...
param([Parameter(Mandatory = $true)][string]$Out)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$lib = Join-Path $root 'dist/ez-util.lib.ps1'
$failed = 0
$count = 0

function Get-ErrorText($Record) {
    $lines = @("$($Record.Exception.GetType().FullName): $($Record.Exception.Message)", $Record.InvocationInfo.PositionMessage, $Record.ScriptStackTrace)
    $inner = $Record.Exception.InnerException
    while ($inner) {
        $at = ''
        if ($inner.PSObject.Properties['LineNumber']) { $at = " (XAML line $($inner.LineNumber), position $($inner.LinePosition))" }
        $lines += "Inner: $($inner.GetType().FullName): $($inner.Message)$at"
        $inner = $inner.InnerException
    }
    $lines -join "`n"
}

try {
    & (Join-Path $root 'build.ps1')
    . $lib
    Initialize-Eu
    $global:Eu.Preview = $true
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    if (-not (Test-Path -LiteralPath $Out)) { New-Item -ItemType Directory -Path $Out | Out-Null }
    $dir = Join-Path (Resolve-Path -LiteralPath $Out).Path 'screens'
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
}
catch {
    Write-Host "FAIL  setup`n$(Get-ErrorText $_)"
    exit 1
}

# A made-up job, so Working and Finished can be drawn without running anything.
function New-FakeJob([string]$State, [bool]$Issue) {
    $steps = @(
        @{ Name = 'Making a restore point'; State = 'done' },
        @{ Name = 'Changing settings'; State = 'done' },
        @{ Name = 'Removing apps'; State = 'now' },
        @{ Name = 'Checking everything worked'; State = 'waiting' }
    )
    $results = @([pscustomobject]@{ Name = 'Restore point'; Status = 'done'; Detail = ''; Group = 'restore' })
    foreach ($i in 1..9) { $results += [pscustomobject]@{ Name = "Setting $i"; Status = 'done'; Detail = ''; Group = 'setting' } }
    $apps = 18
    if ($Issue) { $apps = 17 }
    foreach ($i in 1..$apps) { $results += [pscustomobject]@{ Name = "App $i"; Status = 'done'; Detail = ''; Group = 'app' } }
    if ($Issue) {
        $results += [pscustomobject]@{ Name = 'OneDrive was left alone'; Status = 'failed'; Detail = 'Some files are only online. Download them, then try again. Nothing was lost.'; Group = 'app' }
    }
    [hashtable]::Synchronized(@{ State = $State; Steps = $steps; Now = 'Removing apps'; Detail = ''; Percent = 62; Results = $results; Restart = $true })
}

function Save-Picture($Element, [string]$Path, [int]$Width = 1040, [int]$Height = 700, [int]$Dpi = 96) {
    $size = New-Object Windows.Size $Width, $Height
    foreach ($pass in 1, 2) {
        $Element.Measure($size)
        $Element.Arrange((New-Object Windows.Rect $size))
        $Element.UpdateLayout()
        [Windows.Threading.Dispatcher]::CurrentDispatcher.Invoke([Action] {}, [Windows.Threading.DispatcherPriority]::Background)
    }
    $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]($Width * $Dpi / 96)), ([int]($Height * $Dpi / 96)), $Dpi, $Dpi, ([Windows.Media.PixelFormats]::Pbgra32)
    $bmp.Render($Element)
    $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
    $fs = [IO.File]::Create($Path)
    try { $enc.Save($fs) } finally { $fs.Close() }
}

$screens = @(
    @{ File = 'Start'; Tab = 'Start' }
    @{ File = 'Optimize'; Tab = 'Optimize' }
    @{ File = 'Safe'; Tab = 'Optimize'; Mode = 'Safe' }
    @{ File = 'Custom-Performance'; Tab = 'Optimize'; Mode = 'Custom'; Group = 'Performance' }
    @{ File = 'Custom-Privacy'; Tab = 'Optimize'; Mode = 'Custom'; Group = 'Privacy' }
    @{ File = 'Custom-Updates'; Tab = 'Optimize'; Mode = 'Custom'; Group = 'Updates' }
    @{ File = 'Custom-SlowPCs'; Tab = 'Optimize'; Mode = 'Custom'; Group = 'Slow PCs' }
    @{ File = 'Custom-Unproven'; Tab = 'Optimize'; Mode = 'Custom'; Group = 'Unproven' }
    @{ File = 'CustomDefault'; Tab = 'Optimize'; Mode = 'Custom'; Way = 'Windows default' }
    @{ File = 'Debloat'; Tab = 'Debloat' }
    @{ File = 'Debloat-Useful'; Tab = 'Debloat'; List = 'usefulToSome' }
    @{ File = 'Cleanup'; Tab = 'Cleanup' }
    @{ File = 'Fix-it'; Tab = 'Fix-it' }
    @{ File = 'Fix-it-Back'; Tab = 'Fix-it'; List = 'putBack' }
    @{ File = 'Apps'; Tab = 'Apps' }
    @{ File = 'Myths'; Tab = 'Myths' }
    @{ File = 'Guides'; Tab = 'Guides' }
    @{ File = 'Review'; Tab = 'Optimize'; View = 'review' }
    @{ File = 'Working'; Tab = 'Optimize'; View = 'work'; Job = 'running' }
    @{ File = 'Finished'; Tab = 'Optimize'; View = 'done'; Job = 'finished' }
    @{ File = 'FinishedProblem'; Tab = 'Optimize'; View = 'done'; Job = 'finished'; Issue = $true }
    @{ File = 'NoRestorePoint'; Tab = 'Optimize'; View = 'norestore'; Job = 'asking' }
)

foreach ($theme in 'Dark', 'Light') {
    try {
        $window = New-EuWindow -Theme $theme
        $element = $global:EuUi.Root
        $window.Content = $null
    }
    catch {
        $failed++
        Write-Host "FAIL  $theme window`n$(Get-ErrorText $_)"
        continue
    }
    foreach ($s in $screens) {
        $file = '{0}-{1}.png' -f $theme.ToLower(), $s.File
        try {
            Reset-EuPicks
            $ui = $global:EuUi
            if ($s.Mode) { $ui.Mode = $s.Mode }
            if ($s.Group) { $ui.Group = $s.Group }
            if ($s.Way) { $ui.Way = $s.Way }
            if ($s.List) { $ui.DebloatTab = $s.List; $ui.FixTab = $s.List }
            $global:Eu.Job = $null
            $ui.Run = $null
            if ($s.Job) {
                $global:Eu.Job = New-FakeJob $s.Job ([bool]$s.Issue)
                $ui.Run = @{ Kind = 'apply'; Settings = 9; Undo = $false; Shown = 62.0 }
            }
            $view = 'tab'
            if ($s.View) { $view = $s.View }
            Set-EuView -View $view -Tab $s.Tab
            Save-Picture $element (Join-Path $dir $file)
            $count++
            Write-Host "PASS  $file"
            # Row heights, to compare with the design: Optimize 56, Debloat 42, Apps 56.
            if ($theme -eq 'Dark' -and @('Optimize', 'Debloat', 'Apps') -contains $s.File) {
                $first = $global:EuUi.Ids.Values | Where-Object { $_ -is [Windows.Controls.CheckBox] -and $_.Uid -notlike 'debloat|Edge' -and $_.Uid -notlike 'debloat|OneDrive' -and $_.Uid -notlike 'debloat|Copilot' } | Select-Object -First 1
                Write-Host "INFO  $($s.File) row height $($first.ActualHeight)"
            }
        }
        catch {
            $failed++
            Write-Host "FAIL  $file`n$(Get-ErrorText $_)"
        }
    }
}

# Extra pictures: small window, larger text, and states the design does not show.
function New-ResultJob($Results, [bool]$Restart) {
    [hashtable]::Synchronized(@{ State = 'finished'; Steps = @(); Now = ''; Detail = ''; Percent = 100; Results = $Results; Restart = $Restart })
}
function New-Row([string]$Name, [string]$Status, [string]$Group, [string]$Detail = '') {
    [pscustomobject]@{ Name = $Name; Status = $Status; Detail = $Detail; Group = $Group }
}

# Puts one extra state on screen, saves it, and reports like the others.
function Save-Extra([string]$File, [scriptblock]$Set, [int]$Width = 1040, [int]$Height = 700, [int]$Dpi = 96) {
    try {
        Hide-EuCloseAsk
        Reset-EuPicks
        Set-EuFit $Width $Height
        $global:Eu.Job = $null
        $global:EuUi.Run = $null
        $after = @(& $Set) | Where-Object { $_ -is [scriptblock] } | Select-Object -Last 1
        Save-Picture $element (Join-Path $dir "$File.png") $Width $Height $Dpi
        if ($after) { & $after }
        $script:count++
        Write-Host "PASS  $File.png"
    }
    catch {
        $script:failed++
        Write-Host "FAIL  $File.png`n$(Get-ErrorText $_)"
    }
}

try {
    $window = New-EuWindow -Theme Dark
    $element = $global:EuUi.Root
    $window.Content = $null

    $optimize = { Set-EuView -View tab -Tab Optimize }
    $review = { Set-EuView -View review -Tab Optimize }
    $unproven = {
        $global:EuUi.Mode = 'Custom'
        $global:EuUi.Group = 'Unproven'
        Set-EuView -View tab -Tab Optimize
    }
    foreach ($v in @(@('940', 96), @('125', 120), @('150', 144))) {
        Save-Extra "x-$($v[0])-Optimize" $optimize 940 620 $v[1]
        Save-Extra "x-$($v[0])-Review" $review 940 620 $v[1]
        Save-Extra "x-$($v[0])-Custom-Unproven" $unproven 940 620 $v[1]
    }
    # The longest warning in place of a note, and Review when settings go back.
    Save-Extra 'x-940-Custom-Warning' {
        $global:EuUi.Mode = 'Custom'
        $global:EuUi.Group = 'Updates'
        $global:EuUi.Custom['windows-update'] = $true
        Set-EuView -View tab -Tab Optimize
    } 940 620
    Save-Extra 'x-Review-Undo' {
        $global:EuUi.Mode = 'Custom'
        $global:EuUi.Way = 'Windows default'
        foreach ($id in 'windows-update', 'usage-data', 'game-mode') { $global:EuUi.Custom[$id] = $true }
        Set-EuView -View review -Tab Optimize
    }
    # The room above the taskbar on real screens, in Windows' own units: a 1366 x 768 laptop at 125% and
    # 150%, a full HD laptop at 150%, and maximized on full HD, 1440p, ultrawide and 4K at 100%.
    $debloat = { Set-EuView -View tab -Tab Debloat }
    $start = { Set-EuView -View tab -Tab Start }
    foreach ($v in @(@('laptop', 1092, 566, 120), @('laptop150', 910, 464, 144), @('hdlaptop', 1280, 672, 144), @('fullhd', 1920, 1032, 96), @('1440p', 2560, 1392, 96), @('ultrawide', 3440, 1392, 96), @('4k', 3840, 2112, 96))) {
        Save-Extra "x-$($v[0])-Optimize" $optimize $v[1] $v[2] $v[3]
        Save-Extra "x-$($v[0])-Debloat" $debloat $v[1] $v[2] $v[3]
        Save-Extra "x-$($v[0])-Review" $review $v[1] $v[2] $v[3]
        Save-Extra "x-$($v[0])-Start" $start $v[1] $v[2] $v[3]
    }

    # The icon Windows gets for the taskbar.
    try {
        $icon = New-Object Windows.Controls.Image
        $icon.Source = $window.Icon
        Save-Picture $icon (Join-Path $dir 'x-icon.png') 256 256
        $count++
        Write-Host 'PASS  x-icon.png'
    }
    catch {
        $failed++
        Write-Host "FAIL  x-icon.png`n$(Get-ErrorText $_)"
    }

    # A real focus ring needs a window on screen, so the ring style is laid over one row.
    Save-Extra 'x-focus' {
        Set-EuView -View tab -Tab Optimize
        Save-Picture $element (Join-Path $dir 'x-focus.png')
        $target = $global:EuUi.Ids['mode|Safe']
        $at = $target.TransformToAncestor($element).Transform((New-Object Windows.Point 0, 0))
        $ring = New-Object Windows.Controls.Control
        $ring.SetResourceReference([Windows.FrameworkElement]::StyleProperty, 'EuFocusSide')
        $ring.Width = $target.ActualWidth
        $ring.Height = $target.ActualHeight
        [Windows.Controls.Canvas]::SetLeft($ring, $at.X)
        [Windows.Controls.Canvas]::SetTop($ring, $at.Y)
        $layer = New-Object Windows.Controls.Canvas
        [void]$layer.Children.Add($ring)
        [void]$element.Children.Add($layer)
        { $element.Children.RemoveAt($element.Children.Count - 1) }
    }

    Save-Extra 'x-CloseQuestion' {
        $global:Eu.Job = New-FakeJob 'running' $false
        $global:EuUi.Run = @{ Kind = 'apply'; Settings = 9; Undo = $false; Shown = 62.0 }
        Set-EuView -View work -Tab Optimize
        Show-EuCloseAsk
        { Hide-EuCloseAsk }
    }

    Save-Extra 'x-Finished-skipped' {
        $global:Eu.Job = New-ResultJob @(
            (New-Row 'Restore point' done restore),
            (New-Row 'Game Mode' done setting),
            (New-Row 'Delay big updates' skipped setting 'This needs Windows Pro.'),
            (New-Row 'Clipchamp' done app),
            (New-Row 'Edge was left alone' failed app 'Chrome could not be installed, so Edge stays. Nothing was removed.')
        ) $true
        $global:EuUi.Run = @{ Kind = 'apply'; Settings = 2; Undo = $false; Shown = 100.0 }
        Set-EuView -View done -Tab Optimize
    }

    Save-Extra 'x-Finished-Fix-it' {
        $global:Eu.Job = New-ResultJob @((New-Row 'Reset the network' done fix)) $true
        $global:EuUi.Run = @{ Kind = 'fix'; Settings = 0; Undo = $false; Shown = 100.0 }
        Set-EuView -View done -Tab 'Fix-it'
    }

    # The screens that are different on Windows 10.
    $real = $global:Eu.Windows
    $global:Eu.Windows = 10
    Save-Extra 'x-10-Start' $start
    Save-Extra 'x-10-Start-small' $start 910 464
    Save-Extra 'x-10-Optimize' $optimize
    Save-Extra 'x-10-Optimize-small' $optimize 910 464
    Save-Extra 'x-10-Custom-Privacy' {
        $global:EuUi.Mode = 'Custom'
        $global:EuUi.Group = 'Privacy'
        Set-EuView -View tab -Tab Optimize
    }
    Save-Extra 'x-10-Debloat' $debloat
    Save-Extra 'x-10-Debloat-Useful' {
        $global:EuUi.DebloatTab = 'usefulToSome'
        Set-EuView -View tab -Tab Debloat
    }
    Save-Extra 'x-10-Review' {
        foreach ($name in 'Movies & TV', 'Mixed Reality Portal', 'Paint 3D', 'Mail, Calendar, People', 'OneNote for Windows 10') { $global:EuUi.Debloat[$name] = $true }
        Set-EuView -View review -Tab Optimize
    }
    Save-Extra 'x-10-Fix-it' { Set-EuView -View tab -Tab 'Fix-it' }
    Save-Extra 'x-10-Guides' { Set-EuView -View tab -Tab Guides }
    $global:Eu.Windows = $real
}
catch {
    $failed++
    Write-Host "FAIL  extra pictures`n$(Get-ErrorText $_)"
}

Write-Host "RESULT  $count pictures, $failed failed"
if ($failed) { exit 1 }
exit 0
