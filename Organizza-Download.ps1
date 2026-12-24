# PowerShell File Organizer 2.0.0
# Organize loose files only. No deletion or overwriting.
# Content is read only when -FindDuplicates is explicitly requested.
[CmdletBinding(DefaultParameterSetName='Organize')]
param(
    [Parameter(ParameterSetName='Organize')][string]$DownloadPath = (Join-Path $env:USERPROFILE 'Downloads'),
    [Parameter(ParameterSetName='Organize')][string]$ConfigPath,
    [Parameter(ParameterSetName='Organize')][switch]$FindDuplicates,
    [Parameter(ParameterSetName='Undo',Mandatory=$true)][switch]$Undo,
    [Parameter(ParameterSetName='Undo',Mandatory=$true)][string]$LogPath,
    [Parameter(ParameterSetName='Undo')][switch]$AllowLegacyUndo,
    [switch]$DryRun,
    [switch]$Yes,
    [switch]$NoOpen
)
$ErrorActionPreference = 'Stop'
$dupCategory = 'Duplicati'
$otherCategory = 'Altro'
$logName = '_organize-log.txt'
$reportName = 'Download-organizzati.html'

function Resolve-Root([string]$Path) {
    $item = Get-Item -LiteralPath $Path -Force
    if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Root must be a real directory, not a link.'
    }
    $full = [IO.Path]::GetFullPath($item.FullName)
    $base = [IO.Path]::GetPathRoot($full)
    if ($full.TrimEnd('\') -eq $base.TrimEnd('\')) { throw 'Drive roots are not supported.' }
    return $full.TrimEnd('\')
}
function Full([string]$Path) { return [IO.Path]::GetFullPath($Path) }
function Is-DirectChild([string]$Path,[string]$Parent) {
    return ([IO.Path]::GetDirectoryName((Full $Path)) -eq $Parent)
}
function Is-RealFile($Item) {
    return (-not $Item.PSIsContainer -and -not ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint))
}
function Get-FreePath([string]$Folder,[string]$Name,[switch]$Directory) {
    $candidate = Join-Path $Folder $Name
    if ($Directory) { $stem = $Name; $ext = '' }
    else { $stem = [IO.Path]::GetFileNameWithoutExtension($Name); $ext = [IO.Path]::GetExtension($Name) }
    $n = 2
    while (Test-Path -LiteralPath $candidate) {
        $candidate = Join-Path $Folder ('{0} ({1}){2}' -f $stem,$n,$ext)
        $n++
    }
    return $candidate
}
function Open-NewLog([string]$Path) {
    $stream = [IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read)
    try { return (New-Object IO.StreamWriter($stream,(New-Object Text.UTF8Encoding($false)))) }
    catch { $stream.Dispose(); throw }
}
function Write-Record($Writer,$Entry) {
    $Writer.WriteLine(($Entry | ConvertTo-Json -Compress -Depth 8))
    $Writer.Flush()
    $Writer.BaseStream.Flush($true)
}
function Read-Records([string]$Path) {
    return @(Get-Content -LiteralPath $Path -Encoding UTF8 | Where-Object { $_.Trim() } | ForEach-Object { $_ | ConvertFrom-Json })
}
function New-TextFile([string]$Path,[string]$Content) {
    $s = [IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read)
    try { $bytes = [Text.Encoding]::UTF8.GetBytes($Content); $s.Write($bytes,0,$bytes.Length) }
    finally { $s.Dispose() }
}
function Confirm-Action([string]$Prompt) {
    if ($Yes) { return $true }
    return ((Read-Host $Prompt) -ceq 'VIA')
}
function Test-Snapshot($File,$Entry) {
    return ($File.Length -eq [long]$Entry.length -and $File.LastWriteTimeUtc.Ticks.ToString() -eq [string]$Entry.writeTicks)
}
function Assert-Category([string]$Name) {
    if ([string]::IsNullOrWhiteSpace($Name) -or $Name -match '[<>:"/\\|?*\x00-\x1f]' -or
        $Name -match '[. ]$' -or $Name -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\.|$)' -or
        $Name -eq $dupCategory -or $Name -eq $otherCategory) { throw ('Invalid or reserved category: ' + $Name) }
}
function Invoke-Undo {
    $log = Get-Item -LiteralPath $LogPath -Force
    if (-not (Is-RealFile $log)) { throw 'Log must be a real file.' }
    $root = Resolve-Root $log.DirectoryName
    $events = @(Read-Records $log.FullName)
    $start = @($events | Where-Object event -eq 'start')
    if ($start.Count -ne 1 -or (Full $start[0].root) -ne $root) { throw 'Log does not belong to this directory.' }
    $folders = @{}
    foreach ($f in @($events | Where-Object event -eq 'folder_created')) {
        if (-not (Is-DirectChild $f.path $root)) { throw 'Unsafe directory in log.' }
        $folders[(Full $f.path)] = $true
    }
    $entries = @($events | Where-Object event -eq 'moved')
    [array]::Reverse($entries)
    $plan = @()
    $conflicts = 0
    foreach ($e in $entries) {
        $original = Full $e.from; $current = Full $e.to
        $parent = [IO.Path]::GetDirectoryName($current)
        if (-not (Is-DirectChild $original $root) -or -not $folders.ContainsKey($parent)) { throw 'Unsafe move entry in log.' }
        if (Test-Path -LiteralPath $original) { Write-Warning ('Original path occupied: ' + $original); $conflicts++; continue }
        if (-not (Test-Path -LiteralPath $current -PathType Leaf)) { Write-Warning ('Moved file missing: ' + $current); $conflicts++; continue }
        $dir = Get-Item -LiteralPath $parent -Force
        $file = Get-Item -LiteralPath $current -Force
        if (($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) -or -not (Is-RealFile $file)) { Write-Warning 'Link skipped.'; $conflicts++; continue }
        $hasSnapshot = ($null -ne $e.length -and $null -ne $e.writeTicks)
        if (-not $hasSnapshot -and -not $AllowLegacyUndo) { Write-Warning 'Legacy entry without metadata. Use -AllowLegacyUndo only after checking paths.'; $conflicts++; continue }
        if ($hasSnapshot -and -not (Test-Snapshot $file $e)) { Write-Warning ('File metadata changed: ' + $current); $conflicts++; continue }
        $plan += $e
    }
    Write-Host ('Undo plan: {0} restorable, {1} skipped. Only logged completed moves are restored.' -f $plan.Count,$conflicts)
    if ($DryRun -or $plan.Count -eq 0) { return }
    if (-not (Confirm-Action 'Type VIA to restore')) { Write-Host 'Cancelled. No changes.'; return }
    $undoLog = Get-FreePath $root '_organize-undo-log.txt'
    $w = Open-NewLog $undoLog
    $restored = 0; $failed = 0
    try {
        Write-Record $w @{event='undo_start';root=$root;sourceLog=$log.FullName;date=(Get-Date -Format o)}
        foreach ($e in $plan) {
            $from = Full $e.to; $to = Full $e.from
            Write-Record $w @{event='undo_planned';from=$from;to=$to}
            try {
                $dir = Get-Item -LiteralPath ([IO.Path]::GetDirectoryName($from)) -Force
                $file = Get-Item -LiteralPath $from -Force
                if (($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) -or -not (Is-RealFile $file)) { throw 'Unsafe source.' }
                if ($null -ne $e.length -and $null -ne $e.writeTicks -and -not (Test-Snapshot $file $e)) { throw 'File metadata changed.' }
                [IO.File]::Move($from,$to)
            } catch {
                $failed++; Write-Record $w @{event='undo_failed';from=$from;to=$to;error=$_.Exception.Message}; continue
            }
            $restored++; Write-Record $w @{event='restored';from=$from;to=$to}
        }
        Write-Record $w @{event='undo_finish';restored=$restored;failed=$failed;skipped=$conflicts}
    } finally { $w.Dispose() }
    Write-Host ('Restored: {0}; failed: {1}; skipped: {2}. Folders and logs retained.' -f $restored,$failed,$conflicts)
    Write-Host ('Undo log: ' + $undoLog)
}
if ($Undo) { Invoke-Undo; return }

