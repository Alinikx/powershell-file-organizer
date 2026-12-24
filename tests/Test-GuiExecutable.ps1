# Test a portable copy of the GUI executable, without displaying the UI.
[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$ExecutablePath)
$ErrorActionPreference='Stop'
$root=Join-Path ([IO.Path]::GetTempPath()) ('PFO-GUI-Smoke-'+[guid]::NewGuid().ToString('N'))
$null=New-Item -ItemType Directory -Path $root
$exe=Join-Path $root 'PowerShellFileOrganizer.exe'
Copy-Item -LiteralPath $ExecutablePath -Destination $exe
$result=Join-Path $root 'result.json'
$p=Start-Process -FilePath $exe -ArgumentList @('-SelfTest','-SelfTestResult',('"{0}"' -f $result)) -PassThru
try {
    if (-not $p.WaitForExit(180000)) { $p.Kill(); throw 'GUI smoke test timed out.' }
    if (-not (Test-Path -LiteralPath $result -PathType Leaf)) { throw "GUI smoke test result missing. Exit: $($p.ExitCode)" }
    $r=Get-Content -LiteralPath $result -Raw -Encoding UTF8 | ConvertFrom-Json
    if (-not $r.ok -or $p.ExitCode -ne 0) { throw "GUI smoke test failed: $($r.error)" }
    Write-Host "GUI smoke test passed: $($r.checks) checks. Synthetic fixture retained."
} finally { $p.Dispose() }
