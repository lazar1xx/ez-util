# Finished: one line for each outcome. Nothing that failed or was skipped is hidden.

function New-EuOutcome([string]$Title, [string]$Text, [string]$Mark = 'Done') {
    @{ Title = (ConvertTo-EuText $Title); Text = (ConvertTo-EuText $Text); Mark = $Mark; Bad = $Mark -eq 'Triangle' }
}

function Get-EuOutcomes {
    $job = $global:Eu.Job
    $run = $global:EuUi.Run
    $results = @($job.Results)
    $done = @($results | Where-Object { $_.Status -eq 'done' })
    $rows = @()

    if (@($done | Where-Object { $_.Group -eq 'restore' }).Count) {
        $rows += New-EuOutcome 'Restore point made' 'Open it from Fix-it if you ever want to roll back.'
    }
    switch ($run.Kind) {
        'apply' {
            $settings = @($done | Where-Object { $_.Group -eq 'setting' }).Count
            if ($settings) {
                $what = ' changed'
                if ($run.Undo) { $what = ' back to normal' }
                $hint = 'To undo one, use {0}Windows default{1} in Custom.' -f [char]0x201C, [char]0x201D
                $rows += New-EuOutcome ((Get-EuCountText $settings 'setting') + $what) $hint
            }
            $apps = @($done | Where-Object { $_.Group -eq 'app' }).Count
            if ($apps) { $rows += New-EuOutcome ((Get-EuCountText $apps 'app') + ' cleared') "Any you didn't have were skipped." }
            elseif (@($results | Where-Object { $_.Group -eq 'app' -and $_.Status -eq 'skipped' }).Count) {
                $rows += New-EuOutcome 'No apps to remove' 'The ones you picked are not on this PC.' Skipped
            }
            # A change that worked but has something to tell, such as where the files are now.
            foreach ($r in @($done | Where-Object { $_.Detail -and @('setting', 'app') -contains $_.Group })) {
                $rows += New-EuOutcome $r.Name ([string]$r.Detail)
            }
            foreach ($r in @($results | Where-Object { $_.Status -eq 'skipped' -and $_.Detail -notmatch 'not on this PC\.$' })) {
                $rows += New-EuOutcome "$($r.Name) was skipped" ([string]$r.Detail) Skipped
            }
        }
        'clean' {
            $all = @($results | Where-Object { $_.Group -eq 'clean' })
            $ok = @($all | Where-Object { $_.Status -eq 'done' }).Count
            if ($ok) { $rows += New-EuOutcome 'Cleaned up' "$ok of $($all.Count) finished. Files in use were skipped." }
            foreach ($r in @($all | Where-Object { $_.Status -eq 'skipped' })) {
                $rows += New-EuOutcome "$($r.Name) was skipped" ([string]$r.Detail) Skipped
            }
        }
        'install' {
            $names = @($done | Where-Object { $_.Group -eq 'install' } | ForEach-Object { $_.Name })
            if ($names.Count) { $rows += New-EuOutcome ((Get-EuCountText $names.Count 'app') + ' installed') ($names -join ', ') }
            foreach ($r in @($done | Where-Object { $_.Group -eq 'install' -and $_.Detail })) {
                $rows += New-EuOutcome $r.Name ([string]$r.Detail)
            }
            foreach ($r in @($results | Where-Object { $_.Status -eq 'skipped' })) {
                $rows += New-EuOutcome "$($r.Name) was skipped" ([string]$r.Detail) Skipped
            }
        }
        default {
            foreach ($r in @($results | Where-Object { $_.Group -ne 'restore' -and $_.Status -ne 'failed' })) {
                $text = 'This finished without errors.'
                if ($r.Detail) { $text = [string]$r.Detail }
                $mark = 'Done'
                if ($r.Status -eq 'skipped') { $mark = 'Skipped' }
                $rows += New-EuOutcome $r.Name $text $mark
            }
        }
    }
    foreach ($r in @($results | Where-Object { $_.Status -eq 'failed' })) {
        $rows += New-EuOutcome $r.Name ([string]$r.Detail) Triangle
    }
    $rows
}

function New-EuDonePage {
    $job = $global:Eu.Job
    $rows = @(Get-EuOutcomes)
    $title = 'All done'
    if (@($rows | Where-Object { $_.Bad }).Count) { $title = 'Almost everything worked' }
    $restart = [bool]$job.Restart
    $sub = 'You can close the app or keep going.'
    if ($restart) { $sub = 'Restart your PC to finish.' }

    $head = New-EuStack -Gap 4 -Children @(
        (New-EuHeading $title -Size 36 -Line 42 -Tracking -0.015),
        (New-EuText $sub -Size 16 -Line 23 -Color sub)
    )
    $list = New-EuStack
    foreach ($r in $rows) {
        $color = @{ Done = 'ic'; Skipped = 'sub'; Triangle = 'warn' }[$r.Mark]
        $icon = New-EuIcon (Get-EuIconData $r.Mark) 22 $color -Thickness 2.2
        $icon.VerticalAlignment = 'Top'
        $words = New-EuStack -Gap 2 -Children @(
            (New-EuText $r.Title -Size 16 -Line 22 -Weight SemiBold),
            (New-EuText $r.Text -Size 14 -Line 20 -Color sub)
        )
        $g = New-EuGrid -Columns '22', '14', '*'
        Add-EuCell $g $icon 0
        Add-EuCell $g $words 2
        $line = New-EuBorder -Child $g -Brush line -Thickness '0,1,0,0' -Padding '0,12'
        $line.MinHeight = 58
        [void]$list.Children.Add($line)
    }

    if ($restart) {
        $buttons = @(
            (New-EuButton -Text 'Restart now' -Style EuMain -Do restart -Height 48 -Padding '28,0'),
            (New-EuButton -Text 'Later' -Style EuSecond -Do finish -Height 48 -Padding '22,0')
        )
    }
    else { $buttons = @(New-EuButton -Text 'Done' -Style EuMain -Do finish -Height 48 -Padding '28,0') }

    $all = New-EuStack -Gap 26 -Children @($head, $list, (New-EuStack -Across -Gap 10 -Children $buttons))
    $all.VerticalAlignment = 'Center'
    $all.Margin = '88,24'
    New-EuScroll $all
}
