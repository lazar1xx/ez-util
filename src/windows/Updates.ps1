# The extra steps after Windows Update is turned back on.

# The update repair service is protected. A normal PC has it on demand (3); only undo "disabled" (4).
function Repair-EuUpdateDefault {
    $path = 'HKLM:\SYSTEM\CurrentControlSet\Services\WaaSMedicSvc'
    if (-not $global:Eu.Preview) {
        $current = Get-EuRegistryValue -Path $path -Name 'Start'
        if (-not $current.Exists -or $current.Value -ne 4) { return }
    }
    try {
        Set-EuRegistryValue -Path $path -Name 'Start' -Value 3 -ValueKind 'DWord'
        New-EuResult -Name 'Update repair service' -Status done
    }
    catch {
        New-EuResult -Name 'Update repair service' -Status skipped -Detail 'Windows keeps its update repair service locked, so that one was left as it was.'
    }
}
