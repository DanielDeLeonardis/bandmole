# Release 6 Technical Debt & Final-Release Completion Review

> Status: Actionable Release 6 code-level findings (`R6-TD-01`–`R6-TD-07`) and CI/coverage-gate updates (`FR-03`) implemented and verified on Windows desktop on 2026-12-08. External device/live-network/product-scoping items (`FR-01`, `FR-02`, `FR-04`, `FR-05`) remain tracked below for final v1.0 sign-off.

---

## Current Verification Baseline

| Check | Result | Notes |
| --- | --- | --- |
| `flutter analyze --no-pub` | Pass | 0 issues |
| `flutter test --coverage --branch-coverage` | Pass | 206 unit & widget tests passing across all features, core DB/settings, and routing |
| `dart run tool/check_coverage.dart` | Pass | `core` 85.5%, `song_loader` 81.0%, `lyrics_scroller` 87.7%, `preferences` 86.2%, `song_groups` 82.2%, `chordpro_editor` 86.3%, `song_charts` 87.9%, `metadata` 84.4%, `data_transfer` 88.0%, `navigation` 100.0% (all 10 areas ≥ 80%) |
| `flutter test integration_test/release_6_workflow_test.dart -d windows` | Verified | Exercises full ZIP backup export, local edits, selective restore with `Overwrite All`, identical-song reuse, and SQLite + file persistence |
| Android 10+ device / emulator verification (`FR-01`) | **Open** | SAF write/import/rollback, live MusicBrainz HTTPS, and mobile layouts still require physical/emulator device sign-off |

---

## Resolved Findings

### R6-TD-01 (High): Post-import UI state refresh (`GigsController`, `MainView` song library, and `AutoScrollableTextNotifier`)
Resolved.
- Added `dataTransferImportRevisionProvider` (`DataTransferImportRevisionNotifier`) in [data_transfer_providers.dart](../lib/src/features/data_transfer/presentation/providers/data_transfer_providers.dart).
- Updated `DataTransferView._runImport()` in [data_transfer_view.dart](../lib/src/features/data_transfer/presentation/views/data_transfer_view.dart) to invalidate `autoScrollableTextProvider`, reload `gigsControllerProvider`, and bump `dataTransferImportRevisionProvider` immediately after a committed import.
- Updated [main_view.dart](../lib/src/features/song_loader/presentation/views/main_view.dart) to listen to `dataTransferImportRevisionProvider` and automatically rescan the library (`_refreshSongs`), re-validate gig broken links via `gigsControllerProvider.notifier.loadGigs(...)`, and reload the active song if its file was overwritten.
- Covered by regression widget tests in [main_view_test.dart](../test/src/features/song_loader/presentation/views/main_view_test.dart) and [data_transfer_view_test.dart](../test/src/features/data_transfer/presentation/data_transfer_view_test.dart).

### R6-TD-02 (High): Silent gig overwrite / primary-key collision on renamed gig UUIDs & no-op conflict prompts
Resolved.
- Updated [data_transfer_service.dart](../lib/src/features/data_transfer/data/data_transfer_service.dart) (`_prepareGigsForImport` and `_applyToSqliteTransaction`) so SQLite only deletes `entry.replaceGigId` when the user explicitly approved overwriting a conflicting gig, and re-mints unique `gig.id`, `songSet.id`, and `gigSong.id` values whenever a non-conflicting imported gig collides with existing local primary keys (such as after renaming a local gig).
- Updated global custom directive and favorite chord chart import conflict resolution so identical directives and byte-identical favorite charts skip silently without triggering redundant no-op overwrite prompts, while genuinely differing favorite voicings still prompt.
- Covered by regression tests in [data_transfer_service_test.dart](../test/src/features/data_transfer/data/data_transfer_service_test.dart).

