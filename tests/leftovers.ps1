# Uses the real app once, the way a person would: opens it, picks one tweak, applies it, closes it.
# Leftovers.Tests.ps1 runs this in its own PowerShell and compares the machine before and after.
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true') { throw 'This changes Windows, so it only runs on the test machines.' }
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist/easy-util.lib.ps1')

$script:problem = 'The app closed too early.'
function Show-EuError([string]$Text) { $script:problem = $Text; $global:EuUi.Window.Close() }
function Invoke-Pick($Control) {
    if ($Control -is [Windows.Controls.RadioButton]) { $Control.IsChecked = $true }
    elseif ($Control -is [Windows.Controls.CheckBox]) { $Control.IsChecked = -not $Control.IsChecked }
    $Control.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$script:step = 0
$script:end = (Get-Date).AddSeconds(240)
$clicks = New-Object Windows.Threading.DispatcherTimer
$clicks.Interval = [TimeSpan]::FromMilliseconds(300)
$clicks.Add_Tick({
        $ui = $global:EuUi
        if (-not $ui -or -not $ui.Window.IsVisible) { return }
        if ((Get-Date) -gt $script:end) { $script:problem = "Too slow, at step $script:step, view $($ui.View)."; $global:Eu.Job.State = 'stopped'; $ui.Window.Close(); return }
        switch ($script:step) {
            0 { Invoke-Pick $ui.Ids['tab|Optimize'] }
            1 { Invoke-Pick $ui.Ids['mode|Custom'] }
            2 { Invoke-Pick $ui.Ids['tweak|Mouse acceleration off'] }
            3 { Invoke-Pick $ui.FootGo }
            4 { Invoke-Pick $ui.FootGo }
            5 {
                if ($ui.View -eq 'norestore') { Invoke-Pick $ui.Ids['continue|Continue anyway'] }
                if ($ui.View -ne 'done') { return }
            }
            6 {
                $script:problem = ''
                foreach ($r in @($global:Eu.Job.Results)) {
                    if ($r.Status -eq 'failed' -and $r.Group -ne 'restore') { $script:problem += "$($r.Name): $($r.Detail) " }
                }
                $ui.Window.Close()
            }
        }
        $script:step++
    })
$clicks.Start()
Start-EasyUtil
$clicks.Stop()
if ($script:problem) { Write-Host "PROBLEM $script:problem"; exit 1 }
foreach ($name in 'Eu', 'EuUi') {
    if (Get-Variable -Name $name -Scope Global -ErrorAction SilentlyContinue) { Write-Host "PROBLEM `$$name is still there."; exit 1 }
}
Write-Host 'The app was used once and closed.'
exit 0