# Select a folder if no path was provided
if (-not $PSBoundParameters.ContainsKey('DownloadPath')) {

    Add-Type -AssemblyName System.Windows.Forms

    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog

    $dialog.Description = "Seleziona la cartella da organizzare"
    $dialog.SelectedPath = Join-Path $env:USERPROFILE "Downloads"
    $dialog.ShowNewFolderButton = $false

    try {
        $result = $dialog.ShowDialog()

        if ($result -ne [System.Windows.Forms.DialogResult]::OK) {
            Write-Host "Operazione annullata."
            return
        }

        $DownloadPath = $dialog.SelectedPath
    }
    finally {
        $dialog.Dispose()
    }
}

$root = Resolve-Root $DownloadPath

# Protect the application directory
if ($root -eq $PSScriptRoot.TrimEnd('\')) {
    throw "Non puoi organizzare la cartella contenente il programma."
}
$logPath = Join-Path $root $logName
if (-not $DryRun -and (Test-Path -LiteralPath $logPath)) { throw 'A log already exists. Archive it outside this directory before a new run.' }

$types = [ordered]@{
    'Foto' = 'png jpg jpeg heic webp gif svg'
    'Video' = 'mp4 mov webm'
    'PDF' = 'pdf'
    'Documenti' = 'docx doc pages txt md rtf'
    'Fogli di calcolo' = 'xlsx xls csv numbers'
    'Presentazioni' = 'pptx key'
    'Audio' = 'mp3 m4a wav'
    'Archivi' = 'zip rar'
    'App e programmi di installazione' = 'dmg pkg exe'
    'Codice e dati' = 'html json srt vtt'
}
$lookup = @{}
foreach ($key in $types.Keys) { foreach ($ext in ($types[$key] -split ' ')) { $lookup[$ext] = $key } }
$configFile = $null
if ($ConfigPath) {
    $cfg = Get-Item -LiteralPath $ConfigPath -Force
    if (-not (Is-RealFile $cfg)) { throw 'Configuration must be a real file.' }
    $configFile = $cfg.FullName
    $config = Get-Content -LiteralPath $configFile -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($null -eq $config.categories) { throw 'Configuration must contain categories.' }
    # Custom categories override default extension assignments; duplicates are rejected.
    $custom = @{}
    foreach ($p in $config.categories.PSObject.Properties) {
        Assert-Category $p.Name
        if ($p.Value -isnot [array] -or $p.Value.Count -eq 0) { throw 'Category values must be nonempty extension arrays.' }
        foreach ($value in $p.Value) {
            if ($value -isnot [string] -or $value -notmatch '^\.?[a-zA-Z0-9][a-zA-Z0-9_-]*$') { throw 'Invalid extension.' }
            $ext = $value.TrimStart('.').ToLowerInvariant()
            if ($custom.ContainsKey($ext)) { throw ('Duplicate configuration extension: ' + $ext) }
            $custom[$ext] = $p.Name
        }
    }
    foreach ($ext in $custom.Keys) { $lookup[$ext] = $custom[$ext] }
}
$scriptFile = $PSCommandPath
$reportTemplate = Join-Path $PSScriptRoot 'report-template.html'
$all = @(Get-ChildItem -LiteralPath $root -File -Force)
$skipped = @($all | Where-Object {
    $_.Name -eq 'desktop.ini' -or $_.Name -like '~$*' -or $_.Name -like '_organize-log*.txt' -or
    $_.Name -like '_organize-undo-log*.txt' -or $_.Name -like 'Download-organizzati*.html' -or
    $_.FullName -eq $scriptFile -or $_.FullName -eq $configFile -or $_.FullName -eq $reportTemplate -or
    ($_.Attributes -band [IO.FileAttributes]::ReparsePoint)
})
$files = @($all | Where-Object { $_.FullName -notin @($skipped | ForEach-Object FullName) })
$dups = @{}
$hashErrors = 0
if ($FindDuplicates) {
    # Only equal-length groups can contain exact duplicates.
    foreach ($g in @($files | Group-Object Length | Where-Object Count -gt 1)) {
        $hashes = @()
        foreach ($f in $g.Group) {
            try {
                $before = Get-Item -LiteralPath $f.FullName -Force
                if (-not (Is-RealFile $before) -or $before.Length -ne $f.Length -or $before.LastWriteTimeUtc.Ticks -ne $f.LastWriteTimeUtc.Ticks) { throw 'File changed before hashing.' }
                $hash = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash
                $after = Get-Item -LiteralPath $f.FullName -Force
                if ($after.Length -ne $before.Length -or $after.LastWriteTimeUtc.Ticks -ne $before.LastWriteTimeUtc.Ticks) { throw 'File changed during hashing.' }
                $hashes += [pscustomobject]@{File=$f;Hash=$hash}
            } catch { $hashErrors++; Write-Warning ('Hash unavailable: ' + $f.Name) }
        }
        foreach ($same in @($hashes | Group-Object Hash | Where-Object Count -gt 1)) {
            # Prefer unsuffixed names, then the oldest creation time, then name.
            $ordered = @($same.Group | Sort-Object @{Expression={if ($_.File.BaseName -match '\s*\(\d+\)$') {1} else {0}}},@{Expression={$_.File.CreationTimeUtc}},@{Expression={$_.File.Name}})
            $original = $ordered[0].File.FullName
            foreach ($copy in @($ordered | Select-Object -Skip 1)) { $dups[$copy.File.FullName] = $original }
        }
    }
}
$plan = @($files | ForEach-Object {
    $ext = $_.Extension.TrimStart('.').ToLowerInvariant()
    $category = $otherCategory
    if ($lookup.ContainsKey($ext)) { $category = $lookup[$ext] }
    $original = $null
    if ($dups.ContainsKey($_.FullName)) { $category = $dupCategory; $original = $dups[$_.FullName] }
    [pscustomobject]@{File=$_;Category=$category;Original=$original}
})
Write-Host ('Found: {0}; to organize: {1}; excluded: {2}' -f $all.Count,$plan.Count,$skipped.Count)
$plan | Group-Object Category | Sort-Object Name | Format-Table Name,Count -AutoSize
if ($FindDuplicates) { Write-Host ('SHA256 duplicate copies: {0}; hash failures: {1}' -f $dups.Count,$hashErrors) }
else { Write-Host 'Duplicates not verified (no content read).' }
if ($DryRun) { Write-Host 'Dry run. No files, folders, logs or reports created.'; return }
if ($plan.Count -eq 0) { Write-Host 'No files to organize.'; return }
if (-not (Test-Path -LiteralPath $reportTemplate -PathType Leaf)) { throw 'Missing report-template.html. Keep all repository files together.' }
if (-not (Confirm-Action 'Type VIA to confirm')) { Write-Host 'Cancelled. No changes.'; return }

$w = Open-NewLog $logPath
$destinations = @{}
$completed = @{}
# File moves are journaled before and after the operation.
try {
    Write-Record $w @{event='start';version='2.0.0';root=$root;date=(Get-Date -Format o);duplicatesVerified=[bool]$FindDuplicates;duplicateCopies=$dups.Count;hashErrors=$hashErrors;excluded=$skipped.Count}
    foreach ($group in @($plan | Group-Object Category | Sort-Object Name)) {
        $category = $group.Name
        $folder = Get-FreePath $root $category -Directory
        if (-not (Is-DirectChild $folder $root)) { throw 'Unsafe destination directory.' }
        Write-Record $w @{event='folder_planned';category=$category;path=$folder}
        # New-Item without -Force fails if another process created this folder.
        New-Item -Path $folder -ItemType Directory -ErrorAction Stop | Out-Null
        Write-Record $w @{event='folder_created';category=$category;path=$folder}
        $destinations[$category] = $folder
    }
    # Originals and non-duplicates move before copies.
    foreach ($item in @($plan | Sort-Object @{Expression={if ($_.Category -eq $dupCategory) {1} else {0}}})) {
        $source = $item.File.FullName; $category = $item.Category; $folder = $destinations[$category]
        if (-not (Is-DirectChild $source $root)) { throw 'Unsafe source.' }
        $dest = Get-FreePath $folder $item.File.Name
        $snapshot = @{length=$item.File.Length;writeTicks=$item.File.LastWriteTimeUtc.Ticks.ToString()}
        Write-Record $w @{event='move_planned';category=$category;from=$source;to=$dest;length=$snapshot.length;writeTicks=$snapshot.writeTicks;duplicateOf=$item.Original}
        try {
            # Recheck source metadata and destination directory immediately before moving.
            $dir = Get-Item -LiteralPath $folder -Force
            $file = Get-Item -LiteralPath $source -Force
            if (-not $dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) -or -not (Is-RealFile $file) -or -not (Test-Snapshot $file $snapshot)) { throw 'Source changed or unsafe path.' }
            if ($item.Original -and -not $completed.ContainsKey($item.Original)) { throw 'Original was not moved successfully; copy left in place.' }
            [IO.File]::Move($source,$dest) # Never overwrites an existing file.
        } catch { Write-Record $w @{event='move_failed';category=$category;from=$source;to=$dest;error=$_.Exception.Message}; continue }
        Write-Record $w @{event='moved';category=$category;from=$source;to=$dest;length=$snapshot.length;writeTicks=$snapshot.writeTicks;duplicateOf=$item.Original}
        $completed[$source] = $dest
    }
    Write-Record $w @{event='finish';date=(Get-Date -Format o)}
} finally { $w.Dispose() }

