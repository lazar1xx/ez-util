# The plan, and the background job that carries it out while the window stays responsive.

function New-EuWork {
    param([string]$Name, [string]$Group, [string]$Call, [hashtable]$With = @{})
    @{ Name = $Name; Group = $Group; Call = $Call; With = $With }
}

function New-EuPlan {
    param(
        [Parameter(Mandatory = $true)][ValidateSet('apply', 'clean', 'install', 'fix')][string]$Kind,
        [string[]]$Tweaks = @(),
        [ValidateSet('Apply', 'Default')][string]$Way = 'Apply',
        [string[]]$Apps = @(),
        [string]$Browser = '',
        [string[]]$Ids = @(),
        [string[]]$Names = @()
    )
    $steps = @()
    $restart = $false
    $Tweaks = @($Tweaks | Where-Object { $_ })
    $Apps = @($Apps | Where-Object { $_ })
    $Ids = @($Ids | Where-Object { $_ })
    $Names = @($Names | Where-Object { $_ })

    if ($Kind -eq 'apply') {
        if ($Tweaks.Count) {
            $work = @(foreach ($id in $Tweaks) {
                    $tweak = Get-EuTweak -Id $id
                    if ($tweak.restart) { $restart = $true }
                    New-EuWork -Name $tweak.name -Group setting -Call 'Invoke-EuTweak' -With @{ Id = $id; Way = $Way }
                })
            $steps += @{ Name = 'Changing settings'; Work = $work }
        }
        if ($Apps.Count) {
            $restart = $true
            $work = @(foreach ($app in $Apps) {
                    if ($app -eq 'Edge') { New-EuWork -Name $app -Group app -Call 'Remove-EuEdge' -With @{ Browser = $Browser } }
                    elseif ($app -eq 'OneDrive') { New-EuWork -Name $app -Group app -Call 'Remove-EuOneDrive' }
                    else { New-EuWork -Name $app -Group app -Call 'Remove-EuApp' -With @{ Name = $app } }
                })
            $steps += @{ Name = 'Removing apps'; Work = $work }
        }
        if ($steps.Count) {
            $steps += @{ Name = 'Checking everything worked'; Work = @(New-EuWork -Name 'Checking' -Group setting -Call 'Confirm-EuChange' -With @{ Way = $Way }) }
        }
    }
    elseif ($Kind -eq 'clean') {
        $data = (Get-EuData 'repairs').cleanup
        $all = @($data.quick) + @($data.deep)
        foreach ($id in $Ids) {
            $item = @($all | Where-Object { $_.id -eq $id })
            if (-not $item.Count) { throw "There is no cleanup called $id." }
            $name = [string]$item[0].name
            $label = 'Clearing ' + $name.Substring(0, 1).ToLower() + $name.Substring(1)
            $steps += @{ Name = $label; Work = @(New-EuWork -Name $name -Group clean -Call 'Invoke-EuCleanup' -With @{ Id = $id }) }
        }
    }
    elseif ($Kind -eq 'install') {
        $known = @((Get-EuData 'apps').apps)
        foreach ($name in $Names) {
            $with = @{ Name = $name }
            $item = @($known | Where-Object { $_.name -eq $name })
            if ($item.Count) { $with.Id = $item[0].winget }
            $steps += @{ Name = "Installing $name"; Work = @(New-EuWork -Name $name -Group install -Call 'Install-EuApp' -With $with) }
        }
    }
    else {
        $data = Get-EuData 'repairs'
        $all = @($data.repairs) + @($data.putBack)
        foreach ($id in $Ids) {
            $item = @($all | Where-Object { $_.id -eq $id })
            if (-not $item.Count) { throw "There is no repair called $id." }
            if ($item[0].restart) { $restart = $true }
            $steps += @{ Name = $item[0].name; Work = @(New-EuWork -Name $item[0].name -Group fix -Call 'Invoke-EuRepair' -With @{ Id = $id }) }
        }
    }

    # A virus scan changes nothing, so it needs no restore point.
    $scanOnly = $Kind -eq 'fix' -and -not @($Ids | Where-Object { $_ -ne 'virus-scan' }).Count
    if ($steps.Count -and -not $scanOnly -and $global:Eu.Restore -ne 'made') {
        $first = @{ Name = 'Making a restore point'; Work = @(New-EuWork -Name 'Restore point' -Group restore -Call 'New-EuRestorePoint') }
        $steps = @($first) + $steps
    }
    @{ Kind = $Kind; Way = $Way; Restart = $restart; Steps = @($steps) }
}

