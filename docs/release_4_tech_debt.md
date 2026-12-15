# Release 4 Technical Debt, Codebase Review & Feature Improvements

> Status: Actionable Release 4 technical debt (`R4-TD-01`–`R4-TD-07`) and core feature improvements (`R4-IMP-01`, `R4-IMP-03`, `R4-IMP-04` left-handed mode, `R4-IMP-05`) implemented and verified on desktop on 2026-12-01. Carried-forward platform checks and future enhancements remain tracked below.

---

## Current Verification Baseline

| Check | Result | Notes |
| --- | --- | --- |
| `dart analyze` | Pass | 0 issues |
| `flutter test --coverage --branch-coverage` | Pass | 166 unit & widget tests passing across all features and routing |
| `dart run tool/check_coverage.dart` | Pass | `song_loader` 82.5%, `lyrics_scroller` 87.8%, `preferences` 90.0%, `song_groups` 81.7%, `chordpro_editor` 87.1%, `song_charts` 87.6%, `navigation` 100.0% (all ≥ 80%) |
| `flutter test integration_test/release_4_workflow_test.dart -d windows` | Pass | Covers built-in & generated searches across Guitar, Ukulele, and Bass Guitar, debounced search, unified aspect filters, keyboard traversal, and SQLite favorites persistence across reopen |
| `flutter test integration_test/release_3_workflow_test.dart -d windows` | Pass | Verified zero regressions in Release 3 editor, SQLite custom directives, shortcuts, gig broken-link refresh, and overwrite dialog |

---

## Resolved Technical Debt Findings

### R4-TD-01: `SongChartsController` error resilience, persisted preferences, and direct provider injection
Resolved. [song_charts_controller.dart](../lib/src/features/song_charts/presentation/providers/song_charts_controller.dart) now reads `chordChartFavoritesRepositoryProvider` directly via `ref`, wraps favorite reads/writes in `try`/`catch` with typed `SongChartsError` (`loadFavoritesFailed`, `saveFavoriteFailed`) surfaced in [charts_panel_view.dart](../lib/src/features/song_charts/presentation/views/charts_panel_view.dart) as a dismissible `MaterialBanner`, and persists both the active `ChordInstrument` and left-handed diagram preference in `SharedPreferences`.

### R4-TD-02: `ChordChartGenerator` neck coverage, inversion fallback, re-entrant ukulele slash bass, upper-finger barres, and localized voicing types
Resolved.
- [chord_chart_generator.dart](../lib/src/features/song_charts/domain/chord_chart_generator.dart) now caps candidates **per neck window** instead of globally so upper-neck voicings are evaluated, runs a **relaxed inversion fallback pass** for dense 4-string bass chords (e.g., `F#13b9`), supports **re-entrant ukulele slash bass** (e.g., `C/G`), and detects **partial upper-finger barres** (e.g., A-shape `x 2 4 4 4 2` ring-finger barre).
- [chord_chart.dart](../lib/src/features/song_charts/domain/chord_chart.dart) and [built_in_chord_library.dart](../lib/src/features/song_charts/domain/built_in_chord_library.dart) now emit structured `ChordVoicingType` + `voicingFret` descriptors localized in [charts_panel_view.dart](../lib/src/features/song_charts/presentation/views/charts_panel_view.dart).

### R4-TD-03: Unified shared fretboard diagram painter
Resolved. Extracted [fretboard_diagram_painter.dart](../lib/src/core/widgets/fretboard_diagram_painter.dart) (`FretboardDiagramSpec`, `FretboardBarreSpec`, `FretboardDiagramPainter` with barre capsules, string labels, and horizontal left-handed mirroring) and refactored both [chord_diagram_widget.dart](../lib/src/features/song_charts/presentation/widgets/chord_diagram_widget.dart) and [song_text_renderer.dart](../lib/src/features/lyrics_scroller/presentation/widgets/song_text_renderer.dart) to use it.

### R4-TD-04: ChordPro 6.101 instrument-profile directive filtering
Resolved. Added `activeInstrument` selector filtering (`-guitar`, `-bass`, `-ukulele`/`-uke`, and negated `-guitar!` / `-!ukulele`) to `SongFormatter.parse` in [song_formatting.dart](../lib/src/features/lyrics_scroller/domain/song_formatting.dart), wired from `songChartsControllerProvider` in both [auto_scrollable_text_widget.dart](../lib/src/features/lyrics_scroller/presentation/widgets/auto_scrollable_text_widget.dart) and [chordpro_editor_view.dart](../lib/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart).

