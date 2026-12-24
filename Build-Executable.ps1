# Build the Windows x64 portable console executable with PS2EXE.
[CmdletBinding()]
param(
    [string]$OutputDirectory = (Join-Path $PSScriptRoot 'dist'),
    [switch]$SyncTemplate
)
$ErrorActionPreference = 'Stop'
if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) {
    throw 'Build-Executable.ps1 must be run on Windows.'
}

$version = '2.2.0'
$compilerVersion = [version]'1.0.18'
$source = Join-Path $PSScriptRoot 'Organizza-Download.ps1'
$templatePath = Join-Path $PSScriptRoot 'report-template.html'
$iconPath = Join-Path $PSScriptRoot 'assets\organizer.ico'
$smokeTest = Join-Path $PSScriptRoot 'tests\Test-Executable.ps1'

# Canonicalize line endings so Git checkout settings do not affect the payload.
$template = [IO.File]::ReadAllText($templatePath, [Text.Encoding]::UTF8).Replace("`r`n", "`n")
if ([regex]::Matches($template,'__DATA__').Count -ne 1) { throw 'Report template must contain exactly one __DATA__ placeholder.' }
$payload = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($template))
$sourceText = [IO.File]::ReadAllText($source, [Text.Encoding]::UTF8)
# Use a single-quoted pattern to avoid interpolation of the PowerShell variable.
$match = [regex]::Match($sourceText, '(?m)^\$embeddedReportBase64 = ''([A-Za-z0-9+/=]+)''\r?$')
if (-not $match.Success) { throw 'Embedded report marker not found in source.' }
if ($match.Groups[1].Value -cne $payload) {
    if (-not $SyncTemplate) { throw 'Embedded report differs from report-template.html. Re-run with -SyncTemplate after reviewing the template.' }
    $g = $match.Groups[1]
    $sourceText = $sourceText.Substring(0,$g.Index) + $payload + $sourceText.Substring($g.Index+$g.Length)
    [IO.File]::WriteAllText($source,$sourceText,(New-Object Text.UTF8Encoding($true)))
    Write-Host 'Embedded report synchronized.'
}

if (-not (Get-Module -ListAvailable -Name ps2exe | Where-Object Version -eq $compilerVersion)) {
    throw "Required PS2EXE version missing. Run: Install-Module ps2exe -RequiredVersion $compilerVersion -Scope CurrentUser"
}
Import-Module ps2exe -RequiredVersion $compilerVersion -ErrorAction Stop
if (-not (Test-Path -LiteralPath $iconPath -PathType Leaf)) { throw 'Application icon missing.' }
if (-not (Test-Path -LiteralPath $OutputDirectory)) { New-Item -ItemType Directory -Path $OutputDirectory | Out-Null }
$outputDir = (Get-Item -LiteralPath $OutputDirectory).FullName
$exe = Join-Path $outputDir 'PowerShellFileOrganizer.exe'
$checksum = Join-Path $outputDir 'PowerShellFileOrganizer.exe.sha256'
if ((Test-Path -LiteralPath $exe) -or (Test-Path -LiteralPath $checksum)) {
    throw 'Build output already exists. Choose a new -OutputDirectory; no existing output will be overwritten.'
}

# Console mode is intentional: it preserves the plan and the explicit VIA confirmation.
Invoke-ps2exe -inputFile $source -outputFile $exe -x64 -STA `
    -iconFile $iconPath -title 'PowerShell File Organizer' `
    -product 'PowerShell File Organizer' -description 'Portable Windows file organizer' `
    -version "$version.0" -copyright 'Copyright (c) 2026 Amedeo De Seta'

if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'PS2EXE did not produce an executable.' }
$stream = [IO.File]::OpenRead($exe)
try { if ($stream.ReadByte() -ne 77 -or $stream.ReadByte() -ne 90) { throw 'Build output is not a Windows MZ executable.' } }
finally { $stream.Dispose() }

# Smoke test runs against synthetic files only, with an isolated copy of the EXE.
& $smokeTest -ExecutablePath $exe

$sha = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLowerInvariant()
$checksumStream = [IO.File]::Open($checksum,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read)
try {
    $data = [Text.Encoding]::ASCII.GetBytes("$sha  PowerShellFileOrganizer.exe`n")
    $checksumStream.Write($data,0,$data.Length)
} finally { $checksumStream.Dispose() }

Write-Host "Build and smoke test complete: $exe"
Write-Host "SHA-256: $sha"
