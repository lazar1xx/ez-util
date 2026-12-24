# Review: warnings on top, then everything that will happen.

function Get-EuReviewPicks {
    $ui = $global:EuUi
    $fromDebloat = $ui.Tab -eq 'Debloat'
    $undo = (Test-EuUndo) -and -not $fromDebloat
    $tweaks = @()
    $withDebloat = $fromDebloat
    if (-not $fromDebloat) {
        $chosen = @(Get-EuChosenTweaks)
        $tweaks = @($chosen | Where-Object { $_.id -ne 'debloat' })
        $withDebloat = @($chosen | Where-Object { $_.id -eq 'debloat' }).Count -gt 0
    }
    $apps = @()
    if ($withDebloat) { $apps = @(Get-EuDebloatPicks) }
    $oneDrive = ''
    if (@($apps | Where-Object { $_.name -eq 'OneDrive' }).Count) {
        # Looked at once for each visit to this screen.
        if (-not $ui.OneDriveState) { $ui.OneDriveState = Get-EuOneDriveState }
        $oneDrive = $ui.OneDriveState
        if ($oneDrive -eq 'files' -and $ui.OneDrive -eq 'later') {
            $oneDrive = 'later'
            $apps = @($apps | Where-Object { $_.name -ne 'OneDrive' })
        }
    }
    @{ Tweaks = $tweaks; Apps = $apps; Undo = $undo; Total = $tweaks.Count + $apps.Count; OneDrive = $oneDrive }
}

# The OneDrive warning depends on what is in its folder. Nothing when OneDrive is not on this PC.
function Get-EuOneDriveWarning([string]$State) {
    $about = @((Get-EuData 'debloat').special | Where-Object { $_.name -eq 'OneDrive' })[0]
    $choice = @{ Do = 'onedrive'; Now = $global:EuUi.OneDrive; Options = @(@('move', 'Move them for me'), @('later', (ConvertTo-EuText "I'll do it first"))) }
    switch ($State) {
        'files' { @{ Name = 'OneDrive will be removed'; Text = $about.warningFiles; Choice = $choice } }
        'later' { @{ Name = 'OneDrive stays for now'; Text = $about.warningLater; Choice = $choice } }
        'empty' { @{ Name = 'OneDrive will be removed'; Text = $about.warningEmpty } }
    }
}

function Get-EuReviewWarnings($Picks) {
    $warnings = @()
    if (@($Picks.Apps | Where-Object { $_.name -eq 'Edge' }).Count) {
        $warnings += @{
            Name = 'Edge will be removed'
            Text = 'Import your bookmarks and passwords into Chrome or Brave first. If you have neither, we install the one you pick.'
            Choice = @{ Do = 'browser'; Now = $global:EuUi.Browser; Options = @(@('Chrome', 'Chrome'), @('Brave', 'Brave')) }
        }
    }
    $warnings += @(Get-EuOneDriveWarning $Picks.OneDrive)
    if (-not $Picks.Undo) {
        foreach ($t in $Picks.Tweaks) {
            if ($t.warning -and -not $t.unproven) { $warnings += @{ Name = (Get-EuTweakTitle $t); Text = $t.warning } }
        }
        if (@($Picks.Tweaks | Where-Object { $_.unproven }).Count) {
            $warnings += @{ Name = 'Unproven tweaks'; Text = 'We found no good test showing these help.' }
        }
        foreach ($t in $Picks.Tweaks) {
            if ($t.reviewNote) { $warnings += @{ Name = (Get-EuTweakTitle $t); Text = $t.reviewNote } }
        }
    }
    else {
        foreach ($t in $Picks.Tweaks) {
            if ($t.undoWarning) { $warnings += @{ Name = $t.name; Text = $t.undoWarning } }
        }
    }
    if (@($Picks.Apps | Where-Object { $_.packages }).Count) {
        $warnings += @{ Name = 'Apps go for everyone on this PC'; Text = 'What was saved inside an app goes too. Save your work somewhere else first.' }
    }
    # Said before it happens, so nobody is surprised by a Windows message halfway.
    if (-not $Picks.Undo -and ($Picks.Apps.Count -or @($Picks.Tweaks | Where-Object { $_.id -eq 'windows-update' }).Count)) {
        $warnings += @{ Name = 'Windows may block a step'; Text = 'Smart App Control or your antivirus can stop a program this app starts. That is expected, and we never turn them off. The last screen says which step was left out.' }
    }
    foreach ($a in $Picks.Apps) {
        if ($a.warning) { $warnings += @{ Name = "$($a.name) will be removed"; Text = $a.warning } }
    }
    $warnings
}

