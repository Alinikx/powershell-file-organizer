Describe 'PowerShell File Organizer' {
    BeforeAll {
        $script:organizer = Join-Path (Split-Path -Parent $PSScriptRoot) 'Organizza-Download.ps1'
        function New-Fixture {
            $p = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
            New-Item -ItemType Directory -Path $p | Out-Null
            return $p
        }
        function Write-Fixture($Root,$Name,$Content) {
            [IO.File]::WriteAllText((Join-Path $Root $Name),$Content)
        }
        function Assert-True($Condition,$Message) {
            if (-not $Condition) { throw $Message }
        }
        function Get-Events($Root) {
            @(Get-Content -LiteralPath (Join-Path $Root '_organize-log.txt') | ForEach-Object { $_ | ConvertFrom-Json })
        }
    }

    It 'dry-run has no filesystem side effects' {
        $root = New-Fixture
        Write-Fixture $root 'a.pdf' 'test'
        & $organizer -DownloadPath $root -DryRun
        Assert-True (Test-Path -LiteralPath (Join-Path $root 'a.pdf')) 'Original missing.'
        Assert-True (@(Get-ChildItem -LiteralPath $root -Force).Count -eq 1) 'Dry run created files or folders.'
    }

    It 'keeps existing folders untouched and creates a numbered category' {
        $root = New-Fixture
        New-Item -ItemType Directory -Path (Join-Path $root 'Foto') | Out-Null
        Write-Fixture (Join-Path $root 'Foto') 'existing.jpg' 'old'
        Write-Fixture $root 'new.jpg' 'new'
        Write-Fixture $root 'desktop.ini' 'system'
        Write-Fixture $root '~$temp.doc' 'lock'
        & $organizer -DownloadPath $root -Yes -NoOpen
        Assert-True (Test-Path -LiteralPath (Join-Path $root 'Foto (2)\new.jpg')) 'Numbered folder missing.'
        Assert-True ((Get-Content -LiteralPath (Join-Path $root 'Foto\existing.jpg') -Raw) -eq 'old') 'Existing file changed.'
        Assert-True (Test-Path -LiteralPath (Join-Path $root 'desktop.ini')) 'System file moved.'
        Assert-True (Test-Path -LiteralPath (Join-Path $root '~$temp.doc')) 'Lock file moved.'
    }

    It 'does not detect duplicates unless explicitly requested' {
        $root = New-Fixture
        Write-Fixture $root 'a.pdf' 'same'
        Write-Fixture $root 'a (1).pdf' 'same'
        & $organizer -DownloadPath $root -Yes -NoOpen
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $root 'Duplicati'))) 'Duplicate directory created without permission.'
        Assert-True (Test-Path -LiteralPath (Join-Path $root 'PDF\a (1).pdf')) 'Copy missing from normal category.'
        $start = @(Get-Events $root | Where-Object event -eq 'start')[0]
        Assert-True (-not $start.duplicatesVerified) 'Unexpected verification.'
    }

    It 'identifies same-content copies but not equal-size differing files' {
        $root = New-Fixture
        Write-Fixture $root 'a.pdf' 'same'
        Write-Fixture $root 'a (1).pdf' 'same'
        Write-Fixture $root 'b.pdf' 'diff'
        & $organizer -DownloadPath $root -FindDuplicates -Yes -NoOpen
        Assert-True (Test-Path -LiteralPath (Join-Path $root 'PDF\a.pdf')) 'Unsuffixed original not kept.'
        Assert-True (Test-Path -LiteralPath (Join-Path $root 'Duplicati\a (1).pdf')) 'Exact copy not categorized.'
        Assert-True (Test-Path -LiteralPath (Join-Path $root 'PDF\b.pdf')) 'Different same-size file miscategorized.'
    }

    It 'honors category overrides and excludes the configuration file' {
        $root = New-Fixture
        Write-Fixture $root 'settings.json' '{"categories":{"CAD":["stp"],"Images":["png"]}}'
        Write-Fixture $root 'part.stp' 'model'
        Write-Fixture $root 'picture.png' 'image'
        & $organizer -DownloadPath $root -ConfigPath (Join-Path $root 'settings.json') -Yes -NoOpen
        Assert-True (Test-Path -LiteralPath (Join-Path $root 'CAD\part.stp')) 'Custom category missing.'
        Assert-True (Test-Path -LiteralPath (Join-Path $root 'Images\picture.png')) 'Default override not applied.'
        Assert-True (Test-Path -LiteralPath (Join-Path $root 'settings.json')) 'Configuration moved.'
    }

    It 'generates an anonymized report and prevents overwriting a previous log' {
        $root = New-Fixture
        Write-Fixture $root 'private_name_92372.pdf' 'secret'
        & $organizer -DownloadPath $root -Yes -NoOpen
        $html = Get-Content -LiteralPath (Join-Path $root 'Download-organizzati.html') -Raw -Encoding UTF8
        Assert-True (-not $html.Contains('private_name_92372')) 'Report leaked filename.'
        Assert-True (-not $html.Contains($root)) 'Report leaked path.'
        $previous = Get-Content -LiteralPath (Join-Path $root '_organize-log.txt') -Raw
        $blocked = $false
        try { & $organizer -DownloadPath $root -Yes -NoOpen } catch { $blocked = $true }
        Assert-True $blocked 'Second run not blocked.'
        Assert-True ((Get-Content -LiteralPath (Join-Path $root '_organize-log.txt') -Raw) -eq $previous) 'Previous log changed.'
    }

    It 'undo restores original files and retains logs and directories' {
        $root = New-Fixture
        Write-Fixture $root 'a.pdf' 'content'
        & $organizer -DownloadPath $root -Yes -NoOpen
        $log = Join-Path $root '_organize-log.txt'
        & $organizer -Undo -LogPath $log -DryRun
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $root 'a.pdf'))) 'Undo dry-run moved a file.'
        & $organizer -Undo -LogPath $log -Yes
        Assert-True ((Get-Content -LiteralPath (Join-Path $root 'a.pdf') -Raw) -eq 'content') 'Original not restored.'
        Assert-True (Test-Path -LiteralPath $log) 'Original log removed.'
        Assert-True (Test-Path -LiteralPath (Join-Path $root '_organize-undo-log.txt')) 'Undo log missing.'
        Assert-True (Test-Path -LiteralPath (Join-Path $root 'PDF')) 'Directory removed.'
    }

    It 'undo skips occupied original paths and files with changed metadata' {
        $root = New-Fixture
        Write-Fixture $root 'a.pdf' 'first'
        Write-Fixture $root 'b.pdf' 'second'
        & $organizer -DownloadPath $root -Yes -NoOpen
        Write-Fixture $root 'a.pdf' 'do not overwrite'
        Write-Fixture (Join-Path $root 'PDF') 'b.pdf' 'edited data longer'
        & $organizer -Undo -LogPath (Join-Path $root '_organize-log.txt') -Yes
        Assert-True ((Get-Content -LiteralPath (Join-Path $root 'a.pdf') -Raw) -eq 'do not overwrite') 'Occupied original overwritten.'
        Assert-True (Test-Path -LiteralPath (Join-Path $root 'PDF\a.pdf')) 'Copy removed despite conflict.'
        Assert-True (Test-Path -LiteralPath (Join-Path $root 'PDF\b.pdf')) 'Changed file moved.'
    }

    It 'rejects invalid custom category paths before writing anything' {
        $root = New-Fixture
        Write-Fixture $root 'settings.json' '{"categories":{"..\\escape":["pdf"]}}'
        Write-Fixture $root 'a.pdf' 'content'
        $blocked = $false
        try { & $organizer -DownloadPath $root -ConfigPath (Join-Path $root 'settings.json') -Yes -NoOpen } catch { $blocked = $true }
        Assert-True $blocked 'Invalid category accepted.'
        Assert-True (Test-Path -LiteralPath (Join-Path $root 'a.pdf')) 'File moved.'
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $root '_organize-log.txt'))) 'Log created despite invalid config.'
    }

    It 'generates the embedded report without an external template' {
        $app = New-Fixture
        $root = New-Fixture
        $standalone = Join-Path $app 'Organizza-Download.ps1'
        Copy-Item -LiteralPath $organizer -Destination $standalone
        Write-Fixture $root 'standalone-private.pdf' 'test'
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $app 'report-template.html'))) 'Fixture unexpectedly contains an external template.'
        & $standalone -DownloadPath $root -Yes -NoOpen
        $page = Join-Path $root 'Download-organizzati.html'
        Assert-True (Test-Path -LiteralPath $page) 'Embedded report missing.'
        $html = Get-Content -LiteralPath $page -Raw -Encoding UTF8
        Assert-True (-not $html.Contains('standalone-private.pdf')) 'Report leaked filename.'
        Assert-True (-not $html.Contains('__DATA__')) 'Report placeholder not replaced.'
        $start = @(Get-Events $root | Where-Object event -eq 'start')[0]
        Assert-True ($start.version -eq '3.0.0') 'Journal version mismatch.'
    }

    It 'rejects the directory containing the running script' {
        $app = New-Fixture
        $standalone = Join-Path $app 'Organizza-Download.ps1'
        Copy-Item -LiteralPath $organizer -Destination $standalone
        Write-Fixture $app 'keep.pdf' 'keep'
        $blocked = $false
        try { & $standalone -DownloadPath $app -Yes -NoOpen } catch { $blocked = $true }
        Assert-True $blocked 'Application directory not protected.'
        Assert-True (Test-Path -LiteralPath (Join-Path $app 'keep.pdf')) 'Fixture file moved.'
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $app '_organize-log.txt'))) 'Unexpected journal.'
    }
}
