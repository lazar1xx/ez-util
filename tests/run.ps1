# Runs every check in Windows PowerShell 5.1 on GitHub's Windows machines.
# Writes report.txt and screenshots to -Out. Exit code 0 means everything passed.
# On Linux it runs the checks that do not need Windows and skips the rest.
# GitHub gives each part its own machine, so they run at the same time. Without -Part everything runs.
param([string]$Out = 'out', [ValidateSet('', 'app', 'leftovers', 'edge', 'slow-apps', 'slow-repairs', 'slow-updates')][string]$Part = '')

# The test files that have a part of their own. All others are in the part called app.
$ownPart = @{
    'leftovers' = 'Leftovers.Tests.ps1'; 'edge' = 'Zz.Edge.Tests.ps1'
    'slow-apps' = 'Zz.SlowApps.Tests.ps1'; 'slow-repairs' = 'Zz.SlowRepairs.Tests.ps1'; 'slow-updates' = 'Zz.SlowUpdates.Tests.ps1'
}

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$onWindows = [Environment]::OSVersion.Platform -eq 'Win32NT'
if (-not (Test-Path $Out)) { New-Item -ItemType Directory -Path $Out | Out-Null }
$Out = (Resolve-Path $Out).Path
$script:failed = 0
$script:lines = New-Object System.Collections.Generic.List[string]

function Say([string]$text) { $script:lines.Add($text); Write-Host $text }
function Check([string]$name, [scriptblock]$body) {
    try { $detail = & $body; Say ("PASS  {0}  {1}" -f $name, ($detail -join ' ')) }
    catch { $script:failed++; Say ("FAIL  {0}  {1}" -f $name, $_.Exception.Message) }
}

Say ("PowerShell {0} on {1}" -f $PSVersionTable.PSVersion, [Environment]::OSVersion.VersionString)
$skip = '[\\/](\.git|dist|out|node_modules)[\\/]'
$files = Get-ChildItem -Path $root -Recurse -File | Where-Object { $_.FullName -notmatch $skip }

Check 'Every script parses' {
    $scripts = @($files | Where-Object { $_.Extension -in '.ps1', '.psm1' })
    foreach ($f in $scripts) {
        $errors = $null; $tokens = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tokens, [ref]$errors)
        if ($errors.Count) { throw "$($f.Name): $($errors[0].Message) line $($errors[0].Extent.StartLineNumber)" }
    }
    "$($scripts.Count) scripts"
}

Check 'Scripts, XAML and data are plain ASCII' {
    foreach ($f in ($files | Where-Object { $_.Extension -in '.ps1', '.psm1', '.xaml' -or $_.FullName -match '[\\/]config[\\/]' })) {
        $text = [IO.File]::ReadAllText($f.FullName)
        $m = [regex]::Match($text, '[^\x00-\x7F]')
        if ($m.Success) { throw "$($f.Name) has a non-ASCII character at position $($m.Index)" }
    }
}

Check 'Every tweak is complete' {
    $data = Get-Content (Join-Path $root 'config/tweaks.json') -Raw | ConvertFrom-Json
    $seen = @{}
    foreach ($t in $data.tweaks) {
        if ($seen.ContainsKey($t.id)) { throw "Duplicate id $($t.id)" }
        $seen[$t.id] = 1
        if (-not $t.name -or -not $t.note -or -not $t.windowsDefault) { throw "$($t.id) is missing text" }
        if (-not @($t.actions).Count) { throw "$($t.id) has no actions" }
        if ($t.label -eq 'Warning' -and -not $t.warning) { throw "$($t.id) needs its warning text" }
        if ($t.unproven -and @($t.presets).Count) { throw "$($t.id) is unproven, so no preset may tick it" }
        if ($t.warning -and @($t.presets).Count) { throw "$($t.id) has a warning, so no preset may tick it" }
        foreach ($a in $t.actions) {
            if ($a.type -like 'registry*' -and $null -eq $a.default) { throw "$($t.id) $($a.name) has no Windows default" }
        }
    }
    foreach ($entry in @($data.tweaks) + @($data.tweaks.actions)) {
        if ($entry.windows -and $entry.windows -notin 10, 11) { throw "$($entry.id) $($entry.name) is for Windows $($entry.windows)" }
    }
    "$(@($data.tweaks).Count) tweaks"
}

Check 'Other data files load' {
    foreach ($n in 'apps', 'debloat', 'repairs', 'content') {
        [void](Get-Content (Join-Path $root "config/$n.json") -Raw | ConvertFrom-Json)
    }
}

if ($onWindows -and $Part -in '', 'app') {
    Check 'A window can be drawn and saved as a picture' {
        Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
        [xml]$x = '<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Width="420" Height="120" Background="#0D0F12"><TextBlock Text="EZ Util test machine works" Foreground="#C9F24B" FontSize="22" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>'
        $el = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $x))
        $size = New-Object Windows.Size 420, 120
        $el.Measure($size); $el.Arrange((New-Object Windows.Rect $size)); $el.UpdateLayout()
        $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap 420, 120, 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
        $bmp.Render($el)
        $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
        $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
        $dir = Join-Path $Out 'screens'
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
        $fs = [IO.File]::Create((Join-Path $dir 'hello.png'))
        try { $enc.Save($fs) } finally { $fs.Close() }
    }
}

