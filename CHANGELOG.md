# Changelog

## 2.1.0

- Added a Windows folder picker when no explicit `-DownloadPath` is supplied.
- Cancelling the picker exits without changing files.
- Added a double-click BAT launcher with PowerShell 7 detection, Windows PowerShell 5.1 fallback, and STA mode.
- Dragging a single folder onto the launcher bypasses the picker.
- Protected the organizer directory from being selected as the target.
- Retained explicit target paths, dry-run, duplicate detection, safe undo and the existing confirmation step.
- Updated bilingual usage and troubleshooting documentation.

## 2.0.0

- Preview with no filesystem writes (`-DryRun`).
- Optional SHA-256 duplicate detection (`-FindDuplicates`).
- Configurable extension categories (`-ConfigPath`).
- Logged, collision-safe undo of completed moves (`-Undo`).
- Anonymized offline HTML animation with duplicate statistics.
- Bilingual documentation, example configuration, MIT license, Pester tests and Windows CI matrix.

## 1.0.0

- Initial extension-based organizer, no-overwrite moves, audit log and animation.
