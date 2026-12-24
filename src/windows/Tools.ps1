# Running slow tools without freezing the job. Used by everything in src/windows.

# A full path to a tool in System32, so nothing else on the path can be picked up instead.
function Get-EuSystemTool {
    param([Parameter(Mandatory = $true)][string]$Name)
    if ($env:SystemRoot) { return "$env:SystemRoot\System32\$Name" }
    $Name
}

# Quotes arguments the way Windows programs expect them.
function ConvertTo-EuArgumentLine {
    param([string[]]$Arguments)
    $parts = foreach ($item in @($Arguments)) {
        if ($item -ne '' -and $item -notmatch '[\s"]') { $item; continue }
        $text = [regex]::Replace($item, '(\\*)"', '$1$1\"')
        $text = [regex]::Replace($text, '(\\+)$', '$1$1')
        '"' + $text + '"'
    }
    @($parts) -join ' '
}

# Starts a program, keeps the progress bar moving, and stops it when it takes too long.
function Wait-EuProcess {
    param(
        [Parameter(Mandatory = $true)][Diagnostics.ProcessStartInfo]$Info,
        [int]$TimeoutSec = 1800,
        [int]$ExpectSec = 120
    )
    $process = [Diagnostics.Process]::Start($Info)
    $timedOut = $false
    try {
        $output = $null
        $problems = $null
        if ($Info.RedirectStandardOutput) { $output = $process.StandardOutput.ReadToEndAsync() }
        if ($Info.RedirectStandardError) { $problems = $process.StandardError.ReadToEndAsync() }
        $clock = [Diagnostics.Stopwatch]::StartNew()
        while (-not $process.WaitForExit(500)) {
            Set-EuProgress -Part ([math]::Min(0.95, $clock.Elapsed.TotalSeconds / $ExpectSec))
            if ($clock.Elapsed.TotalSeconds -gt $TimeoutSec) {
                $timedOut = $true
                Stop-EuProcessTree -Id $process.Id
                [void]$process.WaitForExit(10000)
                break
            }
        }
        $text = ''
        # A program it started may keep the pipe open, so do not wait for ever.
        foreach ($task in @($output, $problems)) {
            if ($task -and $task.Wait(10000)) { $text += $task.Result }
        }
        $code = -1
        if ($process.HasExited) { $code = $process.ExitCode }
        New-Object psobject -Property @{ ExitCode = $code; Output = $text; TimedOut = $timedOut }
    }
    finally {
        if (-not $process.HasExited) { Stop-EuProcessTree -Id $process.Id }
        $process.Dispose()
    }
}

function Stop-EuProcessTree {
    param([int]$Id)
    try {
        if ($env:SystemRoot) { & (Get-EuSystemTool 'taskkill.exe') /PID $Id /T /F 2>&1 | Out-Null }
        else { Stop-Process -Id $Id -Force -ErrorAction Stop }
    }
    catch { Write-Verbose "Could not stop process ${Id}: $($_.Exception.Message)" }
}

# Like Invoke-EuNative, for tools that run for minutes.
function Invoke-EuTool {
    param(
        [Parameter(Mandatory = $true)][string]$File,
        [string[]]$Arguments = @(),
        [int[]]$Ok = @(0),
        [string]$Target = '',
        [string]$Kind = 'native',
        [int]$TimeoutSec = 1800,
        [int]$ExpectSec = 120,
        [Text.Encoding]$Encoding,
        [switch]$ShowWindow,
        [switch]$AnyExit
    )
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = $File
    $info.Arguments = ConvertTo-EuArgumentLine -Arguments $Arguments
    $info.UseShellExecute = $false
    if (-not $ShowWindow) {
        $info.CreateNoWindow = $true
        $info.RedirectStandardOutput = $true
        $info.RedirectStandardError = $true
        if ($Encoding) {
            $info.StandardOutputEncoding = $Encoding
            $info.StandardErrorEncoding = $Encoding
        }
    }
    $label = $Target
    if (-not $label) { $label = "$File $($info.Arguments)" }
    $run = Invoke-EuWrite -Kind $Kind -Target $label -Do {
        Wait-EuProcess -Info $info -TimeoutSec $TimeoutSec -ExpectSec $ExpectSec
    }
    if (-not $run) { return New-Object psobject -Property @{ ExitCode = 0; Output = ''; TimedOut = $false } }
    if (-not $AnyExit) {
        $name = [IO.Path]::GetFileNameWithoutExtension($File)
        if ($run.TimedOut) { throw "$name took too long and was stopped." }
        if ($Ok -notcontains $run.ExitCode) { throw "$name failed with exit code $($run.ExitCode)." }
    }
    $run
}
