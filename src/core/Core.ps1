# Shared state, embedded data, and the one place that changes Windows.

function Initialize-Eu {
    param([switch]$Preview)
    $info = Get-EuBuildInfo
    $global:Eu = [hashtable]::Synchronized(@{
            Name      = $info.Name
            Version   = $info.Version
            Url       = $info.Url
            Raw       = Get-EuEmbedded
            Preview   = [bool]$Preview
            Windows   = Get-EuWindows
            Restore   = 'none'
            User      = $null
            Job       = $null
            Writes    = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList))
            Refused   = [hashtable]::Synchronized(@{})
            Broadcast = $false
        })
}

# 10 or 11. Windows 11 starts at build 22000.
function Get-EuWindows {
    $system = [Environment]::OSVersion
    if ($system.Platform -eq 'Win32NT' -and $system.Version.Build -lt 22000) { return 10 }
    11
}

# An entry with "windows": 10 or 11 in the data is only for that one.
function Test-EuHere($Entry) {
    -not $Entry.windows -or [int]$Entry.windows -eq $global:Eu.Windows
}

function Select-EuHere($Node) {
    if ($Node -isnot [Management.Automation.PSCustomObject]) { return }
    foreach ($part in @($Node.PSObject.Properties)) {
        if ($part.Value -is [array]) { $part.Value = @($part.Value | Where-Object { Test-EuHere $_ }) }
        foreach ($inner in @($part.Value)) { Select-EuHere $inner }
    }
}

function Get-EuData {
    param([Parameter(Mandatory = $true)][string]$Name)
    $text = $global:Eu.Raw["data/$Name"]
    if (-not $text) { throw "There is no data called $Name." }
    $data = ConvertFrom-Json -InputObject $text
    if ($text.Contains('"windows":')) { Select-EuHere $data }
    $data
}

function Get-EuXaml {
    param([Parameter(Mandatory = $true)][string]$Name)
    $text = $global:Eu.Raw["xaml/$Name"]
    if (-not $text) { throw "There is no window part called $Name." }
    $text
}

function ConvertTo-EuText {
    param([string]$Text)
    $Text.Replace("'", [string][char]0x2019)
}

function New-EuResult {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][ValidateSet('done', 'skipped', 'failed')][string]$Status,
        [string]$Detail = '',
        [ValidateSet('setting', 'app', 'clean', 'install', 'fix', 'restore')][string]$Group = 'setting',
        [switch]$Restart,
        [string]$Id = ''
    )
    New-Object psobject -Property ([ordered]@{
            Name = $Name; Status = $Status; Detail = $Detail; Group = $Group; Restart = [bool]$Restart; Id = $Id
        })
}

# The only place that changes Windows.
function Invoke-EuWrite {
    param(
        [Parameter(Mandatory = $true)][string]$Kind,
        [Parameter(Mandatory = $true)][string]$Target,
        [scriptblock]$Do
    )
    # These three change no settings: making the point itself, a virus scan, and restarting the PC.
    if ($global:Eu.Restore -eq 'none' -and @('restore', 'scan', 'restart') -notcontains $Kind) {
        throw "Nothing may change before a restore point is made. Stopped before: $Target"
    }
    [void]$global:Eu.Writes.Add((New-Object psobject -Property @{ Kind = $Kind; Target = $Target }))
    if ($global:Eu.Preview) { return }
    if ($Do) { & $Do }
}

function Invoke-EuNative {
    param(
        [Parameter(Mandatory = $true)][string]$File,
        [string[]]$Arguments = @(),
        [int[]]$Ok = @(0),
        [string]$Target = '',
        [string]$Kind = 'native'
    )
    $label = $Target
    if (-not $label) { $label = "$File $($Arguments -join ' ')" }
    $run = Invoke-EuWrite -Kind $Kind -Target $label -Do {
        # Windows PowerShell 5.1 turns a tool's error text into an error. The exit code decides instead.
        $ErrorActionPreference = 'Continue'
        $text = & $File @Arguments 2>&1 | Out-String
        New-Object psobject -Property @{ ExitCode = $LASTEXITCODE; Output = $text }
    }
    if (-not $run) { return New-Object psobject -Property @{ ExitCode = 0; Output = '' } }
    if ($Ok -notcontains $run.ExitCode) {
        $name = [IO.Path]::GetFileNameWithoutExtension($File)
        throw "$name failed with exit code $($run.ExitCode)."
    }
    $run
}
