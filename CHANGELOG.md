# Changelog

## 3.0.0

- Added an Italian Windows desktop interface (WinForms): folder selection, drag and drop, configurable categories, opt-in SHA-256 duplicate detection, preview, default-No confirmation, progress, counts, report and log access.
- Added graphical undo preview and confirmation; retained existing no-overwrite and logging rules.
- Default PS2EXE build embeds the organizer core and report in one x64 GUI executable without a console; optional `-Console` builds the CLI edition.
- Updated the BAT launcher to open the GUI and optionally preselect a dropped directory without changing execution policy.
- Added a synthetic GUI-mode executable self-test and updated the manual Windows build workflow and bilingual documentation.
- Windows compilation, interactive GUI testing and runtime verification remain pending.

## 2.2.0

- Embedded the HTML report directly in the standalone PowerShell script; the editable template is now a development asset.
- Added a reproducible Windows x64 PS2EXE build (pinned version 1.0.18), original application icon, version metadata and SHA-256 checksum.
- The portable executable retains graphical folder selection, the console plan and explicit VIA confirmation.
- Adapted application-directory protection for both source and compiled execution.
- Kept the optional BAT launcher, removing its external template requirement.
- Added an isolated executable smoke test and two source regression tests, plus a manual GitHub Actions build workflow.
- Retained dry-run, optional SHA-256 duplicate detection, custom categories, safe undo and the privacy-preserving report.
- Updated bilingual documentation. Windows compilation and functional verification are pending.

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
