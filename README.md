# PowerShell File Organizer

A Windows utility that organizes loose files by extension, optionally finds duplicate copies, and creates a private, replayable HTML report. No file deletion or overwriting. Version 2.1.0 adds a graphical folder picker and a double-click launcher.

[English](#english) · [Italiano](#italiano)

![Animated report after organizing 161 synthetic test files](screenshots/animation-preview.png)

[Open the offline animation demo after downloading the repository](screenshots/demo.html). The demonstration uses synthetic files only; GitHub may show HTML source instead of executing it.

## English

### Requirements and installation

- Windows, preferably PowerShell 7. Windows PowerShell 5.1 is a CI test target; compatibility has not been fully confirmed locally.
- Read/write permission on the target directory.
- Download or clone the whole repository. Keep `Organizza-Download.ps1`, `Avvia-Organizza-Download.bat` and `report-template.html` together in a dedicated directory outside the folders you intend to organize.
- No external packages or internet connection are required to run the organizer. Pester is required only to run the tests.

If PowerShell 7 is not installed, open Windows PowerShell and check the version:

```powershell
$PSVersionTable.PSVersion
```

Optionally install PowerShell 7 with `winget install --id Microsoft.PowerShell --source winget`, then reopen the terminal.

### Quick start

**No terminal required:** double-click `Avvia-Organizza-Download.bat` to open the Windows folder picker. Select the target folder or cancel without making changes. Alternatively, drag one folder onto the BAT file to skip the picker.

The launcher prefers PowerShell 7 and falls back to Windows PowerShell 5.1. It starts PowerShell in STA mode for the graphical dialog, keeps the console open after execution, and does not change execution policies. After selection, review the plan and type uppercase `VIA` to organize the files.

For command-line use, open PowerShell in the extracted repository directory:

```powershell
# Choose a folder and preview (zero filesystem writes)
.\Organizza-Download.ps1 -DryRun

# Choose a folder and organize; type VIA when prompted
.\Organizza-Download.ps1

# Target another directory
.\Organizza-Download.ps1 -DownloadPath "D:\Archive" -DryRun
.\Organizza-Download.ps1 -DownloadPath "D:\Archive"

# Opt-in SHA-256 duplicate detection
.\Organizza-Download.ps1 -DownloadPath "D:\Archive" -FindDuplicates -DryRun
.\Organizza-Download.ps1 -DownloadPath "D:\Archive" -FindDuplicates
```

Without `-DownloadPath`, the folder picker opens with Downloads initially selected. Supply `-DownloadPath` to skip the picker (including for unattended runs). Cancellation makes no changes. Use only a specific directory, never a drive root, system directory, or the directory containing the organizer. Test on copies before organizing critical files.

### Options

| Option | Description |
|---|---|
| `-DownloadPath` | Specify a directory and skip the picker. If omitted, the graphical picker opens. Only immediate files are considered. |
| `-DryRun` | Print counts without creating or changing any file or directory. |
| `-FindDuplicates` | Read file bytes to hash only equal-length candidates with SHA-256. Off by default. |
| `-ConfigPath` | Load extension-to-category overrides from a JSON file. |
| `-Yes` | Skip interactive confirmation; also suppress automatic report opening. Use cautiously. |
| `-NoOpen` | Do not open the report in the browser. |
| `-Undo -LogPath <path>` | Restore successfully logged moves. Preview with `-DryRun` first. |
| `-AllowLegacyUndo` | Explicitly permit v1 logs without file metadata; verify every path before using. |

Without `-Yes`, type uppercase `VIA` to confirm. Any other input cancels.

### Categories and custom configuration

Default labels are in Italian, retained from the original application.

| Folder | Extensions |
|---|---|
| Foto | png, jpg, jpeg, heic, webp, gif, svg |
| Video | mp4, mov, webm |
| PDF | pdf |
| Documenti | docx, doc, pages, txt, md, rtf |
| Fogli di calcolo | xlsx, xls, csv, numbers |
| Presentazioni | pptx, key |
| Audio | mp3, m4a, wav |
| Archivi | zip, rar |
| App e programmi di installazione | dmg, pkg, exe |
| Codice e dati | html, json, srt, vtt |
| Altro | unmatched extensions, including no extension |
| Duplicati | verified copies, only with `-FindDuplicates` |

Extensions are case-insensitive. Custom categories override default extension assignments while leaving other defaults intact. Each extension may appear in only one custom category; `Altro` and `Duplicati` are reserved.

Example configuration: [categories.example.json](categories.example.json).

```powershell
.\Organizza-Download.ps1 -DownloadPath "D:\Archive" -ConfigPath ".\categories.example.json" -DryRun
```

### Duplicates, safety and limitations

- No document contents are read during ordinary organization. Explicit duplicate detection reads candidate bytes and configuration mode reads the specified JSON.
- Size is only a prefilter. Same-size files with different SHA-256 hashes stay separate. Matching hashes are treated as duplicate content; this does not prove which copy was historically first.
- Original selection prefers a name without a trailing numbered suffix, then the earliest creation time, then the filename. Copies are moved only after the selected original moves successfully.
- Selecting the organizer's own directory is blocked. Cancelling the folder picker makes no changes.
- Existing directories are never reused; a name such as `Foto (2)` is created if needed. No directory is recursively traversed.
- File moves use a no-overwrite operation. A late conflict is recorded as a failure rather than overwritten.
- The script skips `desktop.ini`, Office lock files, reparse-point files, its own files in use, and organizer logs/reports.
- The report shows only category labels and aggregate counts, never file paths or names. Custom labels should themselves be non-sensitive. Photo/video counters reflect the categories named `Foto` and `Video`; an override can change those counts.
- File size and last-write metadata are checked before moving and restoring. This detects usual edits, not every possible alteration; it is not a forensic identity guarantee. Do not organize a directory while other processes are actively changing its files.
- If an interruption occurs after a move but before its completion is recorded, the planned entry remains in the log. Such ambiguous moves require manual inspection; automatic undo restores only confirmed completed entries.
- Failures and partial hash verification are reported. Do not assume a partially completed run has organized all files.

### Log, report and undo

A successful run creates `_organize-log.txt` (JSON Lines journal) and `Download-organizzati.html`. The latter works offline and contains an animation and a replay button. Existing reports are numbered if necessary. The log contains real paths: do not publish it.

If a log already exists, a new organization run is blocked. Rename it to a unique name such as `_organize-log-2026-12-18.txt` in the same folder (these names are excluded from organization), or archive it outside the target folder. Keep its contents unchanged. If archived outside, copy it back to the original target under a unique name before undo.

```powershell
# Inspect restoration plan
.\Organizza-Download.ps1 -Undo -LogPath "D:\Archive\_organize-log.txt" -DryRun

# Restore confirmed moves
.\Organizza-Download.ps1 -Undo -LogPath "D:\Archive\_organize-log.txt"
```

Undo works in reverse order, skips occupied original paths, missing files and changed metadata. It creates a separate `_organize-undo-log.txt` (numbered if needed) and never deletes even empty category folders. Use only a trusted, unmodified log from this organizer. The root must remain at its original path; do not edit the log to bypass checks.

### Troubleshooting

- **pwsh not recognized:** use an open PowerShell terminal and invoke `.\Organizza-Download.ps1`; install PowerShell 7 if needed.
- **Script blocked:** check `Get-ExecutionPolicy -List`. On your own PC, after reviewing the script and template, `Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned` enables local scripts for your user, including the BAT launcher. If the only issue is a downloaded-file mark on a trusted script, use `Unblock-File -LiteralPath ".\Organizza-Download.ps1"`. Respect administrator-enforced policies; the launcher never bypasses them.
- **Folder picker does not appear:** use the BAT without dragging a folder. Alternatively start PowerShell on Windows in STA mode (e.g. `pwsh -STA` or `powershell -STA`), or supply `-DownloadPath` directly.
- **Access denied:** check permissions and close applications using the files. Do not run against protected system directories or force a blocked move.
- **Existing log:** preserve it. Review completed moves before another run.
- **Interrupted run:** inspect the log, especially planned entries lacking an outcome, before taking further action.

## Italiano

### Requisiti e installazione

- Windows e PowerShell 7 consigliato. Windows PowerShell 5.1 è previsto nei test CI, ma la compatibilità completa non è stata verificata localmente.
- Permessi di lettura e scrittura sulla cartella di destinazione.
- Scaricare o clonare tutta la repository. Conservare `Organizza-Download.ps1`, `Avvia-Organizza-Download.bat` e `report-template.html` nella stessa directory dedicata, distinta dalle cartelle da organizzare.
- Il programma non richiede pacchetti esterni o Internet. Pester serve solo ai test.

Controllare la versione con `$PSVersionTable.PSVersion`. Se necessario, installare PowerShell 7 con `winget install --id Microsoft.PowerShell --source winget` e riaprire il terminale.

### Utilizzo

**Senza aprire PowerShell manualmente:** fare doppio clic su `Avvia-Organizza-Download.bat` per aprire la finestra Windows di selezione della cartella. Selezionare la cartella oppure annullare senza modifiche. In alternativa, trascinare una sola cartella sul BAT per evitare la finestra di selezione.

Il launcher preferisce PowerShell 7, altrimenti usa Windows PowerShell 5.1. Avvia PowerShell in modalità STA per la finestra grafica, mantiene la console aperta al termine e non modifica i criteri di esecuzione. Dopo aver scelto la cartella, controllare il piano e digitare **VIA** in maiuscolo.

Per usare la riga di comando, aprire PowerShell nella cartella estratta:

```powershell
# Seleziona una cartella e visualizza l'anteprima, nessuna modifica
.\Organizza-Download.ps1 -DryRun

# Seleziona una cartella e organizza: confermare con VIA
.\Organizza-Download.ps1

# Altra cartella
.\Organizza-Download.ps1 -DownloadPath "D:\Archivio" -DryRun
.\Organizza-Download.ps1 -DownloadPath "D:\Archivio"

# Duplicati esatti: controllo del contenuto esplicitamente autorizzato
.\Organizza-Download.ps1 -DownloadPath "D:\Archivio" -FindDuplicates -DryRun
.\Organizza-Download.ps1 -DownloadPath "D:\Archivio" -FindDuplicates

# Categorie personalizzabili
.\Organizza-Download.ps1 -DownloadPath "D:\Archivio" -ConfigPath ".\categories.example.json"
```

Senza `-DownloadPath`, si apre la finestra di selezione con Download inizialmente selezionata. Specificare `-DownloadPath` per evitare la finestra, anche nelle automazioni. Annullando la selezione non viene modificato alcun file. Non usare radici dei dischi, cartelle di sistema o la cartella contenente il programma; provare prima su copie di file non importanti.

Il parametro `-Yes` salta la conferma e non apre automaticamente il report. Evitarlo al primo utilizzo. `-NoOpen` disabilita soltanto l'apertura del report. Senza `-Yes`, digitare **VIA** in maiuscolo; una risposta diversa annulla l'operazione.

### Comportamento e sicurezza

Le categorie predefinite sono riportate nella [tabella precedente](#categories-and-custom-configuration). Il file `categories.example.json` permette di aggiungere categorie o sovrascrivere l'assegnazione delle estensioni, senza rimuovere le altre regole predefinite. Ogni estensione può comparire una sola volta nella configurazione personalizzata. `Altro` e `Duplicati` sono riservati.

- Selezione grafica della cartella o percorso esplicito; annullare non modifica nulla. La cartella del programma è protetta dal riordino.
- Analizza esclusivamente i file direttamente presenti nella cartella selezionata.
- Non cancella né sovrascrive i file. Le cartelle preesistenti non vengono riutilizzate: ad esempio crea `Foto (2)`.
- Esclude i file di sistema `desktop.ini`, i file temporanei Office, i punti di reparse, lo script e i file in uso per il riordino, i log e i report precedenti.
- La modalità normale non legge il contenuto dei file. `-FindDuplicates` legge soltanto i candidati con la stessa dimensione per confrontare SHA-256; dimensioni uguali da sole non bastano.
- L'originale viene scelto preferendo il nome senza suffisso numerato, poi la data di creazione più vecchia, poi il nome. Non è una prova dell'ordine storico delle copie. Le copie vengono spostate solo dopo lo spostamento riuscito dell'originale.
- `-DryRun` non scrive nulla, nemmeno con la verifica duplicati attiva.
- Il controllo di dimensione e ultima modifica riduce il rischio di spostare o ripristinare file modificati. Non certifica l'identità forense; evitare modifiche concorrenti durante il riordino.
- In caso di interruzione, uno spostamento pianificato e privo di esito va verificato manualmente. Il ripristino automatico usa soltanto gli spostamenti confermati.

### Log, pagina animata e ripristino

Il programma crea `_organize-log.txt` (registro JSON Lines con percorsi e risultati) e `Download-organizzati.html` (animazione offline, contatori e pulsante Rivedi).

La pagina non include nomi o percorsi dei file; il log li contiene, quindi **non pubblicarlo**. I contatori foto/video seguono le categorie `Foto` e `Video`; una configurazione personalizzata può cambiarli. I duplicati sono indicati come non verificati se l'hash non è attivo.

Per ripristinare i file:

```powershell
.\Organizza-Download.ps1 -Undo -LogPath "D:\Archivio\_organize-log.txt" -DryRun

.\Organizza-Download.ps1 -Undo -LogPath "D:\Archivio\_organize-log.txt"
```

Il ripristino salta i conflitti, i file mancanti e i file con metadati modificati. Crea un registro separato `_organize-undo-log.txt`, senza cancellare nemmeno le cartelle rimaste vuote. Per i vecchi log v1 senza metadati serve `-AllowLegacyUndo`: usarlo soltanto dopo aver controllato ogni percorso. Non modificare il log originale; deve provenire da una fonte attendibile e riferirsi alla stessa cartella.

Se un log esiste già, lo script blocca un nuovo riordino. Rinominarlo con un nome libero (ad esempio `_organize-log-2026-12-18.txt`, escluso dal riordino), oppure archiviarlo altrove. In quest'ultimo caso, prima del ripristino copiarlo nella cartella originale con un nome libero. Non eliminarlo né modificarne il contenuto.

### Errori comuni

- **`pwsh` non riconosciuto:** aprire PowerShell ed eseguire direttamente lo script; installare la versione 7 se necessario.
- **Esecuzione bloccata:** controllare `Get-ExecutionPolicy -List`. Sul proprio PC, dopo aver verificato script e template, `Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned` abilita gli script locali per il proprio utente, anche tramite BAT. Se il solo problema è il contrassegno di download di uno script attendibile, usare `Unblock-File -LiteralPath ".\Organizza-Download.ps1"`. Non aggirare policy amministrative; il BAT non le modifica.
- **Finestra di selezione assente:** fare doppio clic sul BAT senza trascinare cartelle. In alternativa avviare PowerShell su Windows in modalità STA (`pwsh -STA` oppure `powershell -STA`), o specificare direttamente `-DownloadPath`.
- **Accesso negato:** controllare permessi e file aperti. Non forzare l'accesso a cartelle protette.
- **Log già presente:** preservare il registro e controllare il riordino precedente.
- **Interruzione:** controllare il registro prima di rilanciare il programma.

## Development / Sviluppo

Tests use isolated, synthetic fixtures and never target real user files.

```powershell
Install-Module Pester -RequiredVersion 5.7.1 -Scope CurrentUser
Import-Module Pester -RequiredVersion 5.7.1
Invoke-Pester -Path ./tests -CI
```

GitHub Actions is configured to test PowerShell 7 and Windows PowerShell 5.1 on Windows. The execution triggers are defined in `.github/workflows/test.yml`; if manual dispatch is enabled, use Actions > Tests > Run workflow. Tests use explicit target paths and do not interact with the folder picker.

Local verification for v2.0.0: nine tests passed on PowerShell 7 with Pester 3.4.0. Windows PowerShell 5.1 syntax validation passed, but execution was blocked by local registry/authorization restrictions. The v2.1.0 launcher and graphical folder picker still require interactive validation on Windows.

Verifica locale della v2.0.0: nove test superati con PowerShell 7 e Pester 3.4.0; la verifica di sintassi con PowerShell 5.1 è riuscita, ma non l'esecuzione per restrizioni locali. Il launcher e la finestra grafica introdotti nella v2.1.0 richiedono ancora un collaudo interattivo su Windows.

## License / Licenza

MIT — see [LICENSE](LICENSE).