### R6-TD-03 (High): Android SAF import parity (all supported extensions, nested subfolder creation, and delete-on-rollback)
Resolved in code *(device verification tracked in `FR-01`)*.
- Updated [MainActivity.kt](../android/app/src/main/kotlin/com/example/bandmole/MainActivity.kt) so `writeSong` accepts all supported song extensions (`.cho`, `.crd`, `.chopro`, `.chordpro`, `.pro`, `.txt`), supports optional `createSubfolders = true` via `DocumentsContract.createDocument(..., MIME_TYPE_DIR, ...)`, and exposes a `deleteDocument` channel handler.
- Updated [android_saf_library.dart](../lib/src/features/song_loader/data/android_saf_library.dart) and `_SafStagedSongImport` in [io_data_transfer_file_gateway.dart](../lib/src/features/data_transfer/data/io_data_transfer_file_gateway.dart) to pass `createSubfolders: true` for new imported songs and delete newly created SAF URIs during rollback.
- Covered by unit tests in [android_saf_library_test.dart](../test/src/features/song_loader/data/android_saf_library_test.dart) and [data_transfer_service_test.dart](../test/src/features/data_transfer/data/data_transfer_service_test.dart).

### R6-TD-04 (High): User-added `editor_chord_palette` portability, destination `is_broken` revalidation, and build-derived `kBandMoleAppVersion`
Resolved.
- Extracted shared `kBandMoleAppVersion` in [app_version.dart](../lib/src/core/app_version.dart) and wired it into both [data_transfer_models.dart](../lib/src/features/data_transfer/domain/data_transfer_models.dart) (`DataTransferManifest`) and [musicbrainz_client.dart](../lib/src/features/metadata/data/musicbrainz_client.dart).
- Bumped archive schema to v2 with a built-in `1 -> 2` migration in [archive_migrator.dart](../lib/src/features/data_transfer/domain/archive_migrator.dart), added `data/editor_chords.json` round-trip support in [bandmole_archive_codec.dart](../lib/src/features/data_transfer/domain/bandmole_archive_codec.dart) and [data_transfer_service.dart](../lib/src/features/data_transfer/data/data_transfer_service.dart), and exposed custom editor chords as a selectable item under Settings & Preferences.
- Added destination-library `is_broken` / `brokenReason` recalculation in `_prepareGigsForImport` against both local library songs and songs being imported.

### R6-TD-05 (Medium): Archive validation & security hardening
Resolved.
- Added configurable safety bounds (`defaultMaxEntryCount = 2000`, `defaultMaxUncompressedBytes = 100 MiB`), case-insensitive duplicate `songs/` path rejection, and manifest-declared vs present payload verification in [bandmole_archive_codec.dart](../lib/src/features/data_transfer/domain/bandmole_archive_codec.dart).
- Updated `DataTransferService.pickAndInspectArchive(rootDirectory: ...)` to cross-check gigs-only archives against the destination library so missing local song targets surface as non-fatal warnings.
- Covered by unit tests in [data_transfer_domain_test.dart](../test/src/features/data_transfer/domain/data_transfer_domain_test.dart) and [data_transfer_service_test.dart](../test/src/features/data_transfer/data/data_transfer_service_test.dart).

### R6-TD-06 (Medium): Localized Data Transfer UI labels, setting names, conflict summaries, and validation errors
Resolved.
- Added localized setting labels, value summaries, set/byte count formatting, export dialog title, and `ArchiveValidationErrorCode` messages in [app_en.arb](../lib/l10n/app_en.arb), [app_localizations_fallback.dart](../lib/l10n/app_localizations_fallback.dart), and [data_transfer_l10n.dart](../lib/src/features/data_transfer/presentation/data_transfer_l10n.dart).
- Updated [data_transfer_view.dart](../lib/src/features/data_transfer/presentation/views/data_transfer_view.dart), [conflict_resolution_dialog.dart](../lib/src/features/data_transfer/presentation/widgets/conflict_resolution_dialog.dart), and [io_data_transfer_file_gateway.dart](../lib/src/features/data_transfer/data/io_data_transfer_file_gateway.dart) so raw internal setting keys and hardcoded English strings are no longer exposed in the UI.

### R6-TD-07 (Medium): `DataTransferView` navigation guard, export progress bar, dated filenames, wide layout width, and `PreferenceView` `Esc` dismissal
Resolved.
- Wrapped [data_transfer_view.dart](../lib/src/features/data_transfer/presentation/views/data_transfer_view.dart) in `PopScope(canPop: !isBusy)` with guarded `Esc` dismissal while exporting/importing, added an export `LinearProgressIndicator`, constrained wide desktop layouts (`maxWidth: 960`), and generated UTC date-stamped backup filenames (`bandmole_backup_YYYY-MM-DD.zip`) via `DataTransferService.defaultBackupFileName()`.
- Added desktop `Esc` dismissal to [preferences_view.dart](../lib/src/features/preferences/presentation/views/preferences_view.dart).

