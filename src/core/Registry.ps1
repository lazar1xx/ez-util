# Registry reads and writes.

function Get-EuRegistryValue {
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][string]$Name)
    $result = New-Object psobject -Property @{ Exists = $false; Value = $null; ValueKind = $null }
    if (-not (Test-Path -LiteralPath $Path)) { return $result }
    $key = Get-Item -LiteralPath $Path -ErrorAction Stop
    if (@($key.GetValueNames()) -contains $Name) {
        $result.Exists = $true
        $result.Value = $key.GetValue($Name, $null, 'DoNotExpandEnvironmentNames')
        $result.ValueKind = [string]$key.GetValueKind($Name)
    }
    $result
}

function Set-EuRegistryValue {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name,
        $Value,
        [string]$ValueKind = 'DWord',
        [string]$WriteKind = 'registry'
    )
    Invoke-EuWrite -Kind $WriteKind -Target "$Path\$Name" -Do {
        # Only when it is missing: New-Item -Force on an existing key empties it.
        if (-not (Test-Path -LiteralPath $Path)) { New-Item -Path $Path -Force -ErrorAction Stop | Out-Null }
        New-ItemProperty -LiteralPath $Path -Name $Name -Value $Value -PropertyType $ValueKind -Force -ErrorAction Stop | Out-Null
    }
}

function Remove-EuRegistryValue {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name,
        [string]$WriteKind = 'registry'
    )
    Invoke-EuWrite -Kind $WriteKind -Target "$Path\$Name" -Do {
        if ((Get-EuRegistryValue -Path $Path -Name $Name).Exists) {
            Remove-ItemProperty -LiteralPath $Path -Name $Name -Force -ErrorAction Stop
        }
    }
}

# Changes one "key=value;" pair in a line of text. $null takes the pair out. The others stay as they are.
function Set-EuListItem {
    param([string]$Text, [Parameter(Mandatory = $true)][string]$Key, $Value)
    $pairs = New-Object System.Collections.Generic.List[string]
    $found = $false
    foreach ($pair in ([string]$Text).Split(';')) {
        if (-not $pair) { continue }
        if ($pair.Split('=')[0].Trim() -eq $Key) {
            if (-not $found -and $null -ne $Value) { $pairs.Add("$Key=$Value") }
            $found = $true
        }
        else { $pairs.Add($pair) }
    }
    if (-not $found -and $null -ne $Value) { $pairs.Add("$Key=$Value") }
    if (-not $pairs.Count) { return '' }
    ($pairs -join ';') + ';'
}

function Get-EuListItem {
    param([string]$Text, [Parameter(Mandatory = $true)][string]$Key)
    foreach ($pair in ([string]$Text).Split(';')) {
        $parts = $pair.Split([char[]]'=', 2)
        if ($parts.Count -eq 2 -and $parts[0].Trim() -eq $Key) { return $parts[1] }
    }
}

# What a registry action should leave behind: Delete, or Value.
function Get-EuWanted {
    param($Action, [string]$Way)
    if ($Way -eq 'Apply') { return New-Object psobject -Property @{ Delete = $false; Value = $Action.apply } }
    if ($Action.default.action -eq 'delete') { return New-Object psobject -Property @{ Delete = $true; Value = $null } }
    New-Object psobject -Property @{ Delete = $false; Value = $Action.default.value }
}

# True for a setting that is left alone, both ways, on a PC where Windows made no value for it.
# Making one would let the way back turn on something that was never on.
function Test-EuNotOnThisPc {
    param($Action)
    if (-not $Action.default.onlyIfThere -or $global:Eu.Preview) { return $false }
    -not (Get-EuRegistryValue -Path (Resolve-EuPath $Action.path) -Name $Action.name).Exists
}

function Invoke-EuRegistryAction {
    param($Action, [string]$Way)
    $path = Resolve-EuPath $Action.path
    $wanted = Get-EuWanted -Action $Action -Way $Way
    if (Test-EuNotOnThisPc -Action $Action) { return 'skipped' }
    if ($Action.type -eq 'registryListItem') {
        $current = New-Object psobject -Property @{ Exists = $true; Value = '' }
        if (-not $global:Eu.Preview) { $current = Get-EuRegistryValue -Path $path -Name $Action.name }
        if ($wanted.Delete -and -not $current.Exists) { return 'done' }
        $text = Set-EuListItem -Text $current.Value -Key $Action.key -Value $wanted.Value
        Set-EuRegistryValue -Path $path -Name $Action.name -Value $text -ValueKind $Action.kind
    }
    elseif ($wanted.Delete) { Remove-EuRegistryValue -Path $path -Name $Action.name }
    else { Set-EuRegistryValue -Path $path -Name $Action.name -Value $wanted.Value -ValueKind $Action.kind }
    'done'
}

function Test-EuRegistryAction {
    param($Action, [string]$Way)
    if (Test-EuNotOnThisPc -Action $Action) { return }
    $wanted = Get-EuWanted -Action $Action -Way $Way
    $current = Get-EuRegistryValue -Path (Resolve-EuPath $Action.path) -Name $Action.name
    if ($Action.type -eq 'registryListItem') {
        $item = $null
        if ($current.Exists) { $item = Get-EuListItem -Text $current.Value -Key $Action.key }
        if ($wanted.Delete) { if ($null -ne $item) { $Action.key } }
        elseif ($null -eq $item -or [string]$item -ne [string]$wanted.Value) { $Action.key }
        return
    }
    if ($wanted.Delete) { if ($current.Exists) { $Action.name } }
    elseif (-not $current.Exists -or [string]$current.Value -ne [string]$wanted.Value) { $Action.name }
    elseif ($current.ValueKind -and $current.ValueKind -ne $Action.kind) { $Action.name }
}