function Update-EuPercent {
    $job = $global:Eu.Job
    if (-not $job -or -not $job.Total) { return }
    $percent = [int][math]::Floor(100 * ($job.Done + $job.Part) / $job.Total)
    # 100 is only for a finished job.
    if ($percent -gt 99) { $percent = 99 }
    if ($percent -gt $job.Percent) { $job.Percent = $percent }
}

function Set-EuProgress {
    param([double]$Part = -1, [string]$Detail)
    $job = $global:Eu.Job
    if (-not $job) { return }
    if ($PSBoundParameters.ContainsKey('Detail')) { $job.Detail = $Detail }
    if ($Part -ge 0) {
        $job.Part = [math]::Min($Part, 1)
        Update-EuPercent
    }
}

function Send-EuAnswer {
    param([Parameter(Mandatory = $true)][ValidateSet('retry', 'stop', 'continue')][string]$Answer)
    if ($global:Eu.Job) { $global:Eu.Job.Answer = $Answer }
}

function Stop-EuJob {
    if ($global:Eu.Job) { $global:Eu.Job.StopRequested = $true }
}

function Add-EuResult {
    param($Result)
    [void]$global:Eu.Job.Results.Add($Result)
}

# Runs one piece of work. It always leaves at least one result behind.
function Invoke-EuWork {
    param($Work)
    if (-not (Get-Command -Name $Work.Call -CommandType Function -ErrorAction SilentlyContinue)) {
        return New-EuResult -Name $Work.Name -Status failed -Group $Work.Group -Detail 'EZ Util cannot do this yet. Nothing was changed.'
    }
    try {
        $with = $Work.With
        $results = @(& $Work.Call @with | Where-Object { $_ -and $_.PSObject.Properties['Status'] })
        if ($results.Count) { return $results }
        New-EuResult -Name $Work.Name -Status failed -Group $Work.Group -Detail 'This step did not say whether it worked.'
    }
    catch {
        $detail = Get-EuBlockText $_.Exception
        if (-not $detail) { $detail = $_.Exception.Message }
        New-EuResult -Name $Work.Name -Status failed -Group $Work.Group -Detail $detail
    }
}

# Reads one finished setting back. If it did not stick, the result becomes a failure.
function Confirm-EuResult {
    param($Result, [string]$Id, [string]$Way)
    try {
        $wrong = @(Test-EuTweak -Id $Id -Way $Way)
        if ($wrong.Count) {
            $Result.Status = 'failed'
            $Result.Detail = "Windows did not keep these changes: $($wrong -join ', '). $($Result.Detail)".Trim()
        }
    }
    catch {
        $Result.Status = 'failed'
        $Result.Detail = "Could not check this change: $($_.Exception.Message)"
    }
}

function Confirm-EuChange {
    param([string]$Way)
    $done = @($global:Eu.Job.Results.ToArray() | Where-Object { $_.Id -and $_.Status -eq 'done' })
    $count = 0
    foreach ($result in $done) {
        Set-EuProgress -Part ($count / $done.Count) -Detail $result.Name
        $count++
        Confirm-EuResult -Result $result -Id $result.Id -Way $Way
    }
}

# Makes the restore point, and asks when that fails. Returns $false when the person chose to stop.
function Invoke-EuRestoreStep {
    param($Work)
    $job = $global:Eu.Job
    while ($true) {
        $result = @(Invoke-EuWork -Work $Work)[0]
        if ($result.Status -ne 'failed') {
            Add-EuResult $result
            return $true
        }
        $job.Answer = $null
        $job.Detail = $result.Detail
        $job.State = 'asking'
        while (-not $job.Answer -and -not $job.StopRequested) { Start-Sleep -Milliseconds 50 }
        $answer = $job.Answer
        if ($job.StopRequested) { $answer = 'stop' }
        $job.Answer = $null
        $job.Detail = ''
        $job.State = 'running'
        if ($answer -eq 'retry') { continue }
        $global:Eu.Restore = 'none'
        if ($answer -eq 'continue') { $global:Eu.Restore = 'declined' }
        Add-EuResult $result
        return ($answer -eq 'continue')
    }
}

