# Pictures every screen at 1040 x 700, without showing the window or changing the machine.
#   .\tests\screens.ps1 -Out C:\out    -> C:\out\screens\dark-Start.png ...
param([Parameter(Mandatory = $true)][string]$Out)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$lib = Join-Path $root 'dist/easy-util.lib.ps1'
$failed = 0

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

function Save-Picture($Element, [string]$Path) {
    $size = New-Object Windows.Size 1040, 700
    foreach ($pass in 1, 2) {
        $Element.Measure($size)
        $Element.Arrange((New-Object Windows.Rect $size))
        $Element.UpdateLayout()
        [Windows.Threading.Dispatcher]::CurrentDispatcher.Invoke([Action] {}, [Windows.Threading.DispatcherPriority]::Background)
    }
    $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap 1040, 700, 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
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
    @{ File = 'Cleanup'; Tab = 'Cleanup' }
    @{ File = 'Fix-it'; Tab = 'Fix-it' }
    @{ File = 'Apps'; Tab = 'Apps' }
    @{ File = 'Myths'; Tab = 'Myths' }
    @{ File = 'Guides'; Tab = 'Guides' }
    @{ File = 'Review'; Tab = 'Optimize'; View = 'review' }
    @{ File = 'Working'; Tab = 'Optimize'; View = 'work'; Job = 'running' }
    @{ File = 'Finished'; Tab = 'Optimize'; View = 'done'; Job = 'finished' }
    @{ File = 'FinishedProblem'; Tab = 'Optimize'; View = 'done'; Job = 'finished'; Issue = $true }
    @{ File = 'NoRestorePoint'; Tab = 'Optimize'; View = 'norestore'; Job = 'asking' }
)

$count = 0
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
        }
        catch {
            $failed++
            Write-Host "FAIL  $file`n$(Get-ErrorText $_)"
        }
    }
}

Write-Host "RESULT  $count pictures, $failed failed"
if ($failed) { exit 1 }
exit 0
