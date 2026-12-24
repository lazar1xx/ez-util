# Joins src/ and config/ into one script.
#   .\build.ps1                          -> dist/easy-util.ps1 and dist/easy-util.lib.ps1
#   .\build.ps1 -Tag v0.1.0-preview      -> the same, with the download address inside
param([string]$Tag = '')

$ErrorActionPreference = 'Stop'

# The app name lives here and nowhere else.
$appName = 'Easy Util'
$repo = 'lazardmedenica-tech/ez-util'

if ($Tag -and $Tag -cnotmatch '^v[0-9A-Za-z.\-]+\z') { throw "Bad tag '$Tag'. Use something like v0.1.0-preview." }
$version = 'dev'
$url = ''
if ($Tag) {
    $version = $Tag
    $url = "https://github.com/$repo/releases/download/$Tag/easy-util.ps1"
}

$root = $PSScriptRoot
$dist = Join-Path $root 'dist'
if (-not (Test-Path -LiteralPath $dist)) { New-Item -ItemType Directory -Path $dist | Out-Null }

function Get-SourceFile([string]$folder, [string]$extension) {
    $path = Join-Path $root $folder
    if (-not (Test-Path -LiteralPath $path)) { return }
    Get-ChildItem -LiteralPath $path -Recurse -File |
        Where-Object { $_.Extension -eq $extension } |
        Sort-Object -Property FullName
}

function Read-SourceText([string]$path) {
    $text = [IO.File]::ReadAllText($path) -replace "`r`n", "`n"
    if ($text -match '[^\x00-\x7F]') { throw "$path has a non-ASCII character" }
    $text.TrimEnd()
}

$out = New-Object System.Text.StringBuilder
function Add-Line([string]$text) { [void]$out.Append($text).Append("`n") }

# Embedded text goes into single-quoted here-strings, so it stays readable.
function Add-Embedded([string]$key, [string]$path) {
    $text = Read-SourceText $path
    if ($text -match "(?m)^\s*'@") { throw "$path has a line starting with '@, which would end the text early" }
    Add-Line ("    `$raw['{0}'] = @'" -f ($key -replace "'", "''"))
    Add-Line $text
    Add-Line "'@"
}

Add-Line "# $appName $version"
Add-Line "# https://github.com/$repo"
Add-Line '# Built from src/ and config/ by build.ps1. Nothing in here is hidden or encoded. Licenses are at the end.'
Add-Line ''
Add-Line 'function Get-EuBuildInfo {'
Add-Line ("    @{{ Name = '{0}'; Version = '{1}'; Url = '{2}' }}" -f $appName, $version, $url)
Add-Line '}'
Add-Line ''
Add-Line 'function Get-EuEmbedded {'
Add-Line '    $raw = @{}'
foreach ($f in @(Get-SourceFile 'config' '.json')) { Add-Embedded ('data/' + $f.BaseName) $f.FullName }
$seen = @{}
foreach ($f in @(Get-SourceFile 'src' '.xaml')) {
    if ($seen.ContainsKey($f.BaseName)) { throw "Two XAML files are called $($f.BaseName)" }
    $seen[$f.BaseName] = 1
    Add-Embedded ('xaml/' + $f.BaseName) $f.FullName
}
Add-Line '    return $raw'
Add-Line '}'

foreach ($folder in 'src/core', 'src/windows', 'src/ui', 'src/tabs', 'src/flow') {
    foreach ($f in @(Get-SourceFile $folder '.ps1')) {
        Add-Line ''
        Add-Line (Read-SourceText $f.FullName)
    }
}
$main = Join-Path $root 'src/main.ps1'
$hasMain = Test-Path -LiteralPath $main
if ($hasMain) {
    Add-Line ''
    Add-Line (Read-SourceText $main)
}

$library = $out.ToString()
$app = $library
if ($hasMain) {
    # People get this one file, so the license texts travel with it, as the licenses ask.
    $notices = Read-SourceText (Join-Path $root 'THIRD-PARTY-NOTICES.md')
    $legal = "$appName is free and open source.`n`n" + (Read-SourceText (Join-Path $root 'LICENSE'))
    foreach ($name in 'Space Grotesk', 'Feather', 'Lucide') {
        $text = [regex]::Match($notices, "(?ms)^## $name\n+``````\n(.+?)\n``````")
        if (-not $text.Success) { throw "THIRD-PARTY-NOTICES.md has no license for $name" }
        $what = 'Some icons are'
        if ($name -eq 'Space Grotesk') { $what = 'The letter shapes of the headings are' }
        $legal += "`n`n$what from $name.`n`n" + $text.Groups[1].Value
    }
    $app = $library + "`nStart-EasyUtil`n`n" + ($legal -replace '(?m)^', '# ' -replace '(?m)^# $', '#') + "`n"
}

$ascii = [Text.Encoding]::ASCII
[IO.File]::WriteAllText((Join-Path $dist 'easy-util.lib.ps1'), $library, $ascii)
[IO.File]::WriteAllText((Join-Path $dist 'easy-util.ps1'), $app, $ascii)
Write-Host ("Built dist/easy-util.ps1 ({0}, {1} bytes)" -f $version, $app.Length)
