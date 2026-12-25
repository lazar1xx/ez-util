# Starts jobs and follows them. The window only reads Eu.Job; the engine does the work.

function Start-EuRun {
    param($Plan, [string]$Kind, [int]$Settings = 0, [bool]$Undo = $false)
    $global:EuUi.Run = @{ Kind = $Kind; Settings = $Settings; Undo = $Undo; Shown = 0.0 }
    Start-EuJob -Plan $Plan
    Set-EuView -View work
}

function Start-EuApply {
    $picks = Get-EuReviewPicks
    $with = @{ Kind = 'apply'; Way = 'Apply' }
    if ($picks.Undo) { $with.Way = 'Default' }
    if ($picks.Tweaks.Count) { $with.Tweaks = @($picks.Tweaks | ForEach-Object { $_.id }) }
    if ($picks.Apps.Count) {
        $with.Apps = @($picks.Apps | ForEach-Object { $_.name })
        $with.Browser = $global:EuUi.Browser
    }
    Start-EuRun -Plan (New-EuPlan @with) -Kind apply -Settings $picks.Tweaks.Count -Undo $picks.Undo
}

function Start-EuClean {
    $ids = @(Get-EuCleanPicks | ForEach-Object { $_.id })
    Start-EuRun -Plan (New-EuPlan -Kind clean -Ids $ids) -Kind clean
}

function Start-EuInstall {
    $names = @(Get-EuAppPicks | ForEach-Object { $_.name })
    Start-EuRun -Plan (New-EuPlan -Kind install -Names $names) -Kind install
}

# Runs on every timer tick.
function Update-EuRun {
    $ui = $global:EuUi
    $job = $global:Eu.Job
    if (-not $ui.Run -or -not $job) { return }
    switch ($job.State) {
        'running' {
            if ($ui.View -eq 'norestore') { Set-EuView -View work }
            elseif ($ui.View -eq 'work') { Update-EuWork }
        }
        # An answer that was just given takes a moment to be picked up.
        'asking' { if (-not $job.Answer -and $ui.View -ne 'norestore') { Set-EuView -View norestore } }
        'finished' {
            Close-EuJob
            if ($ui.CloseAfter) { $ui.Run = $null; $ui.Window.Close(); return }
            if ($ui.View -eq 'work' -or $ui.View -eq 'norestore') { Set-EuView -View done }
        }
        'stopped' {
            Close-EuJob
            $ui.Run = $null
            if ($ui.CloseAfter) { $ui.Window.Close(); return }
            if ($ui.View -ne 'tab') { Set-EuView -View tab }
        }
    }
}

# Leaves the Finished screen.
function Complete-EuRun {
    $ui = $global:EuUi
    # Cleaned is cleaned. "Clean now" also stands where "Done" was, so a second click must find nothing to do.
    if ($ui.Run -and $ui.Run.Kind -eq 'clean') { foreach ($id in @($ui.Clean.Keys)) { $ui.Clean[$id] = $false } }
    $ui.Run = $null
    $ui.Custom = @{}
    $ui.Apps = @{}
    Set-EuView -View tab
}
