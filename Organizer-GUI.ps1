# PowerShell File Organizer 3.0.0 - Windows desktop interface
[CmdletBinding()]
param([string]$DownloadPath,[switch]$SelfTest,[string]$SelfTestResult)
$ErrorActionPreference = 'Stop'
# Build replaces this marker; source mode uses the adjacent script.
$embeddedCoreBase64 = ''
if ($embeddedCoreBase64) {
    $script:Core = [scriptblock]::Create([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($embeddedCoreBase64)))
    $script:AppPath = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
} else {
    $script:Core = Join-Path $PSScriptRoot 'Organizza-Download.ps1'
    $script:AppPath = $PSCommandPath
}
function Invoke-Core([hashtable]$Options) {
    $Options.UiContext.ApplicationPath = $script:AppPath
    $invoke = $script:Core
    & $invoke @Options
}
# Headless test uses only generated fixtures, not the user's selected directory.
if ($SelfTest) {
    $r = @{ok=$false;error='';checks=0}
    try {
        if (-not $SelfTestResult) { throw 'SelfTestResult required.' }
        $test = Join-Path ([IO.Path]::GetTempPath()) ('PFO-GUI-'+[guid]::NewGuid().ToString('N'))
        $null = New-Item -ItemType Directory -Path $test
        foreach ($n in @('a.pdf','a (1).pdf','b.png')) {
            [IO.File]::WriteAllText((Join-Path $test $n),$(if ($n -eq 'b.png') {'photo'} else {'same'}))
        }
        $script:capture = @{}
        $ui = @{
            Plan={param($s,$rows) $script:capture.plan=$s}
            Progress={param($p,$c,$t) $script:capture.progress=$p}
            Result={param($r) $script:capture.result=$r}
            Message={param($m,$l)}
            Confirm={param($p) $false}
        }
        function Assert-Test($ok,$msg) {
            if (-not $ok) { throw $msg }
            $r.checks++
        }
        Invoke-Core @{DownloadPath=$test;FindDuplicates=$true;DryRun=$true;NoOpen=$true;UiContext=$ui}
        Assert-Test ($script:capture.plan.Planned -eq 3) 'Incorrect plan'
        Assert-Test ($script:capture.plan.Duplicates -eq 1) 'Incorrect duplicates'
        Assert-Test ($script:capture.result.Outcome -eq 'Preview') 'Preview result missing'
        Assert-Test (@(Get-ChildItem -LiteralPath $test -Force).Count -eq 3) 'Preview wrote files'
        Invoke-Core @{DownloadPath=$test;FindDuplicates=$true;NoOpen=$true;UiContext=$ui}
        Assert-Test ($script:capture.result.Outcome -eq 'Cancelled') 'Confirmation ignored'
        Assert-Test (@(Get-ChildItem -LiteralPath $test -Force).Count -eq 3) 'Cancellation wrote files'
        $ui.Confirm={param($p) $true}
        Invoke-Core @{DownloadPath=$test;FindDuplicates=$true;NoOpen=$true;UiContext=$ui}
        Assert-Test ($script:capture.result.Moved -eq 3) 'Move count wrong'
        Assert-Test ($script:capture.result.Duplicates -eq 1) 'Duplicate count wrong'
        $log=$script:capture.result.LogPath
        $report=$script:capture.result.ReportPath
        Assert-Test (Test-Path -LiteralPath $log) 'Journal missing'
        Assert-Test (Test-Path -LiteralPath $report) 'Report missing'
        Assert-Test (-not ([IO.File]::ReadAllText($report).Contains('a.pdf'))) 'Report exposes filename'
        Assert-Test ($script:capture.progress -eq 'Organization complete') 'Progress missing'
        Invoke-Core @{Undo=$true;LogPath=$log;DryRun=$true;NoOpen=$true;UiContext=$ui}
        Assert-Test ($script:capture.plan.Planned -eq 3) 'Undo preview wrong'
        Invoke-Core @{Undo=$true;LogPath=$log;NoOpen=$true;UiContext=$ui}
        Assert-Test ($script:capture.result.Restored -eq 3) 'Undo result wrong'
        Assert-Test (Test-Path -LiteralPath (Join-Path $test 'a.pdf')) 'Original not restored'
        Assert-Test (Test-Path -LiteralPath (Join-Path $test 'a (1).pdf')) 'Copy not restored'
        $r.ok=$true
    } catch { $r.error=$_.Exception.Message }
    if ($SelfTestResult) {
        $fs=[IO.File]::Open($SelfTestResult,[IO.FileMode]::CreateNew)
        try { $bytes=[Text.Encoding]::UTF8.GetBytes(($r|ConvertTo-Json -Compress)); $fs.Write($bytes,0,$bytes.Length) }
        finally { $fs.Dispose() }
    }
    if ($r.ok) { exit 0 } else { exit 1 }
}
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
function C($hex) { [Drawing.ColorTranslator]::FromHtml($hex) }
$script:form = New-Object Windows.Forms.Form
$form.Text='PowerShell File Organizer 3.0.0'
$form.StartPosition='CenterScreen'
$form.Size=New-Object Drawing.Size(1120,790)
$form.MinimumSize=New-Object Drawing.Size(950,680)
$form.BackColor=C '#F1F5F9'
$form.Font=New-Object Drawing.Font('Segoe UI',10)
$form.AllowDrop=$true
$script:busy=$false
$script:lastLog=''
$script:lastReport=''
$script:lastSummary=$null
$script:mode='Organize'
$script:controls=@()
function Table($parent,$cols,$rows) {
    $t=New-Object Windows.Forms.TableLayoutPanel
    $t.Dock='Fill'; $t.ColumnCount=$cols; $t.RowCount=$rows
    $t.Padding=New-Object Windows.Forms.Padding(10)
    $parent.Controls.Add($t)
    return ,$t
}
function RowSize($t,$type,$size) { $null=$t.RowStyles.Add((New-Object Windows.Forms.RowStyle($type,$size))) }
function ColSize($t,$type,$size) { $null=$t.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle($type,$size))) }
function Put($t,$c,$x,$y) { $c.Dock='Fill'; $t.Controls.Add($c,$x,$y) }
function Label($s,$size=10,$bold=$false) {
    $c=New-Object Windows.Forms.Label
    $c.Text=$s; $c.ForeColor=C '#142D3B'
    $style=if($bold){[Drawing.FontStyle]::Bold}else{[Drawing.FontStyle]::Regular}
    $c.Font=New-Object Drawing.Font('Segoe UI',$size,$style)
    $c.TextAlign='MiddleLeft'; return ,$c
}
function Button($s,$action,$primary=$false) {
    $c=New-Object Windows.Forms.Button
    $c.Text=$s; $c.FlatStyle='Flat'; $c.FlatAppearance.BorderSize=0
    $c.BackColor=if($primary){C '#087E83'}else{C '#E0EAF0'}
    $c.ForeColor=if($primary){[Drawing.Color]::White}else{C '#142D3B'}
    $c.Add_Click($action)
    $script:controls+= $c
    return ,$c
}
function Box($value) {
    $c=New-Object Windows.Forms.TextBox
    $c.Text=$value; $script:controls+=$c; return ,$c
}
function Tick($s,$checked=$false) {
    $c=New-Object Windows.Forms.CheckBox
    $c.Text=$s; $c.Checked=$checked; $script:controls+=$c; return ,$c
}
function Choose-File($filter) {
    $d=New-Object Windows.Forms.OpenFileDialog
    $d.Filter=$filter; $d.CheckFileExists=$true
    try { if ($d.ShowDialog($form) -eq 'OK') { return $d.FileName } }
    finally {$d.Dispose()}
}
function Choose-Folder {
    $d=New-Object Windows.Forms.FolderBrowserDialog
    $d.Description='Scegli la cartella da organizzare'
    $d.ShowNewFolderButton=$false
    if (Test-Path -LiteralPath $script:target.Text -PathType Container) {$d.SelectedPath=$script:target.Text}
    try { if ($d.ShowDialog($form) -eq 'OK') {$script:target.Text=$d.SelectedPath} }
    finally {$d.Dispose()}
}
function Log($message) {
    $script:activity.AppendText(("{0:HH:mm:ss}  {1}" -f (Get-Date),$message)+[Environment]::NewLine)
    $script:activity.SelectionStart=$script:activity.TextLength
    $script:activity.ScrollToCaret()
}
function Plan($s,$rows) {
    $script:lastSummary=$s
    $dup=if($null -eq $s.Duplicates){'Non verificati'}else{[string]$s.Duplicates}
    $script:stats.Text="Totali: $($s.Total)    Da spostare/ripristinare: $($s.Planned)    Esclusi: $($s.Excluded)    Duplicati: $dup"
    $script:grid.Rows.Clear()
    foreach ($row in $rows) {$null=$script:grid.Rows.Add([object[]]@([string]$row.Name,[string]$row.Count))}
    [Windows.Forms.Application]::DoEvents()
}
function Progress($phase,$current,$total) {
    $script:status.Text=if($total -gt 0){"$phase  $current / $total"}else{$phase}
    if($total -gt 0) {
        $script:bar.Style='Continuous'
        $script:bar.Value=[Math]::Min(100,[Math]::Max(0,[int](100*$current/$total)))
    }else{$script:bar.Style='Marquee'}
    [Windows.Forms.Application]::DoEvents()
}
function Confirm-Move($prompt) {
    $verb=if($script:mode -eq 'Undo'){'ripristinare'}else{'spostare'}
    $message="Vuoi $verb $($script:lastSummary.Planned) file? `r`n`r`nControlla il piano aggiornato. Nessun file verrà sovrascritto."
    return ([Windows.Forms.MessageBox]::Show($form,$message,'Conferma operazione','YesNo','Question','Button2') -eq 'Yes')
}
function Result($r) {
    switch($r.Outcome) {
        'Preview' { Log 'Anteprima completata: nessuna modifica.' }
        'Cancelled' { Log 'Operazione annullata: nessuna modifica.' }
        'NoFiles' { Log 'Nessun file da elaborare.' }
        'Completed' {
            if($r.Mode -eq 'Organize') {
                Log "Spostati: $($r.Moved) | Cartelle: $($r.Folders) | Duplicati: $($r.Duplicates) | Errori: $($r.Failed)"
                $script:lastLog=$r.LogPath; $script:lastReport=$r.ReportPath
                $script:journal.Text=$r.LogPath
                if($script:autoReport.Checked -and $r.ReportPath){Start-Process -FilePath $r.ReportPath}
            } else { Log "Ripristinati: $($r.Restored) | Errori: $($r.Failed) | Saltati: $($r.Skipped)" }
        }
    }
}
function Set-Busy($value) {
    $script:busy=$value
    foreach($c in $script:controls){$c.Enabled= -not $value}
    if(-not $value){
        $script:openReport.Enabled=[bool]$script:lastReport
        $script:openLog.Enabled=[bool]$script:lastLog
        $script:bar.Style='Continuous'
    }
}
function Run-Operation($mode,$preview) {
    if($script:busy){return}
    $script:mode=$mode; $script:lastSummary=$null
    $script:grid.Rows.Clear(); $script:stats.Text='Analisi in corso...'
    Set-Busy $true
    try {
        $ctx=@{
            Plan={param($s,$rows) Plan $s $rows}
            Message={param($m,$l) Log $m}
            Progress={param($p,$c,$t) Progress $p $c $t}
            Confirm={param($p) Confirm-Move $p}
            Result={param($r) Result $r}
        }
        $o=@{UiContext=$ctx;DryRun=[bool]$preview;NoOpen=$true}
        if($mode -eq 'Undo') {
            if(-not (Test-Path -LiteralPath $script:journal.Text -PathType Leaf)){throw 'Seleziona un log valido.'}
            $o.Undo=$true; $o.LogPath=$script:journal.Text
            $o.AllowLegacyUndo=$script:legacy.Checked
        }else{
            if(-not (Test-Path -LiteralPath $script:target.Text -PathType Container)){throw 'Seleziona una cartella valida.'}
            $o.DownloadPath=$script:target.Text
            $o.FindDuplicates=$script:duplicates.Checked
            if($script:config.Text.Trim()){$o.ConfigPath=$script:config.Text}
        }
        Invoke-Core $o
        $script:status.Text='Operazione terminata'
    }catch{
        $script:status.Text='Operazione interrotta'
        Log ('ERRORE: '+$_.Exception.Message)
        if($mode -eq 'Organize' -and -not $preview) {
            $candidate=Join-Path $script:target.Text '_organize-log.txt'
            if(Test-Path -LiteralPath $candidate -PathType Leaf){$script:lastLog=$candidate; $script:journal.Text=$candidate}
        }
        [void][Windows.Forms.MessageBox]::Show($form,$_.Exception.Message,'Errore','OK','Error')
    }finally{Set-Busy $false}
}
$main=Table $form 2 4
ColSize $main 'Absolute' 385; ColSize $main 'Percent' 100
RowSize $main 'Absolute' 66; RowSize $main 'Percent' 100; RowSize $main 'Absolute' 155; RowSize $main 'Absolute' 75
$header=Label 'PowerShell File Organizer  /  3.0.0' 22 $true
Put $main $header 0 0; $main.SetColumnSpan($header,2)
$left=New-Object Windows.Forms.Panel; $left.BackColor=[Drawing.Color]::White
Put $main $left 0 1
$left.AutoScroll=$true
$l=Table $left 2 13
$l.Dock='Top'; $l.Height=477
ColSize $l 'Percent' 65; ColSize $l 'Percent' 35
foreach($h in @(28,37,28,37,36,32,42,30,37,36,42,32,32)){RowSize $l 'Absolute' $h}
function Wide($table,$control,$row){Put $table $control 0 $row; $table.SetColumnSpan($control,2)}
Wide $l (Label '1  Cartella da organizzare' 11 $true) 0
$script:target=Box $DownloadPath
if(-not $DownloadPath){$script:target.Text=Join-Path $env:USERPROFILE 'Downloads'}
Put $l $target 0 1; Put $l (Button 'Sfoglia' {Choose-Folder}) 1 1
Wide $l (Label 'Configurazione categorie (JSON facoltativo)') 2
$script:config=Box ''; Put $l $config 0 3
Put $l (Button 'Sfoglia' {$p=Choose-File 'JSON (*.json)|*.json'; if($p){$script:config.Text=$p}}) 1 3
$script:duplicates=Tick 'Verifica duplicati SHA-256 (legge i file)'; Wide $l $duplicates 4
$script:autoReport=Tick 'Apri report animato al termine' $true; Wide $l $autoReport 5
Put $l (Button 'Anteprima' {Run-Operation 'Organize' $true}) 0 6
Put $l (Button 'Organizza' {Run-Operation 'Organize' $false} $true) 1 6
Wide $l (Label '2  Ripristino dal log' 11 $true) 7
$script:journal=Box ''; Put $l $journal 0 8
Put $l (Button 'Sfoglia' {$p=Choose-File 'Log (*.txt)|*.txt';if($p){$script:journal.Text=$p}}) 1 8
$script:legacy=Tick 'Consenti log precedenti senza metadati'; Wide $l $legacy 9
Put $l (Button 'Anteprima ripristino' {Run-Operation 'Undo' $true}) 0 10
Put $l (Button 'Ripristina' {Run-Operation 'Undo' $false}) 1 10
$script:openReport=Button 'Apri report' {if($script:lastReport){Start-Process -FilePath $script:lastReport}}; Wide $l $openReport 11
$script:openLog=Button 'Apri ultimo log' {if($script:lastLog){Start-Process -FilePath 'notepad.exe' -ArgumentList ('"'+$script:lastLog+'"')}}; Wide $l $openLog 12
$right=New-Object Windows.Forms.Panel; $right.BackColor=[Drawing.Color]::White
Put $main $right 1 1
$t=Table $right 1 3
RowSize $t 'Absolute' 42; RowSize $t 'Absolute' 55; RowSize $t 'Percent' 100
Put $t (Label 'Piano di organizzazione / ripristino' 16 $true) 0 0
$script:stats=Label 'Seleziona una cartella e avvia Anteprima.' 10 $true; Put $t $stats 0 1
$script:grid=New-Object Windows.Forms.DataGridView
$grid.ReadOnly=$true; $grid.AllowUserToAddRows=$false; $grid.AllowUserToDeleteRows=$false
$grid.RowHeadersVisible=$false; $grid.AutoSizeColumnsMode='Fill'; $grid.BackgroundColor=[Drawing.Color]::White
$grid.BorderStyle='None'
$null=$grid.Columns.Add('Category','Cartella / Azione'); $null=$grid.Columns.Add('Count','File')
$grid.Columns[0].FillWeight=75; $grid.Columns[1].FillWeight=25
Put $t $grid 0 2
$script:activity=New-Object Windows.Forms.TextBox
$activity.Multiline=$true; $activity.ReadOnly=$true; $activity.ScrollBars='Vertical'; $activity.BackColor=[Drawing.Color]::White
Put $main $activity 0 2; $main.SetColumnSpan($activity,2)
$bottom=New-Object Windows.Forms.Panel; Put $main $bottom 0 3; $main.SetColumnSpan($bottom,2)
$b=Table $bottom 1 2; RowSize $b 'Absolute' 28; RowSize $b 'Percent' 100
$script:status=Label 'Pronto. Nessun file modificato.'; Put $b $status 0 0
$script:bar=New-Object Windows.Forms.ProgressBar; Put $b $bar 0 1
$form.Add_FormClosing({if($script:busy){$_.Cancel=$true}})
$form.Add_DragEnter({if(-not $script:busy -and $_.Data.GetDataPresent([Windows.Forms.DataFormats]::FileDrop)){$_.Effect='Copy'}})
$form.Add_DragDrop({if(-not $script:busy){$paths=@($_.Data.GetData([Windows.Forms.DataFormats]::FileDrop));if($paths.Count -eq 1 -and (Test-Path -LiteralPath $paths[0] -PathType Container)){$script:target.Text=$paths[0]}}})
Set-Busy $false
[void]$form.ShowDialog()
$form.Dispose()
