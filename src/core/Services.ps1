# Windows services. A service that is not on this PC is left alone.

function Get-EuService {
    param([Parameter(Mandatory = $true)][string]$Name)
    try { Get-Service -Name $Name -ErrorAction Stop }
    catch { if ($_.CategoryInfo.Category -ne 'ObjectNotFound') { throw } }
}

function Invoke-EuServiceAction {
    param($Action, [string]$Way)
    $name = $Action.name
    if ($Way -eq 'Apply') { $startup = $Action.apply; $stop = [bool]$Action.stop; $start = $false }
    else { $startup = $Action.default.startup; $stop = $false; $start = [bool]$Action.default.start }

    if (-not $global:Eu.Preview -and -not (Get-EuService -Name $name)) { return 'skipped' }

    Invoke-EuWrite -Kind service -Target "$name startup $startup" -Do {
        Set-Service -Name $name -StartupType $startup -ErrorAction Stop
    }
    if ($stop) {
        Invoke-EuWrite -Kind service -Target "$name stop" -Do {
            if ((Get-EuService -Name $name).Status -ne 'Stopped') { Stop-Service -Name $name -Force -ErrorAction Stop }
        }
    }
    if ($start) {
        Invoke-EuWrite -Kind service -Target "$name start" -Do {
            if ((Get-EuService -Name $name).Status -ne 'Running') { Start-Service -Name $name -ErrorAction Stop }
        }
    }
    'done'
}

function Test-EuServiceAction {
    param($Action, [string]$Way)
    $startup = $Action.apply
    if ($Way -ne 'Apply') { $startup = $Action.default.startup }
    $service = Get-EuService -Name $Action.name
    # Windows sets some services to start by themselves for as long as they have work waiting.
    if ($service -and $Way -ne 'Apply' -and $Action.windowsDecides -and [string]$service.StartType -ne 'Disabled') { return }
    if ($service -and [string]$service.StartType -ne $startup) { $Action.name }
}
