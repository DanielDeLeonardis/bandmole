# BandMole Test Suite Review & 90% Branch Coverage Plan

> Status: **Implemented & Verified on 2026-12-10.** All 4 implementation phases are complete: **253 / 253** unit/widget tests pass (**95.1%** aggregate tracked branch coverage; all 10 areas ≥ 90.6%; `app_localizations_en.dart` at **88.4%**), `tool/check_coverage.dart` now enforces the **90%** per-feature branch-coverage gate, all **6 Windows desktop integration suites** (`release_1`–`release_6`) pass on isolated unified `BandMoleDatabase` instances, and **5 latent production defects** surfaced during the audit and test expansion were fixed.

---

## 1. Executive Summary

BandMole's automated test suite provides strong foundational coverage across Releases 1–6 and UI Polish (`223 / 223` unit/widget tests passing, `85.7%` aggregate tracked branch coverage, `93.6%` line coverage, and all 10 areas passing the current `80%` gate in [tool/check_coverage.dart](../tool/check_coverage.dart)). Every `setSurfaceSize` override properly registers an `addTearDown` reset, and unit tests avoid silent platform skips.

However, a deep soundness review of all **45 test files** (`39` in `test/` + `6` in `integration_test/`) and the LCOV branch report (`coverage/lcov.info`) uncovered several high-value gaps:

1. **Test Soundness & Latent Production Defects:**
   - **Latent post-dispose crash:** `MetadataReviewController` calls `notifyListeners()` after `await` without a `_disposed` guard, and no test covers unmounting/disposing mid-async across `MetadataReviewView`, `ChartsPanelView`, `ChordProEditorView`, `DataTransferView`, or `AutoScrollableTextWidget`.
   - **Windows resource leaks:** Multiple SQLite tests leak temp directories or close DB handles inline instead of inside `addTearDown`, risking `PathAccessException` on Windows when assertions fail mid-test.
   - **Zero `AppLocalizations` delegates in widget tests:** Widget tests wrap views in bare `MaterialApp(home: ...)` without `AppLocalizations.localizationsDelegates`, testing the hand-written `EnglishAppLocalizations` fallback (`89.9%`) instead of the production-generated `AppLocalizationsEn` (`35.2%`).
   - **Weak / tautological assertions:** Several unit, widget, and integration tests assert conditions that were already true before the action (e.g., `release_3_workflow_test.dart` section reordering), tap controls with zero assertions, or use `throwsA(anything)`.
2. **Integration Test Soundness:**
   - `release_1_workflow_test.dart` is only a 31-line startup smoke test that never selects a library, loads a song, scrolls, or tests unavailable-root recovery.
   - `release_1..4` disable the unified `BandMoleDatabase` (`overrideWithValue(null)`), testing legacy split DBs or `SharedPreferences` instead of the real production `bandmole.db`.
   - `release_3..6` silently `return` (green pass!) on Android/iOS instead of using explicit skips or mobile-compatible `databaseFactorySqflitePlugin`.
3. **Path to ≥ 90% Branch Coverage:**
   - Across the 9 tracked areas currently below `90%`, the total combined deficit is only **`+143` covered branches**.
   - This review identifies **`+330+` high-value, genuinely testable branches** (error paths, multi-gig sorting, archive validation, metadata cache/controller races, compact toolbar overflow, and set-mode navigation) that lift **every single tracked area to ~92–100% branch coverage** without artificial/tautological tests.

---

## 2. Pre-Implementation Coverage Baseline (`coverage/lcov.info`)