# Read only the generated log; the HTML never receives filenames or paths.
$events = @(Read-Records $logPath)
$moved = @($events | Where-Object event -eq 'moved')
$created = @($events | Where-Object event -eq 'folder_created')
$failed = @($events | Where-Object event -eq 'move_failed')
$categories = @($created | ForEach-Object {
    $cat = $_.category
    [pscustomobject]@{name=$cat;count=@($moved | Where-Object category -eq $cat).Count}
})
$dupCount = $null
if ($FindDuplicates) { $dupCount = @($moved | Where-Object category -eq $dupCategory).Count }
$data = [ordered]@{total=$moved.Count;folders=$created.Count;photos=@($moved | Where-Object category -eq 'Foto').Count;videos=@($moved | Where-Object category -eq 'Video').Count;duplicates=$dupCount;duplicatesFound=($(if ($FindDuplicates) {$dups.Count} else {$null}));hashErrors=$hashErrors;failed=$failed.Count;excluded=$skipped.Count;categories=$categories}
$json = ConvertTo-Json -InputObject $data -Depth 5 -Compress
# Escape HTML parser-sensitive characters in custom category labels.
$json = $json.Replace('<','\u003c').Replace('>','\u003e').Replace('&','\u0026')
$html = (Get-Content -LiteralPath $reportTemplate -Raw -Encoding UTF8).Replace('__DATA__',$json)
$page = Get-FreePath $root $reportName
New-TextFile $page $html
Write-Host ('Moved: {0}; folders: {1}; failures: {2}; excluded: {3}.' -f $moved.Count,$created.Count,$failed.Count,$skipped.Count)
Write-Host ('Log: ' + $logPath)
Write-Host ('Animation: ' + $page)
if (-not $NoOpen -and -not $Yes) { Start-Process -FilePath $page }

