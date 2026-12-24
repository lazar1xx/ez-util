# Plans and the background job. The work is made up, so nothing on the machine changes.

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist/easy-util.lib.ps1')

    function Invoke-EuFakeWork {
        param([string]$Name, [int]$Ms = 0, [switch]$Fail)
        Set-EuProgress -Part 0.5
        Start-Sleep -Milliseconds $Ms
        if ($Fail) { throw "$Name broke." }
        New-EuResult -Name $Name -Status done -Id $Name
    }
    function New-FakePlan([object[]]$work) {
        @{ Kind = 'apply'; Way = 'Apply'; Restart = $false; Steps = @(@{ Name = 'Changing settings'; Work = $work }) }
    }
    function New-Fake([string]$name, [int]$ms = 0, [switch]$fail) {
        New-EuWork -Name $name -Group setting -Call 'Invoke-EuFakeWork' -With @{ Name = $name; Ms = $ms; Fail = [bool]$fail }
    }
    function Wait-TestJob([string[]]$states = @('finished', 'stopped')) {
        $until = (Get-Date).AddSeconds(30)
        while ($states -notcontains $global:Eu.Job.State) {
            if ((Get-Date) -gt $until) { throw "The job stayed $($global:Eu.Job.State)." }
            Start-Sleep -Milliseconds 20
        }
    }
}

AfterAll {
    Close-EuJob -Force
    Remove-Variable Eu -Scope Global -ErrorAction SilentlyContinue
}

Describe 'Plans' {
    BeforeEach { Initialize-Eu -Preview }

    It 'puts the restore point first and the check last' {
        $plan = New-EuPlan -Kind apply -Tweaks 'game-mode', 'gpu-scheduling' -Apps 'Edge', 'Clipchamp' -Browser Chrome
        @($plan.Steps | ForEach-Object { $_.Name }) | Should -Be @('Making a restore point', 'Changing settings', 'Removing apps', 'Checking everything worked')
        $plan.Restart | Should -BeTrue
        @($plan.Steps[2].Work | ForEach-Object { $_.Call }) | Should -Be @('Remove-EuEdge', 'Remove-EuApp')
    }

    It 'leaves the restore point out once one was made' {
        $global:Eu.Restore = 'made'
        @((New-EuPlan -Kind apply -Tweaks 'game-mode').Steps)[0].Name | Should -Be 'Changing settings'
    }

    It 'covers cleanup, installs and repairs' {
        (New-EuPlan -Kind clean -Ids 'temp-files').Steps[1].Name | Should -Be 'Clearing temp files'
        $install = New-EuPlan -Kind install -Names 'Steam'
        $install.Steps[1].Name | Should -Be 'Installing Steam'
        $install.Steps[1].Work[0].With.Id | Should -Be 'Valve.Steam'
        (New-EuPlan -Kind fix -Ids 'reset-network').Restart | Should -BeTrue
    }

    It 'makes no restore point for a virus scan' {
        @((New-EuPlan -Kind fix -Ids 'virus-scan').Steps).Count | Should -Be 1
    }

    It 'runs a whole preview plan to the end' {
        Start-EuJob -Plan (New-EuPlan -Kind apply -Tweaks 'game-mode', 'mouse-acceleration', 'transparency')
        Wait-TestJob
        $global:Eu.Job.State | Should -Be 'finished'
        @($global:Eu.Job.Results | Where-Object { $_.Status -ne 'done' }) | Should -BeNullOrEmpty
        @($global:Eu.Writes | Where-Object { $_.Target -eq 'WM_SETTINGCHANGE' }).Count | Should -Be 1
        Close-EuJob
        $global:Eu.Job.Shell | Should -BeNullOrEmpty
    }
}