Check 'The app builds into one readable ASCII script' {
    & (Join-Path $root 'build.ps1') | Out-Null
    foreach ($name in 'ez-util.ps1', 'ez-util.lib.ps1') {
        $path = Join-Path $root "dist/$name"
        $errors = $null; $tokens = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
        if ($errors.Count) { throw "$($name): $($errors[0].Message) line $($errors[0].Extent.StartLineNumber)" }
        $m = [regex]::Match([IO.File]::ReadAllText($path), '[^\x00-\x7F]')
        if ($m.Success) { throw "$name has a non-ASCII character at position $($m.Index)" }
    }
}

$pesterFiles = @(Get-ChildItem -Path $PSScriptRoot -Recurse -Filter '*.Tests.ps1')
if ($Part -eq 'app') { $pesterFiles = @($pesterFiles | Where-Object { $ownPart.Values -notcontains $_.Name }) }
elseif ($Part) {
    $pesterFiles = @($pesterFiles | Where-Object { $_.Name -eq $ownPart[$Part] })
    if (-not $pesterFiles.Count) { throw "There is no test file for the part $Part." }
}
if ($pesterFiles.Count -and -not $onWindows) {
    # Nothing here changes the machine, so the files can run side by side. On Windows they run one by one.
    Check 'Pester tests' {
        $env:EZUTIL_NOTES = Join-Path $Out 'notes.txt'
        $env:EZUTIL_OUT = $Out
        $passed = 0; $skipped = 0; $bad = 0
        $all = $pesterFiles | ForEach-Object -ThrottleLimit ([Environment]::ProcessorCount) -Parallel {
            $command = 'Import-Module Pester -MinimumVersion 5.0; $r = Invoke-Pester -Path $env:EZUTIL_FILE -PassThru -Output None; ' +
            '@{ P = $r.PassedCount; S = $r.SkippedCount; C = $r.FailedContainersCount; F = @($r.Failed | ForEach-Object { "$($_.ExpandedPath): $($_.ErrorRecord[0].Exception.Message)" }) } | ConvertTo-Json -Compress'
            $text = & env "EZUTIL_FILE=$($_.FullName)" pwsh -NoProfile -Command $command 2>&1 | ForEach-Object { "$_" }
            @{ Name = $_.Name; Text = @($text) }
        }
        foreach ($one in $all) {
            $last = @($one.Text | Where-Object { $_ -like '{*"P":*' })
            if (-not $last.Count) { $bad++; Say "      - $($one.Name) did not finish: $($one.Text -join ' ')"; continue }
            $r = $last[-1] | ConvertFrom-Json
            $passed += $r.P; $skipped += $r.S; $bad += $r.C + @($r.F).Count
            foreach ($f in @($r.F)) { Say "      - $f" }
        }
        if ($bad) { throw "$bad failed, $passed passed" }
        "$passed passed, $skipped skipped"
    }
}
elseif ($pesterFiles.Count) {
    Check 'Pester tests' {
        if (-not (Get-Module -ListAvailable Pester | Where-Object { $_.Version.Major -ge 5 })) {
            Install-Module Pester -MinimumVersion 5.0 -Force -SkipPublisherCheck -Scope CurrentUser
        }
        Import-Module Pester -MinimumVersion 5.0
        # Tests can leave a line for the report here.
        $env:EZUTIL_NOTES = Join-Path $Out 'notes.txt'
        $env:EZUTIL_OUT = $Out
        $r = Invoke-Pester -Path @($pesterFiles | ForEach-Object { $_.FullName }) -PassThru -Output Detailed
        foreach ($t in $r.Skipped) {
            $why = ''
            if ($t.ErrorRecord) { $why = ': ' + ($t.ErrorRecord[0].Exception.Message -replace '^is skipped, because ') }
            Say "      skipped - $($t.ExpandedPath)$why"
        }
        if (Test-Path -LiteralPath $env:EZUTIL_NOTES) { foreach ($n in (Get-Content -LiteralPath $env:EZUTIL_NOTES)) { Say "      note - $n" } }
        foreach ($t in $r.Failed) { Say "      - $($t.ExpandedPath): $($t.ErrorRecord[0].Exception.Message)" }
        if ($r.FailedCount -or $r.FailedContainersCount) { throw "$($r.FailedCount) of $($r.TotalCount) failed" }
        "$($r.PassedCount) passed, $($r.SkippedCount) skipped"
    }
}

if ($onWindows -and $Part -in '', 'app') {
    Check 'Every screen can be pictured' {
        $ErrorActionPreference = 'Continue'
        $text = & powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File (Join-Path $PSScriptRoot 'screens.ps1') -Out $Out 2>&1 | ForEach-Object { "$_" }
        if ($LASTEXITCODE -ne 0) { throw ("exit code $LASTEXITCODE`n" + ($text -join "`n")) }
        "$(@(Get-ChildItem (Join-Path $Out 'screens') -Filter '*.png').Count) pictures"
    }
}

Say ("RESULT  {0}" -f $(if ($script:failed) { "$($script:failed) checks failed" } else { 'all checks passed' }))
[IO.File]::WriteAllLines((Join-Path $Out 'report.txt'), $script:lines)
exit $(if ($script:failed) { 1 } else { 0 })
