#requires -Version 7.3
[CmdletBinding(DefaultParameterSetName = 'Query')]
param(
    [Parameter(Mandatory, Position = 0, ParameterSetName = 'Query')]
    [ValidateNotNullOrEmpty()]
    [string]$Query,

    [Parameter(Mandatory, ParameterSetName = 'Regex')]
    [ValidateNotNullOrEmpty()]
    [string]$Regex,

    [string]$SearchPath,
    [ValidateSet('All', 'Files', 'Folders')]
    [string]$Kind = 'All',
    [ValidateRange(1, 2147483647)]
    [int]$MaxResults = 100,
    [ValidateRange(0, 2147483647)]
    [int]$Offset = 0,
    [ValidateNotNullOrEmpty()]
    [string]$Sort = 'Path',
    [ValidateNotNullOrEmpty()]
    [string]$Columns = 'filename',
    [ValidateSet('Text', 'Csv', 'Tsv', 'Json')]
    [string]$Format = 'Text',
    [switch]$Descending,
    [switch]$MatchPath,
    [switch]$CaseSensitive,
    [string]$Instance,
    [string]$EsPath,
    [switch]$AllowContent,
    [ValidateRange(0, 60000)]
    [int]$DatabaseWaitMs = 3000,
    [switch]$Preview
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false

if ($PSCmdlet.ParameterSetName -eq 'Regex') {
    if ($Regex.Contains('"')) {
        throw 'Use the PCRE escape \x22 for a literal double quote in -Regex.'
    }
    $Query = 'regex:"' + $Regex + '"'
}

# Conservative check for direct content functions, not a complete query parser.
$contentFunctionPattern = '(?i)(?<![\p{L}\p{N}_-])(?:content|ansi-?content|utf-?8-?content|utf-?16-?(?:be-?)?content)\*?\s*:'
$hasContentQuery = $PSCmdlet.ParameterSetName -eq 'Query' -and $Query -match $contentFunctionPattern
if ($hasContentQuery -and -not $AllowContent) {
    throw 'Content search is disabled. Use -AllowContent only when the user explicitly requests file-content search.'
}

if ($EsPath) {
    $esExecutable = (Resolve-Path -LiteralPath $EsPath).ProviderPath
} elseif (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'es.exe') -PathType Leaf) {
    $esExecutable = Join-Path $PSScriptRoot 'es.exe'
} else {
    $esCommand = Get-Command es.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $esCommand) {
        throw 'es.exe was not found. Supply -EsPath or obtain ES from https://www.voidtools.com/downloads/.'
    }
    $esExecutable = $esCommand.Source
}

# Retain the original convenience spelling; let ES validate other properties.
$sortName = if ($Sort -eq 'DateModified') { 'date-modified' } else { $Sort }
$outputSwitch = switch ($Format) {
    'Text' { '-txt' }
    'Csv' { '-csv' }
    'Tsv' { '-tsv' }
    'Json' { '-json' }
}
$isPathOutput = $Format -eq 'Text' -and $Columns -eq 'filename'
$arguments = @(
    '-no-argv', '-columns', $Columns, $outputSwitch, '-cp', '65001',
    '-date-format', '1', '-size-format', '1', '-no-digit-grouping',
    '-no-footer', '-no-highlight', '-no-pause',
    '-no-double-quote', '-no-folder-append-path-separator',
    '-no-whole-word', '-no-prefix', '-no-suffix',
    '-no-ignore-punctuation', '-no-ignore-whitespace', '-no-diacritics',
    '-viewport-count', [string]$MaxResults, '-viewport-offset', [string]$Offset,
    '-timeout', [string]$DatabaseWaitMs, '-sort', $sortName
)
$arguments += if ($Format -in @('Csv', 'Tsv')) { '-header' } else { '-no-header' }
$arguments += if ($Descending) { '-sort-descending' } else { '-sort-ascending' }
$arguments += if ($MatchPath) { '-match-path' } else { '-no-match-path' }
$arguments += if ($CaseSensitive) { '-case' } else { '-no-case' }
if ($Instance) { $arguments += @('-instance', $Instance) }
if ($SearchPath) { $arguments += @('-path', $SearchPath) }
if ($Kind -eq 'Files') { $arguments += '/a-d' }
if ($Kind -eq 'Folders') { $arguments += '/ad' }
# ES -search uses its own triple-quote parser even with -argv enabled.
# Build an ES command line for a direct process launch, without any shell.
$arguments += @('-search', $Query)
function ConvertTo-EsArgument {
    param([string]$Value)
    if ($Value.Length -eq 0 -or $Value -match '[\s"]') {
        return '"' + $Value.Replace('"', '"""') + '"'
    }
    return $Value
}
$commandLine = ($arguments | ForEach-Object { ConvertTo-EsArgument $_ }) -join ' '

