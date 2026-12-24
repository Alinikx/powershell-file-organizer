# Verify the portable executable without touching any personal file.
[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$ExecutablePath)
$ErrorActionPreference = 'Stop'
$sourceExe = (Get-Item -LiteralPath $ExecutablePath).FullName
$fixture = Join-Path ([IO.Path]::GetTempPath()) ('PFO-Smoke-' + [guid]::NewGuid().ToString('N'))
$bin = Join-Path $fixture 'bin'
$target = Join-Path $fixture 'test data'
New-Item -ItemType Directory -Path $fixture | Out-Null
New-Item -ItemType Directory -Path $bin | Out-Null
New-Item -ItemType Directory -Path $target | Out-Null
$exe = Join-Path $bin 'PowerShellFileOrganizer.exe'
Copy-Item -LiteralPath $sourceExe -Destination $exe

function Assert-True($Condition,[string]$Message) {
    if (-not $Condition) { throw "Executable smoke test failed: $Message" }
}
function Invoke-Checked([string[]]$Arguments) {
    & $exe @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Executable returned exit code $LASTEXITCODE." }
}

[IO.File]::WriteAllText((Join-Path $target 'fixture.pdf'),'same')
[IO.File]::WriteAllText((Join-Path $target 'fixture (1).pdf'),'same')
[IO.File]::WriteAllText((Join-Path $target 'other.png'),'different')
$log = Join-Path $target '_organize-log.txt'
$page = Join-Path $target 'Download-organizzati.html'
Push-Location $target
try {
    Invoke-Checked @('-DownloadPath',$target,'-DryRun','-FindDuplicates','-NoOpen')
    Assert-True (@(Get-ChildItem -LiteralPath $target -Force).Count -eq 3) 'Dry run changed the target.'
    Invoke-Checked @('-DownloadPath',$target,'-FindDuplicates','-Yes','-NoOpen')
    Assert-True (Test-Path -LiteralPath (Join-Path $target 'PDF\fixture.pdf')) 'Original not in PDF category.'
    Assert-True (Test-Path -LiteralPath (Join-Path $target 'Duplicati\fixture (1).pdf')) 'Copy not in duplicates category.'
    Assert-True (Test-Path -LiteralPath (Join-Path $target 'Foto\other.png')) 'Photo not categorized.'
    Assert-True (Test-Path -LiteralPath $log) 'Journal missing.'
    Assert-True (Test-Path -LiteralPath $page) 'Embedded HTML report missing.'
    $report = [IO.File]::ReadAllText($page,[Text.Encoding]::UTF8)
    Assert-True (-not $report.Contains('fixture.pdf')) 'Report exposed a filename.'
    Assert-True (-not $report.Contains('__DATA__')) 'Report placeholder not replaced.'
    $events = @(Get-Content -LiteralPath $log -Encoding UTF8 | ForEach-Object { $_ | ConvertFrom-Json })
    $start = @($events | Where-Object event -eq 'start')
    Assert-True ($start.Count -eq 1 -and $start[0].version -eq '2.2.0') 'Journal version is incorrect.'
    Assert-True (@($events | Where-Object event -eq 'moved').Count -eq 3) 'Unexpected move count.'
    Invoke-Checked @('-Undo','-LogPath',$log,'-Yes','-NoOpen')
    foreach ($name in @('fixture.pdf','fixture (1).pdf','other.png')) {
        Assert-True (Test-Path -LiteralPath (Join-Path $target $name)) "Undo did not restore $name."
    }
    Assert-True (Test-Path -LiteralPath $log) 'Undo removed the original journal.'
} finally { Pop-Location }

Write-Host "Executable smoke test passed. Synthetic fixture retained at: $fixture"
