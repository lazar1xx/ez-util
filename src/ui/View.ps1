# Draws the current screen: the tabs on top, the left panel and the page.

function Get-EuTabNames { 'Start', 'Optimize', 'Debloat', 'Cleanup', 'Fix-it', 'Apps', 'Myths', 'Guides' }

# Everything the user can pick, as it is when the app opens.
function Reset-EuPicks {
    $ui = $global:EuUi
    $ui.Mode = 'Gaming'
    $ui.Way = 'Apply'
    $ui.Group = 'Performance'
    $ui.Flipped = @{}
    $ui.Custom = @{}
    $ui.DebloatTab = 'commonJunk'
    $ui.FixTab = 'repairs'
    $ui.Browser = 'Chrome'
    $ui.OneDrive = 'move'
    $ui.OneDriveState = ''
    $ui.Pick = @{ Start = 0; Myths = 0; Guides = 0 }
    $ui.Apps = @{}
    $ui.Debloat = @{}
    $data = Get-EuData 'debloat'
    foreach ($a in @($data.special) + @($data.commonJunk)) { $ui.Debloat[$a.name] = $true }
    foreach ($a in @($data.usefulToSome)) { $ui.Debloat[$a.name] = $false }
    $ui.Clean = @{}
    $clean = (Get-EuData 'repairs').cleanup
    foreach ($c in @($clean.quick) + @($clean.deep)) { $ui.Clean[$c.id] = [bool]$c.ticked }
}

function Initialize-EuNav {
    $ui = $global:EuUi
    $ui.TabButtons = @{}
    foreach ($name in (Get-EuTabNames)) {
        $b = New-EuRadio -Content $name -Style EuTab -Checked $false -Do tab -Arg $name -Name $name -Group EuTabs
        # The tabs stand in the title bar, which otherwise moves the window.
        [Windows.Shell.WindowChrome]::SetIsHitTestVisibleInChrome($b, $true)
        [void]$ui.Tabs.Children.Add($b)
        $ui.TabButtons[$name] = @{ Button = $b }
    }
}

function Update-EuNav {
    $ui = $global:EuUi
    $gap = 20
    $ui.Tabs.Margin = '36,0,0,0'
    if ($ui.Narrow) { $gap = 13; $ui.Tabs.Margin = '24,0,0,0' }
    $busy = $ui.View -eq 'work'
    $ui.Tabs.IsEnabled = -not $busy
    $ui.Tabs.Opacity = 1
    if ($busy) { $ui.Tabs.Opacity = 0.45 }
    foreach ($name in (Get-EuTabNames)) {
        $b = $ui.TabButtons[$name].Button
        $b.Margin = "0,0,$gap,0"
        $b.IsChecked = $name -eq $ui.Tab
    }
}

function Set-EuView {
    param([ValidateSet('tab', 'review', 'work', 'done', 'norestore')][string]$View = 'tab', [string]$Tab = '')
    $ui = $global:EuUi
    if ($Tab) { $ui.Tab = $Tab }
    $ui.View = $View
    Update-EuView
}

function Update-EuView {
    $ui = $global:EuUi
    $focus = ''
    $focused = [Windows.Input.Keyboard]::FocusedElement
    if ($focused -is [Windows.UIElement]) { $focus = $focused.Uid }

    # The page and the left panel are made again on every draw. Tabs and the main button stay.
    $ids = @{}
    foreach ($name in (Get-EuTabNames)) { $ids["tab|$name"] = $ui.TabButtons[$name].Button }
    $ui.Ids = $ids
    $ui.Work = $null
    $ui.SideEnd.Content = $null

    $page = switch ($ui.View) {
        'review' { New-EuReviewPage }
        'work' { New-EuWorkPage }
        'done' { New-EuDonePage }
        'norestore' { New-EuNoRestorePage }
        default {
            switch ($ui.Tab) {
                'Optimize' { New-EuOptimizePage }
                'Debloat' { New-EuDebloatPage }
                'Cleanup' { New-EuCleanupPage }
                'Fix-it' { New-EuFixPage }
                'Apps' { New-EuAppsPage }
                default { New-EuReadingPage $ui.Tab }
            }
        }
    }
    $ui.Page.Content = $page
    Update-EuNav
    Update-EuFooter

    $key = "$($ui.View)|$($ui.Tab)"
    if ($ui.Motion -and $ui.Drawn -and $key -ne $ui.Drawn) { Start-EuFadeIn $ui.Page }
    $ui.Drawn = $key

    if ($focus -and $ui.Ids.ContainsKey($focus)) {
        $ui.Root.UpdateLayout()
        [void]$ui.Ids[$focus].Focus()
    }
}

