# Release 5 Technical Debt, Codebase Review & Hard-Coded Values Audit

> Status: Actionable Release 5 technical debt (`R5-TD-01`–`R5-TD-05`) and high-value database lookup migrations implemented and verified on Windows desktop on 2026-12-04. Longer-term items (SQLite-backed built-in chord shape catalog, `MainView` library controller extraction, and Android device checks) remain tracked below.

---

## Current Verification Baseline

| Check | Result | Notes |
| --- | --- | --- |
| `dart analyze` | Pass | 0 issues |
| `flutter test --coverage --branch-coverage` | Pass | 187 unit & widget tests passing across all features, unified DB/settings, and routing |
| `dart run tool/check_coverage.dart` | Pass | `song_loader` 81.2%, `lyrics_scroller` 87.7%, `preferences` 91.7%, `song_groups` 81.2%, `chordpro_editor` 85.8%, `song_charts` 87.5%, `metadata` 84.4%, `navigation` 100.0% (all ≥ 80%) |
| `flutter test integration_test/release_5_workflow_test.dart -d windows` | Pass | Exercises unified `BandMoleDatabase`, MusicBrainz search/review, attribution, fill-missing-first defaults, repeated `{composer}`/`{lyricist}` writes, SQLite offline cache fallback, and cancel safety |

---

## Resolved Findings

### R5-TD-01: Unified SQLite database (`bandmole.db`) and `AppSettingsRepository`
Resolved.
- Created [bandmole_database.dart](../lib/src/core/data/bandmole_database.dart) (`BandMoleDatabase`, schema v2) and [bandmole_database_provider.dart](../lib/src/core/providers/bandmole_database_provider.dart) (`_io.dart` / `_stub.dart`), consolidating all native feature persistence (`gigs`, `song_sets`, `gig_songs`, `repository_metadata`, `custom_directives`, `editor_metadata`, `editor_chord_palette`, `favorite_chord_charts`, `instrument_tunings`, `starter_chords`, `metadata_lookup_cache`, `metadata_work_credits_cache`, `filename_ignored_tokens`, and `app_settings`) into a single `bandmole.db` ready for atomic Release 6 import/export transactions.
- Added one-time automatic migration from legacy split databases (`bandmole_editor.db`, `bandmole_charts.db`, `bandmole_metadata_cache.db`) and legacy `SharedPreferences` keys, while keeping standalone repository constructors backward-compatible for isolated tests and isolating `flutter test` from the developer's AppData database.
- Extracted [app_settings_repository.dart](../lib/src/core/domain/app_settings_repository.dart) and [sqlite_app_settings_repository.dart](../lib/src/core/data/sqlite_app_settings_repository.dart) (`appSettingsRepositoryProvider`), migrating `MainView`, `PreferenceService` / `AppThemeNotifier`, `SongChartsController`, `SqliteChordProPreferencesRepository`, `AutoScrollableTextNotifier` (persisted default font size), and `MetadataPreferencesRepository` off direct `SharedPreferences` calls on native platforms.

### R5-TD-02: `MetadataReviewController` extraction, release-switch preservation, stale-response guard, and directive preview
Resolved.
- Extracted [metadata_review_controller.dart](../lib/src/features/metadata/presentation/providers/metadata_review_controller.dart) from [metadata_review_view.dart](../lib/src/features/metadata/presentation/views/metadata_review_view.dart).
- Fixed `selectRelease()` so changing a MusicBrainz release updates **only** `album` and `year`, preserving manual edits and checkbox selections on all other fields.
- Added monotonic `_lookupGeneration` / `_enrichmentGeneration` counters so stale async searches or work-credit fetches cannot overwrite newer selections.
- Added an inline **ChordPro directives to write** preview card (`metadata_directive_preview`) in `MetadataReviewView`.

### R5-TD-03: `MusicBrainzClient` retry-after resilience, LRU/TTL cache pruning, work-credits cache, and build-derived `User-Agent`
Resolved.
- [musicbrainz_client.dart](../lib/src/features/metadata/data/musicbrainz_client.dart) now supports bounded single-retry on HTTP `503`/`429` honoring `Retry-After` (clamped `1..5 s`, defaulting to `1500 ms`), derives its `User-Agent` version from `String.fromEnvironment('BANDMOLE_VERSION', defaultValue: '1.0.0')`, and reads runtime `baseUrl` and `rateLimitInterval` (floored at `>= 1000 ms`) from `MetadataPreferences`.
- [sqlite_metadata_cache_repository.dart](../lib/src/features/metadata/data/sqlite_metadata_cache_repository.dart) now enforces a bounded LRU cap (`defaultMaxEntries = 250` via `last_accessed_at`), supports `pruneExpired()`, and caches `recordingId -> composers/lyricists` independently in `metadata_work_credits_cache`.

