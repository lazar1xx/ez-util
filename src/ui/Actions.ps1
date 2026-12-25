# What clicks do. Every control sends itself here; its Tag says what to do.

function Invoke-EuAction($Control) {
    try {
        $do = $Control.Tag.Do
        $arg = $Control.Tag.Arg
        $ui = $global:EuUi
        switch ($do) {
            'tab' { Set-EuView -View tab -Tab $arg }
            'mode' { $ui.Mode = $arg; Update-EuView }
            'group' { $ui.Group = $arg; Update-EuView }
            'way' { $ui.Way = $arg; $ui.Custom = @{}; Update-EuView }
            'pick' { $ui.Pick[$ui.Tab] = $arg; Update-EuView }
            'tweak' { Set-EuTweakPick $Control $arg }
            'debtab' { $ui.DebloatTab = $arg; Update-EuView }
            'fixtab' { $ui.FixTab = $arg; Update-EuView }
            'debloat' { $ui.Debloat[$arg] = [bool]$Control.IsChecked; Update-EuFooter }
            'clean' { $ui.Clean[$arg] = [bool]$Control.IsChecked; Update-EuFooter }
            'app' { $ui.Apps[$arg] = [bool]$Control.IsChecked; Update-EuFooter }
            'browser' { $ui.Browser = $arg }
            'onedrive' { $ui.OneDrive = $arg; Update-EuView }
            'open' { Open-EuLink $arg }
            'fix' { Start-EuFix $arg }
            'next' { Set-EuView -View tab -Tab Optimize }
            'review' { $ui.OneDriveState = ''; Set-EuView -View review }
            'back' { Set-EuView -View tab }
            'apply' { Start-EuApply }
            'cleannow' { Start-EuClean }
            'install' { Start-EuInstall }
            'retry' { Send-EuAnswer retry; Set-EuView -View work }
            'stop' { Send-EuAnswer stop; Set-EuView -View tab }
            'continue' { Send-EuAnswer continue; Set-EuView -View work }
            'finish' { Complete-EuRun }
            'restart' { Restart-EuPc }
            'keepopen' { Hide-EuCloseAsk }
            'closeafter' { Close-EuAfterStep }
        }
        if ($ui.Motion -and $Control -is [Windows.Controls.Primitives.ToggleButton]) { Start-EuColorFade $Control }
    }
    catch {
        Show-EuError "Something went wrong.`n`n$($_.Exception.Message)"
    }
}

function Show-EuError([string]$Text) { [void][Windows.MessageBox]::Show($Text, $global:Eu.Name) }

# A box or choice that was just picked takes on its color in 160 ms.
function Start-EuColorFade($Control) {
    # Some clicks draw the page again; then the new control is the one to fade.
    $target = $global:EuUi.Ids[$Control.Uid]
    if (-not $target) { $target = $Control }
    [void]$target.ApplyTemplate()
    if (-not $target.Template) { return }
    $time = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds(160))
    $parts = 'back'
    if ($target -is [Windows.Controls.CheckBox]) { $parts = 'box', 'tick' }
    foreach ($name in $parts) {
        $part = $target.Template.FindName($name, $target)
        if ($part) { $part.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Object Windows.Media.Animation.DoubleAnimation 0.2, 1, $time)) }
    }
}

# The only way the window opens pages and Windows tools. The app runs as
# administrator, so pages go through Explorer and open as the normal user.
function Open-EuLink([string]$Address) {
    if ($global:Eu.Preview) { return }
    if ($Address -match '^(https://|ms-settings:)[^"\s]*$') {
        Start-Process -FilePath "$env:SystemRoot\explorer.exe" -ArgumentList ('"{0}"' -f $Address)
    }
    elseif (@('taskmgr', 'msinfo32', 'rstrui.exe') -contains $Address) {
        Start-Process -FilePath $Address
    }
}

# Where each button on the reading tabs leads.
function Get-EuButtonTarget([string]$Text) {
    switch ($Text) {
        'Open Task Manager' { 'taskmgr' }
        'Open display settings' { 'ms-settings:display' }
        'Open storage settings' { 'ms-settings:storagesense' }
        'Open System Information' { 'msinfo32' }
        'Open startup apps' { 'ms-settings:startupapps' }
        'Open Windows Update' { 'ms-settings:windowsupdate' }
        'Get PC Health Check' { 'https://aka.ms/GetPCHealthCheckApp' }
        'Nvidia' { 'https://www.nvidia.com/Download/index.aspx' }
        'AMD' { 'https://www.amd.com/en/support' }
        'Intel' { 'https://www.intel.com/content/www/us/en/download-center/home.html' }
    }
}

# Restarts only after a clear click on "Restart now".
function Restart-EuPc {
    [void](Invoke-EuNative -Kind restart -File "$env:SystemRoot\System32\shutdown.exe" -Arguments '/r', '/t', '0' -Target 'Restart the PC')
    $global:EuUi.Window.Close()
}