### FR-03 (Medium): CI & Coverage Gate (`core` tracking + Windows integration jobs)
Resolved.
- Added `'core': 'lib/src/core/'` to [check_coverage.dart](../tool/check_coverage.dart) (verified at **85.5%** branch coverage).
- Deduplicated the double `flutter test` run and added a `windows-integration` job running `release_1_workflow_test.dart` through `release_6_workflow_test.dart` in [quality.yml](../.github/workflows/quality.yml).

---

## Remaining External / Product Sign-Off Items (Releases 1–6)

| ID | Priority | Scope | Outstanding Item | Recommendation & Success Criteria |
| --- | --- | --- | --- | --- |
| **FR-01** | **High** | Android 10+ (Releases 1–6) | Physical/emulated Android 10+ verification has not yet been executed for Release 3 SAF writes, Release 4 mobile Charts, Release 5 live MusicBrainz HTTPS + `bandmole.db` migration, or Release 6 ZIP picker + SAF import/subfolder creation/rollback. | Run `flutter build apk` and execute an Android 10+ device/emulator verification pass covering SAF grant persistence across force-stop, ChordPro create/edit/convert, Charts/favorites, live MusicBrainz lookup, and full + selective ZIP export/import/rollback. |
| **FR-02** | **Medium** | Release 1–2 Requirements Parity | Two documented PRD/requirements items remain unimplemented: (a) confirmed **song deletion** from the Songs Panel leaving existing gig references as broken links ([prd.md § 6.1](prd.md#61-songs-panel)), and (b) **filename-heuristic auto-relinking** for moved/renamed songs ([requirements.md § Release 1](requirements.md#release-1-songs-panel)). | Either implement confirmed song deletion and unambiguous filename-heuristic matching (with manual relink fallback for ambiguous matches), **or** formally record both as post-v1.0 deferrals in `docs/prd.md`, `docs/requirements.md`, and `docs/roadmap.md`. |
| **FR-04** | **Medium** | Live Smoke & Process Restart | Automated tests mock MusicBrainz HTTP and run within a single test process; a manual live MusicBrainz WS/2 query and true OS process-restart check (Windows & Android) remain for pre-release sign-off. | Execute and record a manual pre-release smoke checklist: live MusicBrainz search + credit enrichment on desktop and Android, plus full app termination and relaunch verifying `bandmole.db` state, restored ZIP data, and persisted library access. |
| **FR-05** | **Low / Deferred** | Architecture & Future Platforms | Carried forward from prior releases: `MainView` library controller extraction (`R5-TD-06`), optional `DataTransferController` extraction, Windows root `ExcludeSemantics` workaround pending upstream Flutter `ui::AXTree` fix & later-phase screen-reader support (`R3-TD-06`), editable SQLite chord shape catalog, and next-phase Linux & Web platform targets (IndexedDB/OPFS + File System Access API). | Keep tracked as post-v1.0 / next-platform milestones unless Linux or Web is pulled into launch scope. |

---

## Final Release Exit Criteria (Definition of Done)

- [x] `R6-TD-01` through `R6-TD-07` and `FR-03` resolved with regression unit and widget tests.
- [x] `flutter analyze --no-pub` reports 0 issues.
- [x] `flutter test --coverage --branch-coverage` and `dart run tool/check_coverage.dart` pass with **≥ 80% branch coverage** across all 10 areas (`core`, all 8 feature modules, and `navigation`).
- [x] Windows Release 6 desktop integration workflow (`integration_test/release_6_workflow_test.dart -d windows`) verified.
- [ ] Full Windows sweep (`release_1`–`release_6`) + Android 10+ emulator/device verification (`FR-01`) signed off.
- [ ] `FR-02` items (song deletion and filename-heuristic relinking) either implemented with tests or explicitly reconciled in `docs/prd.md`, `docs/requirements.md`, and `docs/roadmap.md`.
- [ ] Live MusicBrainz smoke test and full process-restart persistence check (`FR-04`) signed off.