Measured prior to implementation from `flutter test --coverage --branch-coverage` (`223 / 223` tests passing; see [Section 8](#8-verified-implementation-results-2026-12-10) for final verified post-implementation numbers):

| Area (`tool/check_coverage.dart`) | Current Branch Coverage | Line Coverage | Deficit for 90% | High-Value Testable Branches Identified | Projected Branch Coverage |
| --- | ---: | ---: | ---: | ---: | ---: |
| `core` | 112 / 131 (**85.5%**) | 303 / 336 (90.2%) | **+6** | +15 | ~96.9% |
| `song_loader` | 206 / 255 (**80.8%**) | 727 / 812 (89.5%) | **+24** | +25 functional (+7 unmount) | ~92.5% |
| `lyrics_scroller` | 342 / 389 (**87.9%**) | 1288 / 1354 (95.1%) | **+9** | +30 | ~95.6% |
| `preferences` | 25 / 28 (**89.3%**) | 166 / 172 (96.5%) | **+1** | +2 | 96.4% |
| `song_groups` | 346 / 423 (**81.8%**) | 1093 / 1216 (89.9%) | **+35** | +69 | ~98.1% |
| `chordpro_editor` | 340 / 394 (**86.3%**) | 1049 / 1087 (96.5%) | **+15** | +28 | ~93.4% |
| `song_charts` | 441 / 503 (**87.7%**) | 1339 / 1431 (93.6%) | **+12** | +40 | ~95.6% |
| `metadata` | 427 / 506 (**84.4%**) | 1424 / 1525 (93.4%) | **+29** | +60 | ~96.2% |
| `data_transfer` | 488 / 555 (**87.9%**) | 1362 / 1415 (96.3%) | **+12** | +46 | ~96.2% |
| `navigation` | 14 / 14 (**100.0%**) | 40 / 41 (97.6%) | **+0** | — | 100.0% |
| **Total (tracked)** | **2741 / 3198 (85.7%)** | **8791 / 9389 (93.6%)** | **+143** | **+322** | **~95.5%** |

### Untracked Files in `lib/` (Informational)
- `lib/src/app.dart`: `4 / 4` branches (**100.0%**)
- `lib/l10n/generated/app_localizations.dart`: `8 / 8` branches (**100.0%**)
- `lib/l10n/app_localizations_fallback.dart`: `286 / 318` branches (**89.9%**)
- `lib/l10n/generated/app_localizations_en.dart`: `112 / 318` branches (**35.2%**) — low specifically because widget tests omit `AppLocalizations.localizationsDelegates` (see **TS-04**).
- `lib/main.dart`: `0 / 1` branch (`runApp(const ProviderScope(child: MyApp()))` entrypoint only).
- Pure interface contracts, Freezed generated files, and conditional `*_stub.dart` Web fallbacks do not appear in VM LCOV because they contain no executable VM branches.

---

## 3. Unit & Widget Test Soundness Findings (`test/`)

### TS-01 (High): Missing Disposal / Unmount Lifecycle Coverage & Latent Production Defects
- **Latent crash in `MetadataReviewController`** ([metadata_review_controller.dart](../lib/src/features/metadata/presentation/providers/metadata_review_controller.dart#L147-L233)): Does not track `_disposed` yet calls `notifyListeners()` after `await` in `runLookup` (L183) and `selectCandidate` (L213, L231). Popping `MetadataReviewView` while a lookup or credit fetch is in flight will throw `A MetadataReviewController was used after being disposed`.
- **Latent cached-failure bug in `BandMoleDatabase`** ([bandmole_database.dart](../lib/src/core/data/bandmole_database.dart#L71-L91)): `_databaseFuture ??= _open()` permanently caches a failed `Future` if opening fails once instead of clearing `_databaseFuture` on error.
- **Zero unmount-mid-async tests** for `MetadataReviewView`, `ChartsPanelView` (pending 120 ms debounce timer + in-flight `initialize()`/`loadFavorites()`), `ChordProEditorView` (in-flight `_loadPreferences()`), `DataTransferView` (in-flight snapshot/export), and `AutoScrollableTextWidget` (disposed while `animateTo` or post-frame callback is pending).
- **Recommendation:** Add `_disposed` guards to `MetadataReviewController` (and reset `_databaseFuture` on open failure in `BandMoleDatabase`), then add deterministic `Completer`-based mid-async disposal tests for each controller/view.

### TS-02 (High): Leaked Temp Directories, Unclosed SQLite Handles, and Inline Teardowns
- [data_transfer_service_test.dart](../test/src/features/data_transfer/data/data_transfer_service_test.dart#L348): Tests at lines 348 and 497 call `createHarness()` (creating temp dirs and opening `BandMoleDatabase`) without registering `addTearDown`, leaking temp directories and SQLite handles on every test run.
- [sqlite_gig_repository_test.dart](../test/src/features/song_groups/data/sqlite_gig_repository_test.dart#L69-L83): Opens a `SqliteGigRepository` and never calls `close()`; lines 34, 38, 59, and 109 close inline rather than in `addTearDown`, risking Windows `PathAccessException` on locked `.db` files if an assertion fails mid-test.
- [sqlite_chordpro_preferences_repository_test.dart](../test/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository_test.dart#L34-L70), [bandmole_database_test.dart](../test/src/core/data/bandmole_database_test.dart#L30-L62), [metadata_data_test.dart](../test/src/features/metadata/data/metadata_data_test.dart#L344-L366), and [sqlite_chord_chart_favorites_repository_test.dart](../test/src/features/song_charts/data/sqlite_chord_chart_favorites_repository_test.dart#L35-L52): Intermediate DB handles are closed inline instead of via `addTearDown`.
- [main_view_test.dart](../test/src/features/song_loader/presentation/views/main_view_test.dart#L805): `tester.ensureSemantics()` is disposed inline at L879 rather than `addTearDown(semantics.dispose)`.
- **Recommendation:** Move cleanup (`db.close()`, `tempDir.delete(recursive: true)`) directly into test harness factories via `addTearDown`, and always pair `ensureSemantics()` with `addTearDown(semantics.dispose)`.

### TS-03 (High): Weak, Superficial, or Coverage-Only Assertions
- [main_view_test.dart](../test/src/features/song_loader/presentation/views/main_view_test.dart#L942-L963): Test named `"exposes the Charts panel tab in wide and narrow layouts"` only tests `Size(1280, 800)`—narrow layout is never tested.
- [main_view_test.dart](../test/src/features/song_loader/presentation/views/main_view_test.dart#L1135-L1161): Asserts `find.text('The song library is unavailable. Choose it again.')` without scoping to `find.byType(SnackBar)` (identical copy is used by the empty-state banner).
- [data_transfer_view_test.dart](../test/src/features/data_transfer/presentation/data_transfer_view_test.dart#L164-L168): Uses the same `data_transfer_export_status` key for both success and error assertions (L581) without checking status text or decoding the exported ZIP; lines 557–572 and 661–675 tap checkboxes/expansion tiles with **zero assertions**.
- [auto_scrollable_text_widget_test.dart](../test/src/features/lyrics_scroller/presentation/widgets/auto_scrollable_text_widget_test.dart#L53-L61): Verifies only notifier flags after `setIsScrolling(true)` without checking actual `ScrollPosition.pixels > 0`; lines 115–118 tap `song_chord_popover_favorite` with zero assertions on star state or persisted favorites.
- [gigs_panel_view_test.dart](../test/src/features/song_groups/presentation/views/gigs_panel_view_test.dart#L461-L520): `"SongView keeps a stable root when switching songs in a set"` pumps two separate `ProviderScope`/`MaterialApp`/`SongView` trees instead of updating props on one tree and verifying `Element`/`State` identity (`identical(...)`).
- [chordpro_editor_view_test.dart](../test/src/features/chordpro_editor/presentation/views/chordpro_editor_view_test.dart#L555-L571): Taps outline items on narrow layout without asserting that the editor cursor/selection actually jumped to the target line offset.
- [song_group_dialogs_test.dart](../test/src/features/song_groups/presentation/widgets/song_group_dialogs_test.dart#L18-L75): Discards `showDialog<String>` return value on create/validate and never submits the rename dialog.
- [chord_chart_search_service_test.dart](../test/src/features/song_charts/domain/chord_chart_search_service_test.dart#L187-L189): Calls `clearCache()` with zero assertions verifying cache reset/eviction.
- [data_transfer_service_test.dart](../test/src/features/data_transfer/data/data_transfer_service_test.dart#L691) & [sqlite_gig_repository_test.dart](../test/src/features/song_groups/data/sqlite_gig_repository_test.dart#L106): Uses `throwsA(anything)` instead of concrete exception types (`FileSystemException`, `DatabaseException`, `FormatException`), which could mask unrelated runtime errors.
- **Recommendation:** Strengthen every assertion listed above to verify concrete behavioral outcomes, rendered text/widget types, persisted state, and specific exception types.

### TS-04 (High): Missing `AppLocalizations.localizationsDelegates` in Widget Tests
- **0 occurrences** of `localizationsDelegates` exist across `test/` and `integration_test/`.
- Almost every widget test wraps widgets in bare `MaterialApp(home: ...)` (14 tests in `widget_test.dart`, 13 in `main_view_test.dart`, all 8 in `gigs_panel_view_test.dart`, all 9 in `chordpro_editor_view_test.dart`, all tests in `charts_panel_view_test.dart`, `metadata_review_view_test.dart`, `data_transfer_view_test.dart`, `auto_scrollable_text_widget_test.dart`, `song_text_renderer_test.dart`, and `song_group_dialogs_test.dart`).
- Because production widgets fall back to `EnglishAppLocalizations()` when delegates are absent, `lib/l10n/generated/app_localizations_en.dart` sits at **35.2%** coverage and drift between `app_en.arb` and `app_localizations_fallback.dart` goes undetected.
- **Recommendation:** Create a shared `pumpLocalizedApp` / `buildTestApp` helper in `test/helpers/test_app.dart` that configures `AppLocalizations.localizationsDelegates` and `AppLocalizations.supportedLocales` by default, and add a focused parity unit test asserting `AppLocalizationsEn` matches `EnglishAppLocalizations` on key strings.

### TS-05 (Medium): Flakiness, Arbitrary Timing Waits, and Shared Mutable State
- [main_view_test.dart](../test/src/features/song_loader/presentation/views/main_view_test.dart#L930-L933): Uses `await Future<void>.delayed(const Duration(milliseconds: 50))` inside `tester.runAsync(...)` to wait for disk I/O—race-prone on loaded CI runners.
- [main_view_test.dart](../test/src/features/song_loader/presentation/views/main_view_test.dart#L61): Contains ~20 hardcoded `tester.pump(const Duration(milliseconds: 100/400/500))` calls; [data_transfer_view_test.dart](../test/src/features/data_transfer/presentation/data_transfer_view_test.dart#L231) has 5 hardcoded `pump(250ms)` waits; [charts_panel_view_test.dart](../test/src/features/song_charts/presentation/views/charts_panel_view_test.dart#L108) hardcodes `pump(160ms)` coupled to the 120 ms debounce instead of passing `searchDebounce: Duration.zero` (except in dedicated debounce tests).
- [metadata_review_view_test.dart](../test/src/features/metadata/presentation/metadata_review_view_test.dart#L81) & [metadata_data_test.dart](../test/src/features/metadata/data/metadata_data_test.dart#L75): Rely on wall-clock `DateTime.now()` instead of an injected clock.
- [io_song_library_scanner_test.dart](../test/src/features/song_loader/data/io_song_library_scanner_test.dart#L12): Hardcodes `'Z:/non_existent_bandmole_dir_xyz'` instead of deriving a missing child inside `Directory.systemTemp`.
- [sqlite_chord_chart_favorites_repository_test.dart](../test/src/features/song_charts/data/sqlite_chord_chart_favorites_repository_test.dart#L11-L13): Shares a mutable `ChordChartSearchService()` with internal LRU cache across tests; [auto_scrollable_text_widget_test.dart](../test/src/features/lyrics_scroller/presentation/widgets/auto_scrollable_text_widget_test.dart#L13-L89) omits `SharedPreferences.setMockInitialValues({})` in `setUp`.
- **Recommendation:** Replace fixed sleeps with deterministic `Completer` / `pumpUntilFound` helpers, inject clocks where TTLs are tested, initialize mocks in `setUp`, and derive temp/missing paths from `Directory.systemTemp`.

### TS-06 (Medium): Over-Mocking and Bypassing Real UI Wiring
- [main_view_test.dart](../test/src/features/song_loader/presentation/views/main_view_test.dart#L1198-L1213): `_FakeSongRepository.loadSong(SongFile file)` ignores the `file` parameter and returns a mutable `songToLoad`, masking potential bugs where `MainView` passes the wrong `SongFile`.
- [main_view_test.dart](../test/src/features/song_loader/presentation/views/main_view_test.dart#L628-L843): Several tests reach into `ProviderScope.containerOf(...)` to invoke `gigsControllerProvider` and `songLoaderControllerProvider` directly instead of driving the UI, bypassing widget callback wiring.
- [data_transfer_view_test.dart](../test/src/features/data_transfer/presentation/data_transfer_view_test.dart#L105): `_MemoryStagedImport.rollback()` is an empty no-op, so view-level rollback failures cannot be caught.
- **Recommendation:** Key `_FakeSongRepository` by `Map<String, Song>` (`songsByPath`), drive set selection via UI taps in widget tests, and record `rollbackCount` / restore state in `_MemoryStagedImport`.

### TS-07 (Medium): Duplicated Fakes, Monolithic Tests, and Brittle Finders
- **Duplicated test doubles (no `test/helpers/` module):** `_MemoryGigRepository` (4 copies), `_FakeSongRepository` (5 copies), `_StubRemoteSource` / `_MemoryCache` (2 copies), `_FakeAndroidSafLibrary` (2 copies), `_RecordingSongStore` (2 copies), and `_FakeScanner` (2 copies).
- **Duplicate test cases:** [gigs_controller_test.dart](../test/src/features/song_groups/presentation/providers/gigs_controller_test.dart#L243-L293) and lines 344–419 duplicate invalid-ID/index tests; [song_library_test.dart](../test/src/features/song_loader/domain/song_library_test.dart#L8-L39) duplicates [io_song_library_scanner_test.dart](../test/src/features/song_loader/data/io_song_library_scanner_test.dart#L10-L33).
- **Monolithic `testWidgets` blocks:** 120–193 line tests bundling 7–12 unrelated scenarios (`charts_panel_view_test.dart:86-224`, `data_transfer_view_test.dart:527-719`, `chordpro_editor_view_test.dart:220-340, 503-636`, `gigs_panel_view_test.dart:341-459`, `metadata_review_view_test.dart:389-473, 599-680`).
- **Brittle finders:** Bare numeric text finders (`find.text('8', skipOffstage: false)`) and index-based `TextFormField.first` / `ListTile.last` finders that break on layout tweaks.
- **Recommendation:** Extract shared fakes and `buildTestApp` into `test/helpers/`, split monolithic tests into focused single-behavior tests, deduplicate overlapping tests, and use stable `ValueKey`s.

### TS-08 (High): Missing Behavioral, Concurrency, and Invariant Tests
- **Release 4 invariant gap:** Zero widget test verifies that **tap-to-inspect chord popovers are disabled while auto-scrolling** in `AutoScrollableTextWidget`.
- **Concurrency & race gaps:**
  - `MetadataReviewController`: zero dedicated unit tests (overlapping `runLookup` `_lookupGeneration` guard, candidate-switch `_enrichmentGeneration` guard).
  - `SongChartsController`: zero dedicated unit tests (mid-flight instrument switch during `loadFavorites`, corrupt stored instrument recovery).
  - `SongLoaderController`: no test for out-of-order overlapping `pickAndLoadSong` calls.
  - `RequestRateLimiter`: only sequential `await` tested—no concurrent `Future.wait(...)` queue serialization or error-recovery test.
- **Error & boundary gaps:**
  - `BandMoleDatabase`: no v1→v2 `onUpgrade` test, no second-open migration idempotency test.
  - `GigsController`: no repository `saveGig`/`deleteGig` failure handling test, no test for deleting the currently open set-mode gig.
  - `AutoScrollableTextNotifier`: tests lower font-size bound (`8.0`) but never tests upper bound or `setPositionState(screenOffset: 0, screenMaxExtent: 0)`.
  - `ArchivePathValidator`: missing tests for Windows reserved filenames (`CON.chopro`, `NUL.txt`), trailing dots/spaces, UNC paths, and mixed backslash traversal (`sub\..\..\a.chopro`).
  - `DataTransferService`: missing granular partial-subset import test, 0-item empty archive import test, and null/empty `rootDirectory` song import test.
  - `MusicBrainzClient`: missing tests for malformed JSON on HTTP 200, HTTP 429, non-integer `Retry-After`, and `/work/{id}` error handling.

---

## 4. Integration Tests & CI Workflow Audit (`integration_test/` & `.github/workflows/quality.yml`)

### IT-01 (High): Release 1 Integration Test Is Only a Minimal 31-Line Smoke Check
- [release_1_workflow_test.dart](../integration_test/release_1_workflow_test.dart) only boots `MyApp`, checks 2 tooltips, sends two `Tab` keys, and asserts `find.byType(TextField)` exists.
- It does **not** exercise selecting a library folder, scanning nested subfolders, opening/rendering a song in `SongView`, auto-scrolling, toggling Light/Dark mode from the top toolbar, recovering from a missing/unavailable persisted root folder, or reloading persisted expanded folders / selected song from SQLite.
- **Recommendation:** Expand `release_1_workflow_test.dart` to execute the full Release 1 end-to-end journey on a real temporary folder and unified `BandMoleDatabase`, including unavailable-root recovery and theme toggling.

### IT-02 (High): Silent False-Green Skips on Android/iOS (`release_3`–`release_6`)
- [release_3_workflow_test.dart](../integration_test/release_3_workflow_test.dart#L27), [release_4_workflow_test.dart](../integration_test/release_4_workflow_test.dart#L24), [release_5_workflow_test.dart](../integration_test/release_5_workflow_test.dart#L78), and [release_6_workflow_test.dart](../integration_test/release_6_workflow_test.dart#L31) all start with `if (Platform.isAndroid || Platform.isIOS) return;`.
- Running any of these on an Android device/emulator reports a **passing green test** while executing **0 assertions**.
- **Recommendation:** Support `databaseFactorySqflitePlugin` on Android/iOS (as `release_2_workflow_test.dart` already does) where the flow is cross-platform, or pass `skip: Platform.isAndroid || Platform.isIOS` with a clear reason so skipped tests are explicitly reported rather than silently green.

### IT-03 (High): `release_1`–`release_4` Bypass Production Unified `BandMoleDatabase`
- `release_1`, `release_2`, `release_3`, and `release_4` override `bandMoleDatabaseProvider.overrideWithValue(null)`—causing them to test legacy split DBs (`gigs.db`, `editor.db`, `charts.db`) or `SharedPreferences` instead of the unified `bandmole.db` shipped in production.
- Worse, `release_3_workflow_test.dart` injects `_MemoryGigRepository` instead of SQLite, so gig broken-link persistence after editor save is never verified against SQLite.
- **Recommendation:** Use a shared isolated temp-file `BandMoleDatabase` helper across all 6 integration tests (`release_1`–`release_6`) so every integration test exercises real production SQLite wiring while staying 100% isolated from the host machine's `%APPDATA%/bandmole.db`.

### IT-04 (High): Tautological & Missing Assertions in `release_3` and `release_4`
- [release_3_workflow_test.dart](../integration_test/release_3_workflow_test.dart#L148-L158): After tapping `section_down_0` to move Verse below Chorus, the test asserts `contains('{start_of_chorus}\n[G]World\n{end_of_chorus}')`—which was **already present before the tap**! It never checks `text.indexOf('{start_of_chorus}') < text.indexOf('{start_of_verse}')`.
- [release_4_workflow_test.dart](../integration_test/release_4_workflow_test.dart#L146-L147): Sends one `LogicalKeyboardKey.tab` event and makes **zero assertions** about focus movement or keyboard shortcuts (`Ctrl+F`, `Alt+1/2/3`, `Esc`).
- **Recommendation:** Fix the section-order assertion in `release_3` to verify actual order inversion, and verify real keyboard shortcut outcomes in `release_4`.

### IT-05 (Medium): Missing Core End-to-End Journeys in `release_2` and `release_4`
- [release_2_workflow_test.dart](../integration_test/release_2_workflow_test.dart#L59): Wraps `MainView` in a bare `MaterialApp(home: MainView(...))` instead of `MyApp()` (skipping `GoRouter`, `AppLocalizations`, and root `AppTheme`), and omits **Set Mode locking** (locked Songs panel/tabs, contextual **Close set** button visibility, cross-set Previous/Next navigation) and **broken-link relinking**.
- [release_4_workflow_test.dart](../integration_test/release_4_workflow_test.dart): Omits **Left-handed mode** persistence, **All instruments** favorites view, the **ChordPro Editor `{define}` chart picker**, and **tap-to-inspect chord popovers** in `SongView`.
- **Recommendation:** Boot `MyApp` (or full localized router) in `release_2` and cover Set Mode + `Close set` + relinking; add Left-handed toggle and editor/performance chart integration checks to `release_4`.

### IT-06 (Medium): Silent Polling Loop Exits & Redundant `ensureSemantics`
- `release_3`, `release_4`, `release_5`, and `release_6` repeat `for (var attempt = 0; attempt < 50; attempt++)` polling loops that silently exit on timeout rather than throwing a descriptive `TestFailure` (unlike `_waitForFinder` in `release_2`).
- `release_3_workflow_test.dart:76` calls `tester.ensureSemantics()` even though Windows wraps `MaterialApp.router` in `ExcludeSemantics`.
- **Recommendation:** Extract a shared `integration_test/helpers/integration_test_helpers.dart` with `waitUntil(...)` (failing fast with diagnostics), `waitForFinder(...)`, and `createIsolatedBandMoleDb(...)`, and remove the unused `ensureSemantics()` call in `release_3`.

### IT-07 (Medium): Coverage Gate & CI Workflow Alignment
- [tool/check_coverage.dart](../tool/check_coverage.dart#L63) currently enforces `80%` branch coverage. Once Phase 2 lands, update the threshold to `90%` (and print `hit/found` counts alongside percentages for immediate debugging in CI logs).
- [.github/workflows/quality.yml](../.github/workflows/quality.yml#L18) runs `dart analyze` (whereas `flutter analyze --no-pub` has proven more consistent with Flutter SDK rules on Windows) and runs all 6 Windows integration tests sequentially without explicit job timeout or failure-log summary.
- **Recommendation:** Upgrade `tool/check_coverage.dart` to enforce `90%` with per-area `hit/found` output and optional `--threshold` CLI flag, and align CI analysis/integration diagnostics in `.github/workflows/quality.yml`.

---

## 5. File-by-File Roadmap to ≥ 90% Branch Coverage

Every area below 90% can comfortably reach **~92–98% branch coverage** (providing a safety buffer above 90%) purely through high-value behavioral tests. Genuinely unreachable or native-OS-dialog branches are explicitly excluded so coverage gains reflect real product behavior.

### 5.1 `core` — Currently 112/131 (85.5%, need `+6`; target `+15` → ~96.9%)
| Source File | Missed Lines | High-Value Tests to Add | Gain |
| --- | --- | --- | ---: |
| `lib/src/core/data/bandmole_database.dart` | 81, 87, 231, 316, 377, 436, 439 | Pre-create v1 DB missing `last_accessed_at` and open with v2 (`onUpgrade` + `_ensureColumn` `ALTER TABLE`, L81/L231); reopen DB to verify migration idempotency (L316); corrupt legacy `bandmole_editor.db` tolerance (L377); `close()` before `.database` (L436) and `close()` after failed open (L439). | +6–7 |
| `lib/src/core/data/sqlite_app_settings_repository.dart` | 95, 117, 139, 155, 170 | Failing `openDatabase` fallback on `setBool`/`setInt`/`setDouble`/`setStringList` (L95/117/139/170); malformed JSON string in `app_settings` for `getStringList` (L155). | +5 |
| `lib/src/core/widgets/fretboard_diagram_painter.dart` | 14, 22, 143 | `FretboardBarreSpec` `==`/`hashCode` (L14/22); paint out-of-range barre (`relativeFret: 0` and `99`, L143). | +3 |
| `lib/src/core/providers/app_settings_provider.dart` | 12 | `ProviderContainer` with real temp `bandMoleDatabaseProvider` exercising `setString`/`getString`. | +1 |

*Skip as platform-gated/unreachable:* `bandmole_database_provider_io.dart` L21, L32 (`FLUTTER_TEST` guard); `fretboard_diagram_painter.dart` L190 (mathematically unreachable because `fretCount = max(highestRelative, 5)`).

### 5.2 `song_loader` — Currently 206/255 (80.8%, need `+24`; target `+28–32` → ~92.5%)
| Source File | Missed Lines | High-Value Tests to Add | Gain |
| --- | --- | --- | ---: |
| `lib/src/features/song_loader/presentation/views/main_view.dart` | 126, 167, 210, 218–220, 352, 442, 485, 487, 498, 502, 512, 516, 631, 633, 774, 907–915 | Wide-viewport song selection (`_widePanelTabController.animateTo(0)`, L167); scan warnings SnackBar (L210); `PlatformException` unavailable SnackBar + `_isRootUnavailable` (L218–220); search clear button (L631/633); Next/Previous gig song buttons + boundaries (L498/502/512/516); broken gig song `_resolveFullPath` with and without `_rootDir` (L485/487); narrow toolbar overflow menu actions (`folder`, `new`, `edit`, `metadata`, `backup`, L907–915); cancelled metadata review return (L126); empty relative-path segment guard (L352); add-song with null set (L442); root path `'/'` display name (L774). | +22 |
| `lib/src/features/song_loader/presentation/views/main_view.dart` (async unmount) | 99, 140, 150, 184, 284, 750, 760 | `Completer`-driven unmount-while-pending tests for `_loadPersistedState`, `_pickLibraryRoot`, `_openEditor`, `_openMetadataImport`, and `_refreshAfterDataImport` (ensures zero post-dispose `setState` crashes). | +5–7 |
| `lib/src/features/song_loader/data/io_song_library_scanner.dart` | 18 | Scan `content://tree/test` via mocked SAF `MethodChannel`. | +1 |
| `lib/src/features/song_loader/presentation/providers/song_repository_provider_io.dart` | 11 | Read `songRepositoryProvider` in a `ProviderContainer`. | +1 |
| `lib/src/features/song_loader/data/unsupported_song_file_picker.dart` | 7 | Verify `UnsupportedSongFilePicker().pickSongFile()` throws `UnsupportedError`. | +1 |

*Skip as platform-gated/unreachable:* `main_view.dart` L294/296/304 (real native Win32/SAF dialogs) and disabled-button/dead guards (L89, 115, 232, 241, 317, 377); `song_library_directory_picker.dart` L13/18/23 & `windows_song_file_picker.dart` L20 (real Win32 dialogs); `song_repository_impl.dart` L36 (`allowMalformed: true` never throws).

### 5.3 `lyrics_scroller` — Currently 342/389 (87.9%, need `+9`; target `+25–30` → ~95%)
| Source File | Missed Lines | High-Value Tests to Add | Gain |
| --- | --- | --- | ---: |
| `lib/src/features/lyrics_scroller/domain/song_formatting.dart` | 800, 803, 816, 832, 846, 853, 858, 865, 883, 911, 965, 971–972, 976–977, 981, 1168, 1192, 1196, 1198 | Keyboard/piano & unknown instrument selectors (`-banjo`); `{diagrams: top}`; invalid `{textsize:}` / `0%` / `-4pt`; 8-digit ARGB `#80FF0000`; empty `{define:}` and `{define: C2 copyall C display "C major" diagram off format foo}`; whitespace-only chord brackets `[   ]`. | +20 |
| `lib/src/features/lyrics_scroller/presentation/widgets/song_text_renderer.dart` | 418, 503, 622, 624, 626, 628, 630 | `_KeyboardDiagramPainter.shouldRepaint`; single-column fallback in `_WideSongLayout`; default localized section labels (`bridge`, `intro`, `outro`, `grid`/`tab`, freeform). | +7 |
| `lib/src/features/lyrics_scroller/presentation/widgets/auto_scrollable_text_widget.dart` | 130, 215, 318–319 | Tap unparseable chord `[N.C.]` (no popover); user drag stops active auto-scroll (`UserScrollNotification`); jump-to-end then toggle scroll (`remaining <= 0`); plus Release 4 invariant test that chord popovers do not open while scrolling. | +4 |
| `lib/src/features/lyrics_scroller/presentation/views/song_view.dart` | 55, 63, 481 | Transpose-down and reset-transpose button taps; short wide viewport (`maxHeight < 340`) scrollable side rail. | +3 |

### 5.4 `preferences` — Currently 25/28 (89.3%, need `+1`; target `+2` → 96.4%)
| Source File | Missed Lines | High-Value Tests to Add | Gain |
| --- | --- | --- | ---: |
| `lib/src/features/preferences/presentation/views/preferences_view.dart` | 173, 176 | Pump `PreferenceView` inside plain `MaterialApp` (no `GoRouter`) and tap `pref_open_data_transfer` to verify `Navigator.push` fallback to `DataTransferView`. | +2 |

### 5.5 `song_groups` — Currently 346/423 (81.8%, need `+35`; target `+55–65` → ~95–97%)
| Source File | Missed Lines | High-Value Tests to Add | Gain |
| --- | --- | --- | ---: |
| `lib/src/features/song_groups/presentation/providers/gigs_controller.dart` | 86, 88, 96, 104, 109, 113–114, 124, 132, 136, 140–141, 332, 345, 379, 413, 435, 480, 527, 555, 607, 637–638, 648–649, 709, 728, 733, 765, 769 | Seed **2 gigs** (`"Beta"` & `"Alpha"`) before `updateGig`/`addSet`/`renameSet`/`deleteSet`/`reorderSets`/`addSongToSet`/`removeSongFromSet`/`reorderSongsInSet`/`moveSong`/`relinkSong`/`deleteGig` (hits all alphabetical sort comparators + remaining-gig selection); `activeSong`/`canNavigateNext`/`canNavigatePrevious`/`navigateToNextSong`/`navigateToPreviousSong` across out-of-range, intra-set, and empty-set-skipping cases. | +30 |
| `lib/src/features/song_groups/presentation/views/gigs_panel_view.dart` | 64–65, 90, 116, 142, 170, 193, 199–200, 218, 245, 280, 420, 431, 449, 537, 561 | `didUpdateWidget` on changed `rootDirectory`/`librarySongs`; UI duplicate-error SnackBars (create/edit gig, add/rename set, add/relink song); delete set on 2-set gig; switch gig via dropdown; tap Move Song Up/Down, Remove Song, and Move Set Down. | +17 |
| `lib/src/features/song_groups/presentation/widgets/gig_editor_dialog.dart` | 48, 56–57, 106, 129, 165 | Pick & clear gig date via `showDatePicker`; blank-title validation error; Cancel button. | +6 |
| `lib/src/features/song_groups/data/sqlite_gig_repository.dart` | 115, 121, 135, 263 | Malformed legacy JSON (`'{}'` and `'[123]'`); already-migrated skip; `close()` before open. | +4 |
| `gig.dart`, `song_set.dart`, `song_group_utils.dart`, `gig_repository_provider.dart` | 13 lines total | `allSongs`, `==`/`hashCode` edge cases, `SongGroupException.toString()`, `areTitlesEqual`, `validateSetTitle('   ', [])`, `bandMoleDatabaseProvider` override & default in-memory `saveGig`/`deleteGig`. | +13 |

### 5.6 `chordpro_editor` — Currently 340/394 (86.3%, need `+15`; target `+24–28` → ~93%)
| Source File | Missed Lines | High-Value Tests to Add | Gain |
| --- | --- | --- | ---: |
| `lib/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart` | 67–68, 116, 178, 187, 222, 227, 306, 308 | Migration failure cleanup (L67–68); already-migrated skip (L116); empty `editor_chord_palette` defaults fallback (L178); blank/bracket-only `addChordToPalette(' [] ')` on SQLite & SharedPrefs (L187, L306, L308); `close()` on shared & unopened standalone repos (L222, L227). | +9 |
| `lib/src/features/chordpro_editor/domain/chordpro_document.dart` | 319, 331, 341, 397, 412, 444, 598 | Unclosed verse + blank line before chorus; `document.preview`; `moveSection` with trailing lines; `{soc-guitar}`/`{c-guitar}` alias selector stripping; ambiguous single-letter `'A'` line in `convertDetailed`; heading + trailing blank lines at EOF. | +7 |
| `lib/src/features/chordpro_editor/presentation/widgets/chordpro_editor_dialogs.dart` | 31, 35, 82, 109 | Keyboard `TextInputAction.done` submit & Cancel button for `CustomChordDialog` and `CustomDirectiveDialog`. | +4 |
| `lib/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart` | 228, 247, 260, 306, 521, 537, 558, 609–610, 619 | Cancel custom chord/directive/charts-picker/metadata-review dialogs; duplicate song-local directive rejection; `fileAlreadyExists` error localization when `overwrite: true`; `Meta+S` shortcut; system back `Navigator.maybePop` dirty guard (`PopScope`). | +9 |
| `lib/src/features/chordpro_editor/presentation/providers/chordpro_preferences_provider_io.dart` | 16 | Read provider with non-null `bandMoleDatabaseProvider` override. | +1 |

### 5.7 `song_charts` — Currently 441/503 (87.7%, need `+12`; target `+30–40` → ~94–95%)
| Source File | Missed Lines | High-Value Tests to Add | Gain |
| --- | --- | --- | ---: |
| `lib/src/features/song_charts/presentation/providers/song_charts_controller.dart` | 48, 61, 64, 140, 144, 172, 201, 213, 235, 280 | Dedicated controller unit test covering: `visibleCharts` favorites+query filter, `favoriteForChord` normalized match, `initialize()` persisted instrument + throwing settings, mid-flight instrument switch stale-favorites discard (`Completer`), throwing `setInstrument`/`setLeftHanded`, clearing `showAllInstrumentsFavorites`, and unfavoriting via `toggleFavorite`. | +10 |
| `lib/src/features/song_charts/presentation/views/charts_panel_view.dart` | 63, 68, 124, 126, 128, 134, 138, 182, 190, 202, 409 | Explicit 50 ms debounce timer test; voicing labels (`openRock`, `openSlash`, `compactOpen`, `slashVoicing`, `inversion`); `Ctrl+F`, `Alt+1`, `Alt+3` keyboard shortcuts; favorites-only with non-matching query (`charts_no_results`). | +11 |
| `lib/src/features/song_charts/domain/parsed_chord.dart` | 235, 253, 394, 402, 413, 416, 421, 427 | Parse `'C-'`, `'Cmaj#11'`, `'C7b11'`, `'C7#13'`, `'Cm(maj7)'`, `'Cm(maj9)'`, `'Cm(maj11)'`, `'Cm(maj13)'`. | +8 |
| `lib/src/features/song_charts/domain/built_in_chord_library.dart` | 1087, 1096, 1106–1107, 1114, 1119–1120, 1128–1131 | Lookup `F#sus4` (guitar barre), `Bb` (ukulele barre), `Cdim7`, `C9`, `E7#9`, `C/E`, `F#maj13`. | +8 |
| `lib/src/features/song_charts/domain/chord_chart.dart` & `chord_chart_search_service.dart` | 107, 114, 259, 281, 286, 304; 126, 147 | `toJson`/`fromJson` with barres & `voicingFret`; `fretSpan == 0` on single-fret voicing; `maxCacheEntries: 0` and score tie-break sorting. | +8 |

### 5.8 `metadata` — Currently 427/506 (84.4%, need `+29`; target `+50–60` → ~94–96%)
| Source File | Missed Lines | High-Value Tests to Add | Gain |
| --- | --- | --- | ---: |
| `lib/src/features/metadata/presentation/providers/metadata_review_controller.dart` | 64, 123–124, 126, 129, 152, 168, 188, 207, 241, 268, 285, 292–293, 295, 307, 356 | Dedicated controller unit test: custom & throwing `loadIgnoredTokens`; empty query; overlapping `runLookup` stale guard; out-of-range `selectCandidate` & overlapping `enrichCandidateCredits` stale guard; `selectRelease` before selection & null-year release deselect; `updateFieldInput` clear, `setFieldSelected`, `toggleOverwriteAll(false)`, composer-only credit enrichment; plus post-dispose safety test after adding `_disposed` guard. | +18 |
| `lib/src/features/metadata/domain/metadata_lookup_service.dart` | 48, 91, 132, 146, 148, 156, 158, 172, 191, 203, 241, 260–261 | Cache `get`/`put` throws; generic remote error (`status == error`); `enrichCandidateCredits` edge cases (empty ID, already-populated, cached empty, throwing cache/remote); `autoEarliest` & `autoBestMatch` null-year tie-breaks. | +13 |
| `lib/src/features/metadata/data/sqlite_metadata_cache_repository.dart` | 122, 203, 208, 255, 283, 287, 290, 303, 320, 327, 329–330 | SQLite `maxEntries: 0`, `close()` on shared/unopened repo; `SharedPreferencesMetadataCacheRepository` `putWorkCredits`/`getWorkCredits`, corrupt/missing `cachedAt`, and `pruneExpired` with corrupt entries. | +12 |
| `lib/src/features/metadata/data/musicbrainz_client.dart` | 146, 154–155, 166, 170, 207, 211, 248, 270, 274, 305 | `SocketException` vs `FormatException` offline classification; invalid `Retry-After` header (`abc`/`0`); malformed non-map / missing-id entries in recordings, artist-credit, releases, and relations JSON. | +11 |
| `lib/src/features/metadata/presentation/views/metadata_review_view.dart` & `chordpro_metadata_merger.dart` | 145, 151, 208, 220, 232, 267, 525, 620, 623; 39, 155, 218, 221 | Empty search, 0-fields Apply SnackBar, keyboard submit on title/artist/release, `LinearProgressIndicator` while loading, checkbox toggle, `Ctrl+F`/`Esc`; blank `{artist:   }`, invalid `{meta: bad}`, clearing sole directive. | +13 |

### 5.9 `data_transfer` — Currently 488/555 (87.9%, need `+12`; target `+35–46` → ~94–96%)
| Source File | Missed Lines | High-Value Tests to Add | Gain |
| --- | --- | --- | ---: |
| `lib/src/features/data_transfer/domain/bandmole_archive_codec.dart` | 118, 221, 260, 339, 360, 368, 376, 388, 396, 404, 416, 425, 432, 463, 473, 481 | ZIP directory entry (`!file.isFile`); `maxUncompressedBytes` exceeded; invalid gig song path warning; malformed/wrong-type JSON in `gigs.json`, `favorites.json`, `custom_directives.json`, `editor_chords.json`, and `settings.json`. | +16 |
| `lib/src/features/data_transfer/data/data_transfer_service.dart` | 230, 250, 313, 346, 362, 379, 391, 394, 407, 472, 609, 624, 716, 721, 731, 860 | Granular partial selection across all categories; empty selection; `ConflictDecision.cancel` on favorite, setting, and song conflicts; identical setting silent skip; invalid/empty gig song path `isBroken` recalculation; SQLite import with custom `editorChordsToWrite`; fallback `hintDismissedKey` write. | +16 |
| `lib/src/features/data_transfer/presentation/views/data_transfer_view.dart` | 88–90, 123, 142, 149, 159, 216, 439, 555, 604 | `loadExportSnapshot` error card; in-flight `data_transfer_export_progress` + export error card; archive picker cancel (`null`), `ArchiveValidationException`, and generic error; `executeImport` error card; identical-songs-skipped summary notice; import tree checkbox toggle. | +11 |
| `lib/src/features/data_transfer/domain/data_transfer_models.dart` | 79, 104, 138 | Non-int `schemaVersion`, non-string `entityTypes` entry, `ExportableSongEntry.displayName`. | +3 |

---

## 6. Recommended Implementation Phases

### Phase 1 — Test Soundness, Lifecycle Safety & Shared Helpers
1. Fix the two latent defects surfaced by the audit:
   - Add `_disposed` guard to `MetadataReviewController` before async `notifyListeners()`.
   - Clear `_databaseFuture` on `_open()` failure in `BandMoleDatabase`.
2. Create `test/helpers/` with:
   - `test_app.dart` (`buildTestApp` / `buildTestRouterApp` configuring `AppLocalizations.localizationsDelegates` & `supportedLocales`).
   - `fake_repositories.dart` consolidating the 6 duplicated fakes (`_MemoryGigRepository`, path-keyed `_FakeSongRepository`, `_StubRemoteSource`, `_MemoryCache`, `_FakeAndroidSafLibrary`, `_RecordingSongStore`, rollback-recording `_MemoryStagedImport`).
   - `async_test_helpers.dart` (`pumpUntilFound` / `waitUntil` replacing fixed sleeps).
3. Fix all leaked temp directories, inline `db.close()` / `semantics.dispose()` calls, weak/zero-assertion tests (**TS-02**, **TS-03**, **TS-05**, **TS-06**), and duplicate tests (**TS-07**).

### Phase 2 — Branch Coverage Expansion to ≥ 90% & Gate Upgrade
1. Execute the Section 5 file-by-file test additions in priority order:
   - Quick wins: `preferences` (+2), `core` (+15), `lyrics_scroller` (+30), `data_transfer` (+46), `song_charts` (+40).
   - Medium deficits: `chordpro_editor` (+28), `metadata` (+60).
   - Largest deficits: `song_groups` (+69) and `song_loader` (+28–32).
2. Add the missing behavioral/concurrency/invariant tests from **TS-08** (popover disabled while scrolling, concurrent `RequestRateLimiter`, `ArchivePathValidator` Windows reserved names, `GigsController` failure rollback).
3. Update [tool/check_coverage.dart](../tool/check_coverage.dart) to enforce **90.0%** per area (printing `hit/found` counts alongside percentages).

### Phase 3 — Integration Suite Hardening
1. Create `integration_test/helpers/integration_test_helpers.dart` providing `createIsolatedBandMoleDb()`, `waitUntil()` (failing fast with clear messages), and `waitForFinder()`.
2. Migrate `release_1`–`release_4` off `bandMoleDatabaseProvider.overrideWithValue(null)` (and `_MemoryGigRepository` in `release_3`) onto isolated unified `BandMoleDatabase` instances.
3. Expand `release_1_workflow_test.dart` (folder pick, scan, song load/scroll, Light/Dark toggle, unavailable-root recovery), expand `release_2_workflow_test.dart` (full `MyApp`, Set Mode locking, `Close set`, cross-set nav, relink), fix the tautological section-reorder check in `release_3_workflow_test.dart`, expand `release_4_workflow_test.dart` (keyboard assertion, Left-handed mode, chord popover), and replace silent `if (Platform.isAndroid || Platform.isIOS) return;` guards with cross-platform DB factory selection or explicit `skip:`.

### Phase 4 — CI & Documentation Verification
1. Align [.github/workflows/quality.yml](../.github/workflows/quality.yml) and verify full Windows integration suite (`release_1`–`release_6`).
2. Update `README.md`, `AGENTS.md`, `docs/requirements.md`, `docs/index.md`, and `CHANGELOG.md` to reflect the new **90% branch coverage** target and verified baseline.

---

## 7. Measurable Success Criteria (Definition of Done)

### Coverage & Static Analysis Gates
- [x] `flutter analyze --no-pub` and `dart analyze` report **0 issues**.
- [x] `flutter test --coverage --branch-coverage` passes with **0 failures** and **0 skipped tests** (**253 / 253** passing).
- [x] `dart run tool/check_coverage.dart` enforces and passes **≥ 90.0% branch coverage** across **all 10 tracked areas** (`core`, `song_loader`, `lyrics_scroller`, `preferences`, `song_groups`, `chordpro_editor`, `song_charts`, `metadata`, `data_transfer`, and `navigation`), achieving **95.1%** overall (`3050 / 3208`).
- [x] `lib/l10n/generated/app_localizations_en.dart` branch coverage rose from `35.2%` to **88.4%** (`281 / 318`, exceeding the ≥ 85% target) via shared localized test helpers (`test/helpers/test_app.dart`).

### Soundness & Isolation Gates
- [x] **Zero resource leaks:** Every test creating temp directories, SQLite databases, or `ensureSemantics()` registers cleanup via `addTearDown` / `try-finally` (verified zero new `bandmole_*` temp dirs left after full `flutter test`).
- [x] **Zero arbitrary sleeps:** Zero `Future.delayed` calls in `test/` and `integration_test/`; fixed sleeps replaced with deterministic `Completer` / `waitUntil` / synchronous test stores.
- [x] **Zero tautological or zero-assertion tests:** Every issue listed in **TS-03** and **IT-04** is fixed with concrete behavioral/state assertions (including `chorusIndex < verseIndex` in `release_3_workflow_test.dart`, element identity in `gigs_panel_view_test.dart`, and typed `throwsA(isA<...>())` matchers).
- [x] **Lifecycle & concurrency safety verified:** Dedicated unit/widget tests pass for mid-async disposal (`MetadataReviewController` with `_disposed` guard, `SongChartsController` with `ref.mounted` guards, `ChartsPanelView`, `ChordProEditorView`, `DataTransferView`, `MainView`), overlapping async races (`MetadataReviewController`, `SongChartsController`, `RequestRateLimiter`), `BandMoleDatabase` v1→v2 upgrade and error retry, and the Release 4 invariant that chord popovers do not open while auto-scrolling.

### Integration & CI Gates
- [x] All 6 Windows desktop integration suites (`integration_test/release_1_workflow_test.dart` through `release_6_workflow_test.dart`) pass on `-d windows`.
- [x] All 6 integration suites run against isolated unified `BandMoleDatabase` instances via [integration_test_helpers.dart](../integration_test/helpers/integration_test_helpers.dart) (zero reliance on host `%APPDATA%/bandmole.db` and zero legacy split-DB bypasses).
- [x] Zero silent `if (Platform.isAndroid || Platform.isIOS) return;` false-green passes remain in `integration_test/` (`release_1` & `release_2` run cross-platform; desktop-only keyboard/FS suites `release_3`–`release_6` declare explicit `skip: Platform.isAndroid || Platform.isIOS`).
- [x] [docs/tests_review.md](tests_review.md), [README.md](../README.md), [AGENTS.md](../AGENTS.md), [docs/requirements.md](requirements.md), and [CHANGELOG.md](../CHANGELOG.md) are updated with the final verified test counts and coverage table.

---

## 8. Verified Implementation Results (2026-12-10)

### Final Branch Coverage (`flutter test --coverage --branch-coverage` + `dart run tool/check_coverage.dart`)

| Area (`tool/check_coverage.dart`) | Before | Verified After | Delta | Gate (90%) |
| --- | ---: | ---: | ---: | :---: |
| `core` | 112 / 131 (85.5%) | **128 / 132 (97.0%)** | +11.5% | PASS |
| `song_loader` | 206 / 255 (80.8%) | **231 / 255 (90.6%)** | +9.8% | PASS |
| `lyrics_scroller` | 342 / 389 (87.9%) | **371 / 389 (95.4%)** | +7.5% | PASS |
| `preferences` | 25 / 28 (89.3%) | **27 / 28 (96.4%)** | +7.1% | PASS |
| `song_groups` | 346 / 423 (81.8%) | **415 / 424 (97.9%)** | +16.1% | PASS |
| `chordpro_editor` | 340 / 394 (86.3%) | **366 / 394 (92.9%)** | +6.6% | PASS |
| `song_charts` | 441 / 503 (87.7%) | **483 / 510 (94.7%)** | +7.0% | PASS |
| `metadata` | 427 / 506 (84.4%) | **488 / 507 (96.3%)** | +11.9% | PASS |
| `data_transfer` | 488 / 555 (87.9%) | **527 / 555 (95.0%)** | +7.1% | PASS |
| `navigation` | 14 / 14 (100.0%) | **14 / 14 (100.0%)** | +0.0% | PASS |
| **Total (tracked)** | **2741 / 3198 (85.7%)** | **3050 / 3208 (95.1%)** | **+9.4%** | **PASS** |
| `app_localizations_en.dart` (untracked) | 112 / 318 (35.2%) | **281 / 318 (88.4%)** | +53.2% | PASS (≥ 85%) |

### Production Defects Surfaced & Fixed During Implementation
1. **`MetadataReviewController` post-dispose crash** ([metadata_review_controller.dart](../lib/src/features/metadata/presentation/providers/metadata_review_controller.dart)): Added `_disposed` guard and generation increments in `dispose()` so in-flight `runLookup` / `selectCandidate` completions never call `notifyListeners()` after disposal.
2. **`BandMoleDatabase` permanent error caching** ([bandmole_database.dart](../lib/src/core/data/bandmole_database.dart)): Cleared `_databaseFuture = null` on `_open()` failure so subsequent retries recover cleanly.
3. **`SqliteGigRepository.close()` rethrow after open error** ([sqlite_gig_repository.dart](../lib/src/features/song_groups/data/sqlite_gig_repository.dart)): Guarded `close()` so tearing down a repository whose initial open failed does not rethrow the cached open error.
4. **`MetadataReviewView` narrow-viewport footer overflow** ([metadata_review_view.dart](../lib/src/features/metadata/presentation/views/metadata_review_view.dart)): Replaced fixed bottom-bar `Row` with a wrapping `Wrap` layout, eliminating a 119 px RenderFlex overflow on 420 px phone viewports.
5. **`SongChartsController` mid-async disposal crash** ([song_charts_controller.dart](../lib/src/features/song_charts/presentation/providers/song_charts_controller.dart)): Added `if (!ref.mounted) return;` guards after async gaps in `initialize`, `loadFavorites`, `setInstrument`, and `toggleFavorite`, eliminating an `UnmountedRefException` surfaced by the hardened Release 4 integration workflow.

### Verified Windows Integration Runs (`-d windows`)
- `integration_test/release_1_workflow_test.dart`: **2 / 2 passed** (recursive library scan, search, song playback/scroll/font controls, Light/Dark toolbar persistence in unified SQLite, keyboard focus traversal, and unavailable persisted root recovery)
- `integration_test/release_2_workflow_test.dart`: **2 / 2 passed** (gig/set CRUD, ordering, Set Mode locking, Next/Previous set navigation, contextual Close set, restart persistence in unified SQLite, broken-link detection & manual relink, and keyboard-only gig/set creation)
- `integration_test/release_3_workflow_test.dart`: **1 / 1 passed** (plain-text read-only guard, conversion, real Chorus-before-Verse reorder verification, global custom directives in unified SQLite, `Ctrl+S` / `Esc`, gig broken-link clearing, explicit overwrite confirmation, and DB reopen persistence)
- `integration_test/release_4_workflow_test.dart`: **1 / 1 passed** (performance song chord popover, built-in/generated search across Guitar/Ukulele/Bass, aspect filters, `Alt+3`/`Alt+1`/`Esc` shortcuts, All-Instruments favorites, Left-handed mode persistence, and unified SQLite favorites reopen)
- `integration_test/release_5_workflow_test.dart`: **1 / 1 passed** (MusicBrainz review workflow, fill-missing-first defaults, repeated composer/lyricist directives, unified SQLite offline cache fallback, and cancel safety)
- `integration_test/release_6_workflow_test.dart`: **1 / 1 passed** (full ZIP export, conflict resolution with `Overwrite All`, identical-song silent retention, and atomic unified SQLite + file restore)