Describe 'The background job' {
    BeforeEach { Initialize-Eu -Preview }
    AfterEach { Close-EuJob -Force }

    It 'returns at once, only moves forward, and is 100 only when finished' {
        $watch = [Diagnostics.Stopwatch]::StartNew()
        Start-EuJob -Plan (New-FakePlan @((New-Fake a 700), (New-Fake b 700), (New-Fake c 700)))
        $watch.ElapsedMilliseconds | Should -BeLessThan 1500
        $global:Eu.Job.State | Should -Be 'running'
        $seen = @()
        while ($global:Eu.Job.State -eq 'running') {
            $seen += $global:Eu.Job.Percent
            Start-Sleep -Milliseconds 50
        }
        @($seen | Sort-Object) | Should -Be $seen
        @($seen | Where-Object { $_ -gt 0 -and $_ -lt 100 }).Count | Should -BeGreaterThan 0
        $global:Eu.Job.Percent | Should -Be 100
    }

    It 'carries on after a failure and reports it' {
        $missing = New-EuWork -Name 'later' -Group app -Call 'Remove-EuNothingYet'
        Start-EuJob -Plan (New-FakePlan @((New-Fake a), (New-Fake b -fail), $missing, (New-Fake c)))
        Wait-TestJob
        @($global:Eu.Job.Results | ForEach-Object { $_.Status }) | Should -Be @('done', 'failed', 'failed', 'done')
        $global:Eu.Job.Results[1].Detail | Should -Be 'b broke.'
        $global:Eu.Job.Results[2].Detail | Should -BeLike '*cannot do this yet*'
    }

    It 'stops after the current item' {
        Start-EuJob -Plan (New-FakePlan @((New-Fake a 500), (New-Fake b), (New-Fake c)))
        Start-Sleep -Milliseconds 100
        Stop-EuJob
        Wait-TestJob
        $global:Eu.Job.State | Should -Be 'stopped'
        @($global:Eu.Job.Results | ForEach-Object { $_.Name }) | Should -Not -Contain 'c'
        $global:Eu.Job.Percent | Should -BeLessThan 100
    }
}

Describe 'Checking everything worked' {
    BeforeAll {
        function Test-EuTweak { param($Id, $Way) if ($Id -eq 'b') { 'SomeValue' } }
    }
    BeforeEach { Initialize-Eu -Preview }
    AfterEach { Close-EuJob -Force }

    It 'turns a change that did not stick into a failure' {
        $plan = New-FakePlan @((New-Fake a), (New-Fake b))
        $plan.Steps += @{ Name = 'Checking everything worked'; Work = @(New-EuWork -Name 'Checking' -Group setting -Call 'Confirm-EuChange' -With @{ Way = 'Apply' }) }
        Start-EuJob -Plan $plan
        Wait-TestJob
        @($global:Eu.Job.Results | ForEach-Object { $_.Status }) | Should -Be @('done', 'failed')
        $global:Eu.Job.Results[1].Detail | Should -BeLike '*SomeValue*'
    }
}

Describe 'When the restore point fails' {
    BeforeAll {
        function New-EuRestorePoint {
            if ($global:Eu.FakeFailures -gt 0) {
                $global:Eu.FakeFailures--
                return New-EuResult -Name 'Restore point' -Status failed -Group restore -Detail 'No.'
            }
            $global:Eu.Restore = 'made'
            New-EuResult -Name 'Restore point' -Status done -Group restore
        }
        function Start-FakeRestoreJob([int]$failures) {
            $global:Eu.FakeFailures = $failures
            $plan = New-FakePlan @((New-Fake a))
            $first = @{ Name = 'Making a restore point'; Work = @(New-EuWork -Name 'Restore point' -Group restore -Call 'New-EuRestorePoint') }
            $plan.Steps = @($first) + $plan.Steps
            Start-EuJob -Plan $plan
            Wait-TestJob 'asking'
            @($global:Eu.Job.Results).Count | Should -Be 0
        }
    }
    BeforeEach { Initialize-Eu -Preview }
    AfterEach { Close-EuJob -Force }

    It 'tries again when asked to' {
        Start-FakeRestoreJob 1
        Send-EuAnswer retry
        Wait-TestJob
        $global:Eu.Restore | Should -Be 'made'
        @($global:Eu.Job.Results | ForEach-Object { $_.Status }) | Should -Be @('done', 'done')
    }

    It 'changes nothing when told to stop' {
        Start-FakeRestoreJob 5
        Send-EuAnswer stop
        Wait-TestJob
        $global:Eu.Job.State | Should -Be 'stopped'
        $global:Eu.Restore | Should -Be 'none'
        @($global:Eu.Job.Results | Where-Object { $_.Name -eq 'a' }) | Should -BeNullOrEmpty
    }

    It 'goes on when told to continue' {
        Start-FakeRestoreJob 5
        Send-EuAnswer continue
        Wait-TestJob
        $global:Eu.Restore | Should -Be 'declined'
        @($global:Eu.Job.Results | ForEach-Object { $_.Status }) | Should -Be @('failed', 'done')
    }
}