### R5-TD-04: `ChordProMetadataMerger` UTF-8 BOM and `{meta: key: value}` fidelity
Resolved.
- [chordpro_metadata_merger.dart](../lib/src/features/metadata/domain/chordpro_metadata_merger.dart) now strips/preserves leading UTF-8 BOM (`\uFEFF`) so line-0 directives are matched and replaced without duplication, supports optional colons in `{meta: key: value}`, and provides `previewDirectives(...)`.

### R5-TD-05: Localized theme labels and `GigEditorDialog` hint
Resolved.
- Localized all `AppTheme` display labels (`Green Light`, `Green Dark`, `Blue Light`, `Blue Dark`) in [preferences_view.dart](../lib/src/features/preferences/presentation/views/preferences_view.dart) and the start-time hint (`gigStartTimeHint`) in [gig_editor_dialog.dart](../lib/src/features/song_groups/presentation/widgets/gig_editor_dialog.dart).

---

## Hard-Coded Values Migration Status

| Area | Status | Notes |
| --- | --- | --- |
| **Scattered `SharedPreferences` keys** | **Migrated to SQLite** | Stored in `bandmole.db` → `app_settings` via `SqliteAppSettingsRepository` (with legacy read-through migration and non-IO fallback). |
| **Editor default chord palette & custom chords** | **Migrated to SQLite** | Seeded into `editor_chord_palette` and persisted across restarts via `ChordProPreferencesRepository.loadChordPalette()` / `addChordToPalette()`. |
| **Metadata runtime config & ignored filename tokens** | **Migrated to SQLite** | `cacheTtlDays`, `confidentScoreThreshold`, `searchResultLimit`, `rateLimitMs` (`>= 1000 ms`), and `baseUrl` persisted in `app_settings`; `filename_ignored_tokens` seeded in SQLite and passed to `FilenameMetadataParser.parse(...)`. |
| **Performance reader default font size** | **Migrated to SQLite** | Persisted in `app_settings` (`reader_default_font_size`) and restored by `AutoScrollableTextNotifier`. |
| **Instrument tunings & starter chords** | **Seeded in SQLite** | `instrument_tunings` and `starter_chords` tables seeded and queryable on `BandMoleDatabase`; full alternate-tuning UI selector remains a future enhancement. |
| **Built-in chord shape catalog (`built_in_chord_library.dart`, 1,249 lines)** | **Deferred** | Keeping curated shapes compiled for zero-latency sync search; can move to a seeded `chord_library_shapes` table when user-editable custom chord shapes are introduced. |
| **App themes (`app_themes.dart`)** | **Localized; custom themes deferred** | Theme names are now localized in `PreferenceView`; custom user-authored stage themes remain a future enhancement. |
| **Code-only specs & invariants** | **Intentionally kept in code** | ChordPro 6.101 directives/aliases/CSS colors, 12-TET pitch-class math, supported file extensions, platform channel names, routes, and UI breakpoints. |

---

## Remaining External / Future Items

- **R5-TD-06 (`MainView` library controller extraction):** `MainView` still coordinates desktop/SAF directory picking alongside panel orchestration; extracting a `SongLibraryController` remains a clean future refactor ahead of Linux/Web targets.
- **Android 10+ physical/emulated device verification:** Live MusicBrainz HTTPS requests with `android.permission.INTERNET`, unified `bandmole.db` migration and mobile review layout, plus carried-forward Release 3 SAF write and Release 4 chart verification.
- **Live MusicBrainz WS/2 manual smoke test:** Automated tests mock HTTP to stay deterministic and offline; run a manual live query before public release.
- **Windows root `ExcludeSemantics` workaround:** Still tracked in [app.dart](../lib/src/app.dart) (`R3-TD-06`) pending an upstream Flutter SDK fix and later-phase screen-reader support.
