# The two network tweaks. They look only at physical network adapters.

function Get-EuAdapter {
    param([switch]$Up)
    $all = @(Get-NetAdapter -Physical -ErrorAction Stop)
    if ($Up) { $all = @($all | Where-Object { $_.Status -eq 'Up' -and (Test-EuAdapterDns $_) }) }
    $all
}

# An adapter can be up without a connection of its own, for example when it is part of a network bridge.
function Test-EuAdapterDns {
    param($Adapter)
    try { [void](Get-DnsClientServerAddress -InterfaceIndex $Adapter.InterfaceIndex -AddressFamily IPv4 -ErrorAction Stop); $true }
    catch {
        if ($_.CategoryInfo.Category -ne 'ObjectNotFound') { throw }
        $false
    }
}

function Invoke-EuDnsAction {
    param($Action, [string]$Way)
    if ($global:Eu.Preview) {
        Invoke-EuWrite -Kind dns -Target "DNS $Way"
        return 'done'
    }
    $adapters = @(Get-EuAdapter -Up)
    if (-not $adapters.Count) { return 'skipped' }
    $addresses = [string[]](@($Action.ipv4) + @($Action.ipv6))
    $typed = @($adapters | Where-Object { Test-EuTypedAddress $_ })
    foreach ($adapter in $adapters) {
        if ($typed -contains $adapter) { continue }
        $index = $adapter.InterfaceIndex
        Invoke-EuWrite -Kind dns -Target "$($adapter.Name) DNS $Way" -Do {
            if ($Way -eq 'Apply') { Set-DnsClientServerAddress -InterfaceIndex $index -ServerAddresses $addresses -ErrorAction Stop }
            else { Set-DnsClientServerAddress -InterfaceIndex $index -ResetServerAddresses -ErrorAction Stop }
        }
    }
    if ($typed.Count -eq $adapters.Count) { 'skipped' } else { 'done' }
    if ($typed.Count) { "A connection with a typed-in address was left alone: $(@($typed | ForEach-Object { $_.Name }) -join ', ')." }
}

# Windows cannot pick a DNS address for a typed-in connection, so there would be no way back.
function Test-EuTypedAddress {
    param($Adapter)
    [string](Get-NetIPInterface -InterfaceIndex $Adapter.InterfaceIndex -AddressFamily IPv4 -ErrorAction Stop).Dhcp -eq 'Disabled'
}

function Test-EuDnsAction {
    param($Action, [string]$Way)
    foreach ($adapter in @(Get-EuAdapter -Up)) {
        if (Test-EuTypedAddress $adapter) { continue }
        if ($Way -eq 'Apply') {
            $now = @(Get-DnsClientServerAddress -InterfaceIndex $adapter.InterfaceIndex -AddressFamily IPv4 -ErrorAction Stop |
                    ForEach-Object { $_.ServerAddresses })
            if (($now -join ',') -ne (@($Action.ipv4) -join ',')) { $adapter.Name }
        }
        else {
            # A typed-in DNS address is kept here. Empty means the automatic one is used.
            $key = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($adapter.InterfaceGuid)"
            if ((Get-EuRegistryValue -Path $key -Name 'NameServer').Value) { $adapter.Name }
        }
    }
}

# Adapters that offer the setting, each with its current property.
function Get-EuAdapterSetting {
    param([Parameter(Mandatory = $true)][string]$Keyword)
    # The keyword starts with a star, which would otherwise mean "anything".
    $literal = [System.Management.Automation.WildcardPattern]::Escape($Keyword)
    foreach ($adapter in @(Get-EuAdapter)) {
        $name = [System.Management.Automation.WildcardPattern]::Escape($adapter.Name)
        try { $found = @(Get-NetAdapterAdvancedProperty -Name $name -RegistryKeyword $literal -ErrorAction Stop) }
        catch {
            if ($_.CategoryInfo.Category -ne 'ObjectNotFound') { throw }
            continue
        }
        if ($found.Count) { New-Object psobject -Property @{ Adapter = $adapter.Name; Property = $found[0] } }
    }
}

function Invoke-EuAdapterAction {
    param($Action, [string]$Way)
    if ($global:Eu.Preview) {
        Invoke-EuWrite -Kind netadapter -Target "$($Action.keyword) $Way"
        return 'done'
    }
    $settings = @(Get-EuAdapterSetting -Keyword $Action.keyword)
    if (-not $settings.Count) { return 'skipped' }
    $literal = [System.Management.Automation.WildcardPattern]::Escape($Action.keyword)
    foreach ($item in $settings) {
        $name = [System.Management.Automation.WildcardPattern]::Escape($item.Adapter)
        # Reset takes only the display name, not the keyword.
        $display = [System.Management.Automation.WildcardPattern]::Escape([string]$item.Property.DisplayName)
        $value = "$($Action.apply)"
        Invoke-EuWrite -Kind netadapter -Target "$($item.Adapter) $($Action.keyword) $Way" -Do {
            if ($Way -eq 'Apply') { Set-NetAdapterAdvancedProperty -Name $name -RegistryKeyword $literal -RegistryValue $value -ErrorAction Stop }
            else { Reset-NetAdapterAdvancedProperty -Name $name -DisplayName $display -ErrorAction Stop }
        }
    }
    'done'
}

function Test-EuAdapterAction {
    param($Action, [string]$Way)
    foreach ($item in @(Get-EuAdapterSetting -Keyword $Action.keyword)) {
        $now = [string](@($item.Property.RegistryValue)[0])
        if ($Way -eq 'Apply') { $wanted = "$($Action.apply)" }
        else { $wanted = [string]$item.Property.DefaultRegistryValue }
        if ($wanted -ne '' -and $now -ne $wanted) { $item.Adapter }
    }
}