function New-EuWarningRow($Warning) {
    $icon = New-EuIcon (Get-EuIconData 'Triangle') 20 warn
    $icon.VerticalAlignment = 'Top'
    $words = New-EuStack -Children @(
        (New-EuText (ConvertTo-EuText $Warning.Name) -Line 20 -Weight SemiBold -Color warn),
        (New-EuText (ConvertTo-EuText $Warning.Text) -Size 14 -Line 20)
    )
    $g = New-EuGrid -Columns '20', '12', '*', 'Auto'
    Add-EuCell $g $icon 0
    Add-EuCell $g $words 2
    if ($Warning.Choice) {
        $choice = $Warning.Choice
        $sides = New-EuStack -Across
        foreach ($option in $choice.Options) {
            $b = New-EuRadio -Content $option[1] -Style EuSeg -Checked ($choice.Now -eq $option[0]) -Do $choice.Do -Arg $option[0] -Name $option[1] -Group "EuReview$($choice.Do)"
            $b.Height = 40
            [void]$sides.Children.Add($b)
        }
        $box = New-EuBorder -Child $sides -Background panel -Radius 12 -Padding '3' -Margin '12,0,0,0'
        $box.VerticalAlignment = 'Top'
        Add-EuCell $g $box 3
    }
    $g
}

function New-EuReviewList([string]$Title, [string]$Mark, [string[]]$Names) {
    $items = @()
    foreach ($n in $Names) {
        $icon = New-EuIcon $Mark 14 ic -Box 14
        $icon.VerticalAlignment = 'Center'
        $g = New-EuGrid -Columns '14', '10', '*'
        Add-EuCell $g $icon 0
        Add-EuCell $g (New-EuText $n -Line 20) 2
        $items += $g
    }
    New-EuStack -Gap 10 -Children @(
        (New-EuHeading $Title -Size 18 -Line 23),
        (New-EuColumnGrid -Items $items -Count 3 -Gap 20 -RowGap 9)
    )
}

function New-EuReviewPage {
    $picks = Get-EuReviewPicks
    $head = New-EuPageHeading 'Review your changes' 'Nothing has changed yet. This is everything that will happen.'
    $body = New-EuStack
    $body.Margin = '0,0,0,18'

    $warnings = @(Get-EuReviewWarnings $picks)
    if ($warnings.Count) {
        $rows = New-EuStack -Gap 12 -Children @(foreach ($w in $warnings) { New-EuWarningRow $w })
        $box = New-EuBorder -Child $rows -Background warnbg -Radius 12 -Padding '18,16'
        Set-EuName $box 'Read these first'
        Add-EuChild $body @($box) 20
    }
    if ($picks.Tweaks.Count) {
        $title = 'Settings to change'
        $names = @($picks.Tweaks | ForEach-Object { Get-EuTweakTitle $_ })
        if ($picks.Undo) {
            $title = 'Settings going back to normal'
            $names = @($picks.Tweaks | ForEach-Object { $_.name })
        }
        Add-EuChild $body @((New-EuReviewList $title 'M2.5 7.5l3 3 6-7' $names)) 20
    }
    if ($picks.Apps.Count) {
        $names = @($picks.Apps | ForEach-Object { $_.name })
        Add-EuChild $body @((New-EuReviewList 'Apps to remove' 'M3 7h8' $names)) 20
    }
    New-EuPage -Children @($head, (New-EuScroll $body)) -Gap 18
}