# The body of the job. It runs in the background runspace.
function Invoke-EuJob {
    param($Plan)
    $ErrorActionPreference = 'Stop'
    $job = $global:Eu.Job
    $stopped = $false
    try {
        for ($i = 0; $i -lt @($Plan.Steps).Count -and -not $stopped; $i++) {
            $step = @($Plan.Steps)[$i]
            if ($job.StopRequested) { $stopped = $true; break }
            $job.Steps[$i].State = 'now'
            $job.Now = $step.Name
            $job.Detail = ''
            foreach ($work in @($step.Work)) {
                if ($job.StopRequested) { $stopped = $true; break }
                $job.Part = 0
                if ($work.Call -eq 'New-EuRestorePoint') {
                    if (-not (Invoke-EuRestoreStep -Work $work)) { $stopped = $true; break }
                }
                elseif ($work.Call -eq 'Confirm-EuChange') {
                    $way = $work.With.Way
                    Confirm-EuChange -Way $way
                }
                else {
                    $job.Detail = $work.Name
                    foreach ($result in @(Invoke-EuWork -Work $work)) { Add-EuResult $result }
                }
                $job.Done++
                $job.Part = 0
                Update-EuPercent
            }
            if (-not $stopped) { $job.Steps[$i].State = 'done' }
            if ($global:Eu.Broadcast) {
                try { Send-EuSettingChange }
                catch { Add-EuResult (New-EuResult -Name 'Refreshing the screen' -Status failed -Detail $_.Exception.Message) }
            }
        }
    }
    catch {
        Add-EuResult (New-EuResult -Name $global:Eu.Name -Status failed -Detail "Something went wrong and the rest was not done: $($_.Exception.Message)")
    }
    finally {
        $results = @($job.Results.ToArray())
        $changed = @($results | Where-Object { $_.Status -eq 'done' -and $_.Group -ne 'restore' }).Count
        $asked = @($results | Where-Object { $_.Restart -and $_.Status -ne 'skipped' }).Count
        $job.Restart = [bool]($asked -or ($Plan.Restart -and $changed))
        $job.Detail = ''
        if ($stopped) { $job.State = 'stopped' }
        else {
            $job.Percent = 100
            $job.State = 'finished'
        }
    }
}

function New-EuJobState {
    param($Plan)
    $total = 0
    $steps = @(foreach ($step in @($Plan.Steps)) {
            $total += @($step.Work).Count
            [hashtable]::Synchronized(@{ Name = $step.Name; State = 'waiting' })
        })
    [hashtable]::Synchronized(@{
            State = 'running'; Steps = $steps; Now = ''; Detail = ''; Percent = 0; Restart = $false
            Results = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList))
            Total = $total; Done = 0; Part = 0; Answer = $null; StopRequested = $false
            Shell = $null; Handle = $null
        })
}

function Start-EuJob {
    param([Parameter(Mandatory = $true)]$Plan)
    $old = $global:Eu.Job
    if ($old -and ($old.State -eq 'running' -or $old.State -eq 'asking')) { throw 'Something is still running.' }
    Close-EuJob

    # Looked up here, so the background job does not have to ask again.
    if (-not $global:Eu.Preview) { [void](Get-EuUser) }

    $initial = [System.Management.Automation.Runspaces.InitialSessionState]::CreateDefault()
    foreach ($function in @(Get-Command -CommandType Function -Name '*-Eu*')) {
        $entry = New-Object System.Management.Automation.Runspaces.SessionStateFunctionEntry -ArgumentList $function.Name, $function.Definition
        $initial.Commands.Add($entry)
    }
    $runspace = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace($initial)
    $runspace.Open()
    $runspace.SessionStateProxy.SetVariable('Eu', $global:Eu)

    $job = New-EuJobState -Plan $Plan
    $global:Eu.Job = $job
    $shell = [System.Management.Automation.PowerShell]::Create()
    $shell.Runspace = $runspace
    [void]$shell.AddCommand('Invoke-EuJob').AddParameter('Plan', $Plan)
    $job.Shell = $shell
    $job.Handle = $shell.BeginInvoke()
}

# Frees the background runspace. Call it when the job is finished. -Force stops after the current item and waits.
function Close-EuJob {
    param([switch]$Force)
    if (-not $global:Eu) { return }
    $job = $global:Eu.Job
    if (-not $job -or -not $job.Shell) { return }
    if ($Force) { $job.StopRequested = $true }
    elseif ($job.State -eq 'running' -or $job.State -eq 'asking') { return }
    $shell = $job.Shell
    try { [void]$shell.EndInvoke($job.Handle) }
    catch {
        Add-EuResult (New-EuResult -Name $global:Eu.Name -Status failed -Detail $_.Exception.Message)
        $job.State = 'finished'
    }
    finally {
        $runspace = $shell.Runspace
        $shell.Dispose()
        $runspace.Dispose()
        $job.Shell = $null
        $job.Handle = $null
    }
}
