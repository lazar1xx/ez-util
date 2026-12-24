# The restore point: success, failure, and "Windows skipped it", then one real try.

BeforeDiscovery {
    $script:canChange = $env:GITHUB_ACTIONS -eq 'true' -and [Environment]::OSVersion.Platform -eq 'Win32NT'
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist/easy-util.lib.ps1')
}

AfterAll { Remove-Variable Eu -Scope Global -ErrorAction SilentlyContinue }

Describe 'Restore point with a stand-in for Windows' {
    BeforeEach {
        Initialize-Eu
        $script:points = @()
        $script:oldFrequency = $null
        $script:frequency = New-Object System.Collections.ArrayList
        Mock Enable-EuSystemRestore { }
        Mock Get-EuRestorePoint { $script:points }
        Mock New-EuCheckpoint { $script:points = @(New-Object psobject -Property @{ SequenceNumber = 7; Description = $Description }) }
        Mock Get-EuRegistryValue { New-Object psobject -Property @{ Exists = $null -ne $script:oldFrequency; Value = $script:oldFrequency } }
        Mock Set-EuRegistryValue { [void]$script:frequency.Add("set $Value $WriteKind") }
        Mock Remove-EuRegistryValue { [void]$script:frequency.Add("remove $WriteKind") }
    }

    It 'succeeds when a new point with our name appears' {
        (New-EuRestorePoint).Status | Should -Be 'done'
        $global:Eu.Restore | Should -Be 'made'
        $script:frequency | Should -Be @('set 0 restore', 'remove restore')
    }

    It 'puts back the timing value that was there' {
        $script:oldFrequency = 1440
        [void](New-EuRestorePoint)
        $script:frequency | Should -Be @('set 0 restore', 'set 1440 restore')
    }

    It 'fails when Windows cannot make one, and still puts the value back' {
        Mock New-EuCheckpoint { throw 'Protection is off.' }
        $result = New-EuRestorePoint
        $result.Status | Should -Be 'failed'
        $result.Detail | Should -BeLike '*Protection is off.*'
        $global:Eu.Restore | Should -Be 'none'
        $script:frequency[-1] | Should -Be 'remove restore'
    }

    It 'fails when Windows only warns and makes nothing, even if an old point has our name' {
        $script:points = @(New-Object psobject -Property @{ SequenceNumber = 3; Description = "$($global:Eu.Name) restore point" })
        Mock New-EuCheckpoint { 'A restore point cannot be created because one already exists.' }
        $result = New-EuRestorePoint
        $result.Status | Should -Be 'failed'
        $result.Detail | Should -BeLike '*already exists*'
    }

    It 'fails when the points cannot be listed' {
        Mock Get-EuRestorePoint { throw 'Not supported.' }
        (New-EuRestorePoint).Status | Should -Be 'failed'
        $global:Eu.Restore | Should -Be 'none'
    }
}

Describe 'Restore point in preview' {
    It 'records and touches nothing' {
        Initialize-Eu -Preview
        (New-EuRestorePoint).Status | Should -Be 'done'
        $global:Eu.Writes[0].Kind | Should -Be 'restore'
    }
}

Describe 'Restore point on a real Windows test machine' -Tag 'Windows' -Skip:(-not $script:canChange) {
    # Windows Server has no System Restore. What happened is written down.
    It 'is tried once and the result recorded' {
        Initialize-Eu
        $result = New-EuRestorePoint
        Write-Host "REAL RESTORE POINT: $($result.Status) - $($result.Detail) - $([Environment]::OSVersion.VersionString)"
        $result.Status | Should -BeIn @('done', 'failed')
        if ($result.Status -eq 'done') { $global:Eu.Restore | Should -Be 'made' }
        else { $global:Eu.Restore | Should -Be 'none' }
    }
}
