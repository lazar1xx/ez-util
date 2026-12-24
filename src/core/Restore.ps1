# Makes a Windows restore point and checks that it is really there.
# The real Windows calls sit in small functions so tests can stand in for them.

function Enable-EuSystemRestore {
    Invoke-EuWrite -Kind restore -Target 'turn on System Protection' -Do {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
    }
}

# Returns the warnings Windows showed.
function New-EuCheckpoint {
    param([Parameter(Mandatory = $true)][string]$Description)
    Invoke-EuWrite -Kind restore -Target "restore point $Description" -Do {
        $warnings = @()
        Checkpoint-Computer -Description $Description -RestorePointType MODIFY_SETTINGS -ErrorAction Stop -WarningVariable warnings -WarningAction SilentlyContinue
        $warnings | ForEach-Object { [string]$_ }
    }
}

function Get-EuRestorePoint {
    Get-ComputerRestorePoint -ErrorAction Stop
}

function New-EuRestorePoint {
    $ErrorActionPreference = 'Stop'
    $title = 'Restore point'
    $description = "$($global:Eu.Name) restore point"
    if ($global:Eu.Preview) {
        Invoke-EuWrite -Kind restore -Target "restore point $description"
        $global:Eu.Restore = 'made'
        return New-EuResult -Name $title -Status done -Group restore
    }

    $key = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
    $value = 'SystemRestorePointCreationFrequency'
    $problems = @()
    $made = $false
    $old = $null
    $changed = $false
    try {
        try { Enable-EuSystemRestore } catch { $problems += $_.Exception.Message }

        # Windows otherwise skips a second point within 24 hours.
        try {
            $old = Get-EuRegistryValue -Path $key -Name $value
            $changed = $true
            Set-EuRegistryValue -Path $key -Name $value -Value 0 -ValueKind DWord -WriteKind restore
        }
        catch { $problems += $_.Exception.Message }

        $before = @(Get-EuRestorePoint | ForEach-Object { $_.SequenceNumber })
        try { $problems += @(New-EuCheckpoint -Description $description) } catch { $problems += $_.Exception.Message }
        $new = @(Get-EuRestorePoint | Where-Object { $_.Description -eq $description -and $before -notcontains $_.SequenceNumber })
        $made = $new.Count -gt 0
    }
    catch { $problems += $_.Exception.Message }
    finally {
        if ($changed) {
            try {
                if ($old.Exists) { Set-EuRegistryValue -Path $key -Name $value -Value $old.Value -ValueKind DWord -WriteKind restore }
                else { Remove-EuRegistryValue -Path $key -Name $value -WriteKind restore }
            }
            catch { $problems += "Could not put back the restore point timing: $($_.Exception.Message)" }
        }
    }

    $problems = @($problems | Where-Object { $_ })
    if ($made) {
        $global:Eu.Restore = 'made'
        $note = ''
        if ($problems -match 'put back') { $note = @($problems -match 'put back') -join ' ' }
        return New-EuResult -Name $title -Status done -Detail $note -Group restore
    }
    $detail = 'Windows did not make a new restore point.'
    if ($problems.Count) { $detail += ' Windows said: ' + ($problems -join ' ') }
    New-EuResult -Name $title -Status failed -Detail $detail -Group restore
}