function Start-EuFadeIn($Element) {
    $time = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds(200))
    $fade = New-Object Windows.Media.Animation.DoubleAnimation 0, 1, $time
    $rise = New-Object Windows.Media.Animation.DoubleAnimation 6, 0, $time
    $Element.BeginAnimation([Windows.UIElement]::OpacityProperty, $fade)
    $Element.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $rise)
}

function Set-EuFooter {
    param([string]$Head, [string]$Text, [string]$Label, [string]$Do, [bool]$Off = $false, [bool]$Back = $false)
    $ui = $global:EuUi
    $ui.Foot.Visibility = 'Visible'
    $ui.FootHead.Text = ConvertTo-EuText $Head
    $ui.FootText.Text = ConvertTo-EuText $Text
    $ui.FootGo.Content = $Label
    $ui.FootGo.IsEnabled = -not $Off
    $ui.FootGo.Tag = @{ Do = $Do; Arg = $null }
    Set-EuName $ui.FootGo $Label
    $ui.FootBack.Visibility = 'Collapsed'
    if ($Back) { $ui.FootBack.Visibility = 'Visible' }
}

function Get-EuCountText([int]$Count, [string]$Word) {
    if ($Count -eq 1) { return "$Count $Word" }
    "$Count $($Word)s"
}

function Update-EuFooter {
    $ui = $global:EuUi
    if ($ui.View -eq 'review') {
        $plan = Get-EuReviewPicks
        $label = 'Apply ' + (Get-EuCountText $plan.Total 'change')
        if ($plan.Undo) { $label = "Put back $($plan.Total)" }
        # The lists above can be longer than a small screen, so the footer always says what is in them.
        $what = @()
        if ($plan.Tweaks.Count) {
            $end = ' to change'
            if ($plan.Undo) { $end = ' going back to normal' }
            $what += (Get-EuCountText $plan.Tweaks.Count 'setting') + $end
        }
        if ($plan.Apps.Count) { $what += (Get-EuCountText $plan.Apps.Count 'app') + ' to remove' }
        Set-EuFooter ($what -join ', ') 'A restore point comes first. If that fails, we stop and ask.' $label apply ($plan.Total -eq 0) $true
        return
    }
    if ($ui.View -ne 'tab') { $ui.Foot.Visibility = 'Collapsed'; return }
    switch ($ui.Tab) {
        'Start' { Set-EuFooter 'Nothing here changes your PC' 'EZ Util never scans it either.' 'Next: Optimize' next }
        'Optimize' {
            $n = Get-EuOptimizeCount
            $word = 'tweak'
            if (Test-EuUndo) { $word = 'setting' }
            Set-EuFooter ((Get-EuCountText $n $word) + ' picked') 'Windows makes a restore point first.' 'Review changes' review ($n -eq 0)
        }
        'Debloat' {
            $n = @(Get-EuDebloatPicks).Count
            Set-EuFooter ((Get-EuCountText $n 'app') + ' picked') "Any you don't have are skipped." 'Review removals' review ($n -eq 0)
        }
        'Cleanup' {
            $n = @(Get-EuCleanPicks).Count
            Set-EuFooter "$n picked" 'Files in use are skipped.' 'Clean now' cleannow ($n -eq 0)
        }
        'Apps' {
            $n = @(Get-EuAppPicks).Count
            Set-EuFooter ((Get-EuCountText $n 'app') + ' picked') "Downloaded with Windows' own app installer." 'Install selected' install ($n -eq 0)
        }
        default { $ui.Foot.Visibility = 'Collapsed' }
    }
}