if ($Preview) {
    [pscustomobject]@{
        Executable = $esExecutable
        Arguments = $arguments
        CommandLine = $commandLine
        Query = $Query
        SearchPath = $SearchPath
        ContentEnabled = [bool]$AllowContent
        Columns = $Columns
        Format = $Format
    }
    return
}

$versionOutput = @(& $esExecutable -version)
$versionExitCode = $LASTEXITCODE
$versionText = ($versionOutput -join '').Trim()
if ($versionExitCode -ne 0 -or $versionText -notmatch '^\d+\.\d+\.\d+\.\d+$') {
    throw "Could not determine the ES version (exit $versionExitCode)."
}
if ([version]$versionText -lt [version]'1.1.0.37') {
    throw "ES $versionText is too old for the explicit argument mode; use ES 1.1.0.37 or later."
}

$startInfo = [System.Diagnostics.ProcessStartInfo]::new()
$startInfo.FileName = $esExecutable
$startInfo.Arguments = $commandLine
$startInfo.UseShellExecute = $false
$startInfo.CreateNoWindow = $true
$startInfo.RedirectStandardOutput = $true
$startInfo.RedirectStandardError = $true
$startInfo.StandardOutputEncoding = [System.Text.UTF8Encoding]::new($false)
$startInfo.StandardErrorEncoding = [System.Text.UTF8Encoding]::new($false)
$esProcess = [System.Diagnostics.Process]::new()
$esProcess.StartInfo = $startInfo
try {
    if (-not $esProcess.Start()) { throw 'Could not start es.exe.' }
    $stdoutTask = $esProcess.StandardOutput.ReadToEndAsync()
    $stderrTask = $esProcess.StandardError.ReadToEndAsync()
    $esProcess.WaitForExit()
    $stdoutText = $stdoutTask.GetAwaiter().GetResult()
    $stderrText = $stderrTask.GetAwaiter().GetResult()
    $esExitCode = $esProcess.ExitCode
} finally {
    $esProcess.Dispose()
}
if ($esExitCode -notin @(0, 9)) {
    $hint = switch ($esExitCode) {
        4 { 'Check switch values and quoting.' }
        6 { 'Check switch support and ES version.' }
        7 { 'Everything IPC query/reply failed.' }
        8 { 'Everything client IPC was not found; check the running client, instance name and execution environment.' }
        default { 'See the official ES exit-code documentation.' }
    }
    throw "ES failed with exit code ${esExitCode}: $hint $($stderrText.Trim())"
}

$paths = @()
if ($isPathOutput) {
    $paths = @($stdoutText -split '\r?\n' | Where-Object { $_.Length -gt 0 })
}
[pscustomobject]@{
    Query = $Query
    SearchPath = $SearchPath
    Instance = $Instance
    EsVersion = $versionText
    EsExitCode = $esExitCode
    MaxResults = $MaxResults
    Offset = $Offset
    Columns = $Columns
    Format = $Format
    ResultCount = if ($isPathOutput) { $paths.Count } else { $null }
    ReachedLimit = if ($isPathOutput) { $paths.Count -ge $MaxResults } else { $null }
    Paths = [string[]]$paths
    Output = if ($isPathOutput) { $null } else { $stdoutText }
}
