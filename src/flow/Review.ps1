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
    foreach ($a in $Picks.Apps) {
        if ($a.warning) { $warnings += @{ Name = "$($a.name) will be removed"; Text = $a.warning } }
    }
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
        $warnings += @{ Name = 'Apps go for everyone'; Text = 'Other people on this PC lose them too. What was saved inside an app goes as well, so save your work somewhere else first.' }
    }
    # Said before it happens, so nobody is surprised by a Windows message halfway.
    if (-not $Picks.Undo -and ($Picks.Apps.Count -or @($Picks.Tweaks | Where-Object { $_.id -eq 'windows-update' }).Count)) {
        $warnings += @{ Name = 'Windows may block a step'; Text = 'Smart App Control or your antivirus may block a step. That is normal, and we never turn them off. The last screen shows what was left out.' }
    }
    $warnings
}

function New-EuWarningRow($Warning) {
    $icon = New-EuIcon (Get-EuIconData 'Triangle') 20 warn
    $words = New-EuStack -Gap 10 -Children @(New-EuText (ConvertTo-EuText $Warning.Text) -Size 14 -Line 20)
    if ($Warning.Choice) {
        $choice = $Warning.Choice
        $switch = New-EuSwitch -Options $choice.Options -Now $choice.Now -Do $choice.Do
        $switch.HorizontalAlignment = 'Left'
        Add-EuChild $words @($switch) 10
    }
    $line = New-EuRowWords (ConvertTo-EuText $Warning.Name) $words -NameColor warn
    foreach ($part in @($icon) + @($line.Children)) { $part.VerticalAlignment = 'Top' }
    New-EuPlainRow -Lead $icon -Content $line -MinHeight 0 -Padding '0,12'
}

function New-EuReviewList([string]$Title, [string]$Mark, [string[]]$Names) {
    $items = @(foreach ($n in $Names) {
            $icon = New-EuIcon $Mark 16 acc -Thickness 2.4
            $icon.VerticalAlignment = 'Center'
            $g = New-EuGrid -Columns '16', '10', '*'
            Add-EuCell $g $icon 0
            Add-EuCell $g (New-EuText $n -Line 20) 2
            $g
        })
    $columns = 3
    if ($global:EuUi.Narrow) { $columns = 2 }
    New-EuSection $Title '' (New-EuColumnGrid -Items $items -Count $columns -Gap 12 -RowGap 10)
}

function New-EuReviewPage {
    $picks = Get-EuReviewPicks
    Set-EuSide -Title 'Review' -Text 'Nothing has changed yet. This is everything that will happen.'
    $parts = @()
    $warnings = @(Get-EuReviewWarnings $picks)
    if ($warnings.Count) {
        $parts += New-EuSection 'Read these first' '' (New-EuList @(foreach ($w in $warnings) { New-EuWarningRow $w }))
    }
    if ($picks.Tweaks.Count) {
        $title = 'Settings to change'
        $names = @($picks.Tweaks | ForEach-Object { Get-EuTweakTitle $_ })
        if ($picks.Undo) {
            $title = 'Settings going back to normal'
            $names = @($picks.Tweaks | ForEach-Object { $_.name })
        }
        $parts += New-EuReviewList $title (Get-EuIconData 'Done') $names
    }
    if ($picks.Apps.Count) {
        $parts += New-EuReviewList 'Apps to remove' (Get-EuIconData 'Skipped') @($picks.Apps | ForEach-Object { $_.name })
    }
    New-EuPage -Children $parts
}