### R4-TD-05: Search debouncing, memoization, and favorites browsing ergonomics
Resolved.
- [chord_chart_search_service.dart](../lib/src/features/song_charts/domain/chord_chart_search_service.dart) now memoizes recent `(instrument, canonicalName, maxResults)` searches with bounded LRU eviction (`maxCacheEntries = 64`).
- [charts_panel_view.dart](../lib/src/features/song_charts/presentation/views/charts_panel_view.dart) debounces `onChanged` by 120 ms (keeping `onSubmitted` immediate), filters Favorites by search text, adds an **All instruments** favorites toggle, and provides a one-tap **All voicings** jump on favorite cards.

### R4-TD-06: Decoupled `song_loader` scanner and deduplicated relative-path helpers
Resolved for domain/data boundaries.
- Removed `dart:io` from [song_library.dart](../lib/src/features/song_loader/domain/song_library.dart), introduced pure-Dart [song_library_scanner.dart](../lib/src/features/song_loader/domain/song_library_scanner.dart) with [io_song_library_scanner.dart](../lib/src/features/song_loader/data/io_song_library_scanner.dart) (capturing per-directory `FileSystemException` warnings surfaced via snackbar) and `unsupported_song_library_scanner.dart` *(later replaced by [web_song_library_scanner.dart](../lib/src/features/song_loader/data/web_song_library_scanner.dart))* behind conditional providers.
- Extracted [song_path_utils.dart](../lib/src/features/song_loader/domain/song_path_utils.dart) (`SongPathUtils.relativePath`) and removed duplicated `_relativeSongPath` methods from `main_view.dart`, `gigs_panel_view.dart`, and `song_relink_dialog.dart`.

### R4-TD-07 (Localized dialogs & coverage tests)
Resolved for dialog localization and Song Charts coverage.
- Localized all remaining hard-coded strings in [song_relink_dialog.dart](../lib/src/features/song_groups/presentation/widgets/song_relink_dialog.dart) through `AppLocalizations`.
- Added unit/widget tests covering scanner warnings, cache hits/eviction, re-entrant ukulele slash chords, bass inversion fallback, upper-finger barres, instrument-profile directives, error banners, editor `{define}` picker insertion, and performance chord popovers.

---

## Implemented Feature Improvements

- **R4-IMP-01 (ChordPro Editor ↔ Song Charts picker):** Added a **Chord charts** toolbar button (`editor_open_charts`) in [chordpro_editor_view.dart](../lib/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart) opening `ChartsPanelView` with one-click **Insert ChordPro define**.
- **R4-IMP-03 (Tap-to-inspect chord popovers in performance view):** Tapping any `[Chord]` in [auto_scrollable_text_widget.dart](../lib/src/features/lyrics_scroller/presentation/widgets/auto_scrollable_text_widget.dart) (when not scrolling) opens a compact diagram popover preferring the user's saved favorite for the active instrument, with a quick favorite toggle.
- **R4-IMP-04 (Left-handed diagram mode):** Added a persisted **Left-handed** toggle in `ChartsPanelView` that mirrors fretboards horizontally across Charts, ChordPro preview, and performance view.
- **R4-IMP-05 (Desktop keyboard shortcuts in Charts):** Added `Ctrl+F` (focus search), `Esc` (clear search), and `Alt+1`/`Alt+2`/`Alt+3` (Guitar / Bass Guitar / Ukulele) in `ChartsPanelView`.

---

## Remaining External / Future Items

- **Android 10+ physical/emulated device verification** (`R3-TD-01` SAF writes and Release 4 SQLite favorites/mobile layout).
- **Windows root `ExcludeSemantics` workaround** (`R3-TD-06` in [app.dart](../lib/src/app.dart)) pending an upstream Flutter SDK fix and later-phase screen-reader support.
- **Automatic filename-heuristic song relinking** and **confirmed song deletion** (`R4-IMP-06`), **optional auto-populated song diagrams** (`R4-IMP-02`), and **alternate tunings / capo-aware chart lookup** (`R4-IMP-04` part 2).
- **Remaining `MainView` directory-picker decoupling** (extracting desktop/SAF directory picking and library preferences out of `main_view.dart` into a dedicated library controller/repository ahead of Linux/Web targets).
