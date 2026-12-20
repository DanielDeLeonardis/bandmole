# Changelog

All notable changes to the BandMole project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed
- **Functional Integration Test Reorganization & Documentation Consolidation**:
  - Renamed the 6 integration test suites in `integration_test/` by functionality (`song_library_and_playback_test.dart`, `gigs_and_sets_test.dart`, `chordpro_editor_test.dart`, `song_charts_test.dart`, `metadata_import_test.dart`, `data_transfer_test.dart`) and updated `.github/workflows/quality.yml`, `README.md`, `AGENTS.md`, and `docs/`.
  - Merged all 7 per-release and platform technical debt files into a single `docs/tech_debt.md`, and consolidated `docs/` into 6 core living documents (`index.md`, `requirements.md`, `architecture.md`, `platforms.md`, `testing_and_signoff.md`, `tech_debt.md`).

### Added
- **Extended Functionality — Phase 2: Full ChordPro 6.101 Specification & Organized Editor Palettes (`docs/extended_functionality.md`)**:
  - Added metadata-rich `ChordProDirectiveCatalog` (`lib/src/features/chordpro_editor/domain/chordpro_directive_catalog.dart`) covering all ChordPro 6.101 categories (Preamble `{new_song}`/`{ns}`, Metadata including `{sorttitle}`/`{sortartist}`/`{copyright}`/`{tag}`/`{meta}`, Environments including `{start_of_part}`/`{sop}` & `{start_of_textblock}`, Delegated `{start_of_abc}`/`{start_of_ly}`/`{start_of_svg}`, Formatting & Page Flow `{highlight}`/`{image}`/`{new_page}`/`{column_break}`/`{columns}`/`{pagetype}`/`{titles}`, Fonts/Sizes/Colours `{textfont}`/`{tabfont}`/`{gridfont}`/`{footerfont}` families, Chords/Diagrams/Transposition, and Custom `{scroll_speed}`), complete alias lookup, smart cursor templates, tooltip descriptions, and diatonic key-chord calculation (`diatonicChordsForKey`).
  - Added multi-song `{new_song}`/`{ns}` outline grouping (`ChordProDocument.songSlices` & `ChordProOutlinePanel`) and active `{key}` extraction while skipping delegated notation blocks in `usedChords`.
  - Extended `SongFormatter` and `SongTextRenderer` with balanced-brace conditional `%{key|true|false}` interpolation, delegated offline ABC/LilyPond monospace blocks and safe inline SVG primitive rendering (`SimpleSvgParser` + `_SimpleSvgPainter` with monospace fallback), safe inline ChordPro/Pango markup (`SongInlineMarkupParser`: `<b>`, `<i>`, `<u>`, `<s>`, `<span color="..." size="...">`), `{image}` relative-path containment via `ArchivePathValidator.validateRelativeAssetPath`, `{diagrams: right}`, `{highlight}`, page/column break dividers, tab/grid/text/footer styling directives, and expanded instrument selectors (`mandolin`, `banjo`, etc.).
  - Replaced stacked flat chip strips in `ChordProEditorView` with a collapsible tabbed `ChordProPaletteDock` featuring **Chords** (**In This Song**, cursor-aware **Key Chords** with enharmonic diatonic spelling, starred Song Charts **Favorites**, **Palette** + **Search chord...** supporting both inline `[Chord]` and `_preferredLineEnding`-preserving `{define}` insertion), **Directives** (persisted **Recent** row via `app_settings` updated on tap and drag-drop, preserved filter/category across tab switches, 7 category tabs + All, pinned `+ Custom` button, rich tooltips), and persisted collapse/expand state (`chordpro_palette_collapsed`, both exported in portable ZIP backups).
  - Hardened Phase 2 rendering & multi-song fidelity (`TD-11`–`TD-14`): isolated per-song `{new_song}` headers/metadata/chorus recall in `SongFormatter`/`SongTextRenderer`, scoped `ChordProDocument.moveSection` & `keyForOffset` to song slices while skipping delegated block interiors in `directives`/`sections`, added platform-neutral local `{image}` loading (`song_asset_loader.dart`) with `width`/`scale`/`align`, split `SongSectionType.tab`/`grid`, honored `{titles}` alignment and explicit `{column_break}` wide-column splits, added XML entity decoding & mismatched-tag unwinding in `SongInlineMarkupParser`, `viewBox` offset & mixed-tag monospace fallback in `SimpleSvgParser`, and generic user-defined conditional selectors (`-vocal`, `-capo`, etc.).
  - Verified with new unit/widget tests (`chordpro_directive_catalog_test.dart`, `song_formatting_test.dart`, `song_text_renderer_test.dart`, `chordpro_editor_view_test.dart`, `data_transfer_service_test.dart`) and Windows desktop integration suite `integration_test/chordpro_editor_test.dart` (309/309 unit/widget tests passing, 94.6% overall tracked branch coverage, Web build clean).
- **Extended Functionality — Phase 1: Cross-Platform Character Hygiene & Guided Repair (`docs/extended_functionality.md`)**:
  - Added pure-Dart `TextCompatibilityScanner` (`lib/src/features/chordpro_editor/domain/text_compatibility_scanner.dart`) detecting UTF-16LE/UTF-16BE BOM files (`utf16EncodedFile` with clean file-level UTF-8 restoration), invalid UTF-8 / Windows-1252 bytes (aligned with RFC 3629 / WHATWG maximal subparts when `Song.rawBytes` is available), literal `U+FFFD` replacement characters, zero-width/invisible/mid-file BOM characters, C0/C1 control characters, non-breaking spaces (`U+00A0`), full-width ChordPro delimiters (`［］｛｝：`), smart quotes, typographic dashes, horizontal ellipses, context-aware Unicode `♯`/`♭` inside `[...]` chords and `{key}`/`{define}`/`{chord}` directives (skipping comments and plain-text headings), and classic-Mac `\r` or mixed `\r\n`/`\n` line endings with exact leading-BOM/surrogate-aware 1-based line/column offsets, visible highlight tokens, and non-overlapping `applyFixes`.
  - Added virtualized `CharacterCompatibilityDialog` (`lib/src/features/chordpro_editor/presentation/widgets/character_compatibility_dialog.dart`) using `CustomScrollView` + `SliverList.builder` with per-category tri-state toggles, severity badges, highlighted visible markers (`[ZWSP]`, `[NBSP]`, `[CR]`, etc.), jump-to-line navigation, inline custom replacement inputs for unrecoverable `U+FFFD`/unmapped bytes, **Select all safe fixes**, **Clear selection**, Cancel safety, and plain-text `.txt` repair guidance (allowing direct `.txt` save via `ChordProSongStore.save(..., preservePlainText: true)` or subsequent **Convert to ChordPro** into a separate `.chopro`).
  - Wired **Check characters** into `ChordProEditorView` (wide AppBar button and narrow `More actions` overflow item), captured `AppLocalizations` before all `showDialog` calls in `ChordProEditorView` and `DataTransferView._promptConflict` so Discard/Cancel pops cleanly under `GoRouter`, preserved unchecked mixed/legacy line endings on save, and added an actionable **Inspect & Fix Characters** banner (clamped to `>= 1` issue count on malformed songs) in `MainView` outside Set Mode.
  - Added generated English localization (`app_en.arb` + `app_localizations_fallback.dart`), unit/widget coverage across `text_compatibility_scanner_test.dart`, `character_compatibility_dialog_test.dart`, `chordpro_song_store_test.dart`, and `web_chordpro_song_store_test.dart`, and Windows desktop integration coverage in `integration_test/chordpro_editor_test.dart` (296/296 unit/widget tests passing, 94.9% overall tracked branch coverage, Web build clean).
- **Multi-Platform Readiness, Android SAF Hardening & Responsive Layouts (`docs/platform_review.md`)**:
  - Added automated multi-viewport responsive regression coverage in `test/responsive_layout_matrix_test.dart` covering phone portrait (`320×568`, `360×640`, `390×844`), phone landscape (`640×360`, `844×390`), tablet & `960–979px` boundary (`600×960`, `768×1024`, `970×720`, `1024×768`), desktop/ultra-wide (`1280×720`, `2560×1440`), software keyboard open (`viewInsets.bottom: 280`), and `1.5x`/`2.0x` text scaling across all 8 views and dialogs.
  - Added `CrossPlatformSongFilePicker` (`file_picker`), conditional `songLibraryDirectoryPickerProvider` (`_io.dart`/`_stub.dart`), `legacy_db_path_helper` (`_io.dart`/`_stub.dart`), and `platform_file_exists` (`_io.dart`/`_stub.dart`) to isolate `dart:io` and `filepicker_windows` from shared code—unblocking `flutter build web --no-pub` (JS + Wasm dry run verified).
  - Hardened Android SAF (`MainActivity.kt`, `AndroidSafLibrary`, `IoSongLibraryScanner`, `IoChordProSongStore`, `IoDataTransferFileGateway`): background-thread `ExecutorService` I/O, truncating overwrites (`"wt"` + `ParcelFileDescriptor` `truncate(0)` fallback), binary `writeBytes` for byte-exact ZIP restore/rollback, per-subfolder partial-scan warning capture, concurrent `pickRoot` `BUSY` guard, `FOLDER_UNAVAILABLE` error mapping, `android:allowBackup="false"`, `android:enableOnBackInvokedCallback="true"`, `android:label="BandMole"`, and CI-safe `gradle.properties` JVM memory settings.
  - Updated native runner branding & platform configurations: Windows (`L"BandMole"`, `Runner.rc`, `WM_GETMINMAXINFO` minimum `360×480` DIPs), Linux (`"BandMole"` title, `360×480` minimum size, case-sensitive path preservation in `IoChordProSongStore` and `IoDataTransferFileGateway`), macOS (`network.client` & user-selected read/write/bookmark sandbox entitlements, `MainMenu.xib` `BandMole` branding & `360×480` minimum window, `Cmd+F` shortcuts), iOS (`CFBundleDisplayName` `BandMole`), and Web (`index.html`/`manifest.json` branding & `"orientation": "any"`).
  - Added Phase 5 Web browser support using pure `dart:js_interop` (JS + Wasm dry-run compatible): `WebSongLibraryStore`, File System Access API (`showDirectoryPicker` with read/write support and `<input webkitdirectory>` fallback), `WebSongLibraryScanner`, `WebSongFileReader`, `WebChordProSongStore`, `WebDataTransferFileGateway` (Blob `.zip` download, `FilePicker.pickFile` import, and atomic staged rollback), and `SharedPreferencesGigRepository` persisting gigs in browser `localStorage`.
  - Expanded `.github/workflows/quality.yml` with `android-build`, `linux-build`, `web-build`, and `ios-build` (`macos-latest`) CI jobs alongside the 90% branch-coverage `flutter` suite and `windows-integration` (`release_1..6`).
- **Test Suite Hardening & 90% Branch Coverage Gate (`docs/tests_review.md`)**:
  - Upgraded `tool/check_coverage.dart` from 80% to a **90%** per-feature branch coverage gate (printing `hit/found` counts and aggregate tracked coverage) and verified all 10 tracked areas (`core`, `song_loader`, `lyrics_scroller`, `preferences`, `song_groups`, `chordpro_editor`, `song_charts`, `metadata`, `data_transfer`, `navigation`) at **90.6%–100.0%** (**95.1%** overall across **253** unit/widget tests).
  - Added shared localized widget test helpers (`test/helpers/test_app.dart`, `test/helpers/async_test_helpers.dart`) exercising generated `AppLocalizationsEn` (88.4% branch coverage) and shared integration helpers (`integration_test/helpers/integration_test_helpers.dart`) with `createIsolatedBandMoleDb` and timeout-throwing `waitUntil`/`waitForFinder`.
  - Migrated all 6 Windows desktop integration workflows (`integration_test/release_1..6_workflow_test.dart`) onto isolated unified `BandMoleDatabase` instances, expanded Release 1 (recursive scan, song playback, Light/Dark persistence, unavailable-root recovery), Release 2 (Set Mode locking, Next/Prev navigation, contextual Close set, broken-link relink), and Release 4 (chord popover, `Alt+1/3`/`Esc` shortcuts, All-Instruments favorites, Left-handed persistence), replaced silent mobile returns with explicit `skip:`, eliminated all `Future.delayed` sleeps and temp-directory/SQLite leaks, and added `timeout-minutes` safeguards in `.github/workflows/quality.yml`.
- **UI Polish & Simplification (`docs/user_interface_polish.md`)**:
  - Added a dedicated top application `AppBar` toolbar in `MainView` (separate from the Songs panel) housing song/library actions (collapsing cleanly into a `More actions` overflow menu on narrow screens `< 600 px`), a one-tap **Light / Dark mode** toggle button usable even during Set Mode, **Preferences**, and a contextual **Close set** button rendered **only** while working on an active set (removing the permanent disabled top strip).
  - Simplified appearance theming to a cohesive Material 3 `ColorScheme.fromSeed` **Light** / **Dark** pair (`AppTheme.light`, `AppTheme.dark`, default `dark`) with automatic backwards-compatible migration of legacy stored/imported values (`blueDark`/`greenDark` → `dark`, `blueLight`/`greenLight` → `light`) and `AppThemeNotifier.toggleTheme()`.
  - Streamlined `PreferenceView` into centered `maxWidth: 720` grouped cards (single **Dark mode** switch synced with the toolbar toggle, promoted **Backup & Restore** card, and compact responsive **Metadata Lookup** card).
  - Simplified the Songs panel header (folder basename with full-path tooltip, song count badge, tonal `aA` search toggle, and helpful empty states), upgraded `SongView` to cohesive Material 3 `ColorScheme` buttons with section labels (`TEXT`, `KEY`, `SCROLL`, `SPEED`) and a full-width responsive bottom control bar on narrow screens (`< 600 px`), outlined the `GigsPanelView` gig selector, and removed unused legacy `ToolTipRaisedButton` / `ToolTipRoundedText` widgets.
- **Release 6: Data Import and Export**:
  - Added full and granular `.zip` archive export and restore (`BandMoleArchiveCodec`, `ArchiveMigrator`, `ArchivePathValidator`, `DataTransferService`) packaging `manifest.json` (schema version, entity types, timestamp), JSON data payloads under `data/` (gigs/sets, favorite chord charts, global custom directives, portable app settings excluding machine-local paths), and song files strictly stored with relative paths under `songs/`.
  - Added pre-import validation rejecting corrupted ZIP archives, missing/invalid manifests, unsupported/unmigratable schema versions, invalid JSON schemas, and unsafe traversal or absolute song paths, while surfacing missing/broken gig song references as non-fatal warnings.
  - Added silent byte-for-byte reuse of identical local song files, conflict detection across all five categories, interactive `ConflictResolutionDialog` (**Overwrite**, **Skip**, **Overwrite All**, **Skip All**, **Cancel**), and atomic two-phase commit/rollback combining unified SQLite (`BandMoleDatabase`) transactions with temporary file staging (`IoDataTransferFileGateway` for desktop IO and Android SAF).
  - Added `DataTransferView` on declarative route `/data-transfer` (reachable from **Backup & Restore** in `PreferenceView`) with Export/Import tabs, tri-state category and individual item selection, summary cards, `Esc` keyboard dismissal, generated English localization, `data_transfer` branch-coverage gate enforcement in `tool/check_coverage.dart`, unit/widget tests, and Windows desktop integration coverage in `integration_test/release_6_workflow_test.dart`.
  - Resolved Release 6 technical debt (`docs/release_6_tech_debt.md`): wired automatic post-import refresh for `MainView` (songs, active song, gig broken-link revalidation), `GigsController`, and `AutoScrollableTextNotifier`; fixed renamed-gig UUID collision/silent-overwrite protection and skipped no-op overwrite prompts for identical directives/favorites; upgraded Android SAF (`MainActivity.kt` / `AndroidSafLibrary`) to support all 6 song extensions, nested subfolder creation, and `deleteDocument` rollback; bumped backup archives to schema v2 with built-in `1 -> 2` migration, `data/editor_chords.json` custom chord palette portability, destination `is_broken` recalculation, and build-derived `kBandMoleAppVersion`; added ZIP size/entry-count safety bounds, case-insensitive duplicate song path checks, declared-payload verification, gigs-only missing-song warnings, localized setting/error labels (`DataTransferL10n`), `PopScope`/busy `Esc` guards, export progress indicator, dated default filenames, `core` coverage-gate enforcement, and Windows integration jobs in CI.
- **Release 5: Metadata**:
  - Added rate-limited MusicBrainz WS/2 recording and linked work-credits client (`MusicBrainzClient`, `RequestRateLimiter`) with `User-Agent` header and `android.permission.INTERNET`, extracting `title`, `artist`, `album`, `year`, `duration`, and multiple `composer`/`lyricist` values.
  - Added local offline lookup caching (`SqliteMetadataCacheRepository` with `SharedPreferencesMetadataCacheRepository` fallback), filename-to-query parsing (`FilenameMetadataParser`), and safe ChordPro metadata extraction/merge (`ChordProMetadataMerger`) preserving comments, unknown directives, line endings, and writing multiple composers/lyricists as repeated `{composer:}`/`{lyricist:}` directives.
  - Added mandatory review screen (`MetadataReviewView` on guarded `/metadata` route, reachable from both `ChordProEditorView` and `MainView`) featuring MusicBrainz attribution, release selector, fill-missing-first defaults with explicit overwrite toggles, manual editing, offline graceful degradation, and desktop keyboard shortcuts (`Ctrl+F`, `Esc`).
  - Added persisted metadata lookup preferences (`filename matching`, `automatic lookup`, `multiple release selection`, `no-match handling`, and `clear cache`) in `PreferenceView`, `metadata` branch-coverage gate enforcement in `tool/check_coverage.dart`, unit/widget tests, and Windows desktop integration coverage in `integration_test/release_5_workflow_test.dart`.
  - Implemented Release 5 technical-debt and DB-consolidation upgrades (`docs/release_5_tech_debt.md`): unified native SQLite persistence into a single `bandmole.db` (`BandMoleDatabase`, schema v2 with legacy split-DB migration and seeded `editor_chord_palette`, `instrument_tunings`, `starter_chords`, `filename_ignored_tokens`, `metadata_work_credits_cache`, and `app_settings` tables), added `AppSettingsRepository`, persisted custom editor chords and reader default font size, extracted `MetadataReviewController` (preserving manual edits across release switches, guarding stale async responses, and adding an inline ChordPro directive preview), added `Retry-After` retry and LRU/TTL cache pruning to MusicBrainz lookup, fixed UTF-8 BOM and `{meta: key: value}` merging, and localized `PreferenceView` theme names and `GigEditorDialog`'s start-time hint.
- **Release 4: Song Charts**:
  - Added unified chord chart search (`ChartsPanelView` in `MainView`'s **Charts** tab and declarative `/charts` route) covering chord diagrams (`ChordDiagramWidget`), voicings (notes and intervals), and fingerings (frets, fingers, barres, span) together or filtered individually.
  - Added `ChordInstrument` support for launch instruments (**Guitar**, **Bass Guitar**, **Ukulele**) and `ParsedChord` supporting sharps, flats, slash chords, altered chords, and extensions.
  - Added curated `BuiltInChordLibrary` plus dynamic `ChordChartGenerator` ranked by musical preference, common voicing, difficulty, and fret movement, displaying source, difficulty, and confidence percentage badges plus ChordPro `{define}` copy support.
  - Added native SQLite favorites persistence (`SqliteChordChartFavoritesRepository` keyed by instrument and chord name, with `SharedPreferences` fallback), `song_charts` branch-coverage gate enforcement in `tool/check_coverage.dart`, unit/widget tests, and desktop integration coverage in `integration_test/release_4_workflow_test.dart`.
  - Implemented Release 4 technical-debt and UX upgrades: unified `FretboardDiagramPainter` with persisted **Left-handed** mode, persisted instrument selection and repository error handling in `SongChartsController`, per-window neck scanning with bass inversion fallback, re-entrant ukulele slash bass, upper-finger barre detection, LRU search memoization, 120 ms debounced search, `All instruments` favorites browsing, keyboard shortcuts (`Ctrl+F`, `Esc`, `Alt+1/2/3`), ChordPro 6.101 instrument-profile directive filtering (`-guitar`, `-bass`, `-ukulele`), integrated ChordPro Editor **Insert ChordPro define** picker, tap-to-inspect chord popovers in `SongView`, localized `SongRelinkDialog`, shared `SongPathUtils`, and decoupled `SongLibraryScanner` with scan warnings.
- **Release 3: ChordPro Editor**:
  - Added source editing, live preview, directive/section outline with keyboard-accessible reordering, draggable chord and directive palettes, keyboard shortcuts (`Ctrl+S`, `Esc`), and unsaved-change protection.
  - Implemented all 26 Release 3 ChordPro 6.101 directives in `SongFormatter` and `SongTextRenderer` (metadata, repeated values, `{meta:}`, short aliases, `{transpose}`, `{chorus}` recall, `{chord}` inline diagrams, `{diagrams}` placement, title/chord font/size/colour directives, keyboard diagrams, muted `-1` frets, and chord-only lines).
  - Added conservative explicit text-to-ChordPro conversion (keeping plain-text source read-only until converted, supporting inline, separate-line, and above-lyric chords plus unambiguous section headers), separate `.chopro` saves with explicit overwrite confirmation, global and per-song custom directives with normalized uniqueness, `scroll_speed` support, and persisted hint dismissal.
  - Added atomic desktop saves behind a platform-neutral `ChordProSongStore` contract, SQLite-backed global custom directives with legacy `SharedPreferences` migration, modular editor widgets/dialogs, localized renderer chrome labels, `%{meta}` interpolation, mid-song chord style overrides, conversion ambiguity notices, automatic gig broken-link refresh on save, `.gitattributes`, Android SAF write fixes (`application/octet-stream` MIME type, overwrite support, write-permission error mapping), `chordpro_editor` and `navigation` coverage-gate enforcement, and full `MyApp` desktop integration coverage; Android device verification remains open.
- **Release 2: Song Groups**:
  - Added gig and set creation, editing, ordering, and song assignment with normalized title uniqueness and duplicate-song validation across a gig.
  - Added native SQLite persistence for gigs and sets, including migration of legacy JSON gig records.
  - Added library-root-relative song references, missing-song indicators, and remove/relink workflows.
  - Added setlist performance navigation across songs and sets, with a responsive Gigs panel and a **Close set** action.
  - Added localized gig/set errors and close-set text, focused unit/widget coverage, and a desktop Release 2 integration workflow.
- **Release 1: Song Library & Lyrics Performance**:
  - Implemented a song library workflow with persisted root-directory selection, in-app directory picking, and Android Storage Access Framework support for restoring and reusing a selected library folder.
  - Added recursive song scanning from the selected root directory, filtered supported files (`.cho`, `.crd`, `.chopro`, `.chordpro`, `.pro`, `.txt`), and sorted results for stable library browsing.
  - Added library persistence for the selected song root, active song, and expanded folders so the UI restores state across app restarts.
  - Added UTF-8-safe song decoding with malformed-character fallback handling so plain-text and ChordPro files can be loaded without crashing on bad encodings.
  - Added a `SongRepository` boundary for file picking and read operations, with platform-specific implementations for Windows and Android, and a view/controller split to keep `MainView` focused on layout and navigation.
  - Added the `SongLoaderController`/`SongLoaderEffectsListener` flow for loading songs, surfacing warnings, and routing to the lyrics view after a successful load.
  - Added the lyrics-performance screen with play/stop toggling, text size and scroll speed controls, jump-to-start/end behavior, boundary detection, and viewport-aware resizing logic.
  - Added a responsive library layout with a tabbed presentation on narrower screens and a desktop-friendly tree view for browsing the song collection.
  - Added global theme configuration with persisted preferences and a declarative `GoRouter` navigation stack using `MaterialApp.router`.
  - Added feature-first project organization under `lib/src/` with `song_loader`, `lyrics_scroller`, and `preferences` modules to align the codebase with the cross-cutting architecture requirements.
  - Added lifecycle-safe state handling for snackbars, route transitions, and scroll cleanup through post-frame callbacks so provider updates do not run against a deactivated widget tree.

### Fixed
- **Platform Review Technical Debt (`docs/platform_review_tech_debt.md`)**:
  - **Web Metadata & Browser Hardening (`PTD-01`, `PTD-02`, `PTD-04`, `PTD-05`)**: Omitted the Fetch-forbidden `User-Agent` header on Web in `MusicBrainzClient`, persisted Web `FileSystemDirectoryHandle` instances in IndexedDB with one-click permission reconnect (`reconnectWebSongDirectory`), attached/detached temporary `<a>` and `<input webkitdirectory>` nodes in `document.body` with a `window.focus` cancel fallback for Firefox/Safari, added a localized session-only library indicator in `MainView` when `!store.canWriteThrough`, scoped `WebSongLibraryStore` behind `webSongLibraryStoreProvider`, and added automatic metadata-cache pruning on Web `localStorage` quota errors in `SharedPreferencesGigRepository`.
  - **Linux Folder Picker Fallback (`PTD-03`)**: Added `SongLibraryDirectoryPickerHelper.pickLinuxDirectory` falling back cleanly from XDG Desktop Portal to `zenity` and `kdialog`, throwing an actionable `StateError` when none are available.
  - **Transposed Chord Diagram Barres & Enharmonic Key Deduplication (`PTD-06`)**: Added `SongChordBarre` / `SongChordDefinition.barres` (populated from `ChordChart.barres` in `buildTransposedChordDefinitionResolver`, rebased on chromatic shift in `SongFormatter.transposeChordDefinition`, and rendered in `SongTextRenderer`) and deduplicated sibling diagram `ValueKey`s in `_ChordDiagramWrap`.
  - **Production Identifiers, Android Release Signing & Gradle Scoping (`PTD-07`)**: Migrated Android (`namespace`/`applicationId`/`MainActivity.kt`), iOS, macOS, and Linux application/bundle identifiers from `com.example.bandmole` to `com.bandmole.app`; wired Android release signing in `android/app/build.gradle.kts` to read gitignored `android/key.properties` (`android/key.properties.example` provided) or `BANDMOLE_KEYSTORE_*` CI environment variables with safe debug fallback when unconfigured; removed global `kotlin.incremental=false` from `android/gradle.properties` in favor of machine-local `android/local.properties` on cross-drive Windows hosts.
  - **Apple Security-Scoped Bookmarks & CI (`PTD-08`, `PTD-10`)**: Added `AppleBookmarkLibrary` (`MethodChannel('bandmole/apple_bookmarks')`) wired into `IoSongLibraryScanner` and `songLibraryDirectoryPickerProvider`, implemented native Swift bookmark persistence/resolution in `macos/Runner/MainFlutterWindow.swift` and `ios/Runner/AppDelegate.swift`, added the `macos-build` job (`flutter build macos --debug` on `macos-latest`) to `.github/workflows/quality.yml`, and removed the three unused `unsupported_*.dart` classes (`UnsupportedSongLibraryScanner`, `UnsupportedChordProSongStore`, `UnsupportedDataTransferFileGateway`).
  - **Windows Picker Consolidation (`PTD-09`)**: Consolidated Windows folder and single-file picking onto `file_picker` v13 (retaining `SongLibraryDirectoryPickerHelper` initial-directory validation and retry) and pruned redundant direct `filepicker_windows` and `shared_preferences_windows` dependencies from `pubspec.yaml` (removing `WindowsSongFilePicker`). Retained the Windows root `ExcludeSemantics` workaround in `lib/src/app.dart` after interactive Windows testing confirmed Flutter `3.47.1` still hits `accessibility_bridge.cc` `ui::AXTree` errors when UI Automation attaches.
- **Transposed Chord Definitions (`SongFormatter`, `AutoScrollableTextWidget`, `ChordProEditorView`)**:
  - Updated `SongFormatter.parse` and `SongFormatter.transposeChordDefinition` so both `{define}` and inline `{chord}` diagram definitions transpose alongside lyrics and `{key}` when transposing via the performance controls or `{transpose: N}` directives.
  - Added `buildTransposedChordDefinitionResolver` in `AutoScrollableTextWidget` and `ChordProEditorView` so transposed 6-string guitar and 4-string ukulele/bass diagrams resolve musically playable voicings (preferring saved user favorites, then `ChordChartSearchService`), with automatic chromatic fretboard shifting (adjusting `base-fret`, frets, and open-string fingerings) and keyboard key-index shifting as fallback.
- **Lifecycle, Database Recovery & Narrow-Viewport Fixes Surfaced by Test Hardening (`docs/tests_review.md`)**:
  - Guarded `MetadataReviewController` against calling `notifyListeners()` after disposal during in-flight lookup/work-credit async calls, and guarded `SongChartsController` with `ref.mounted` checks after async gaps to prevent `UnmountedRefException` on rapid unmount.
  - Cleared cached `_databaseFuture` on `_open()` failure in `BandMoleDatabase` so retries recover cleanly, and prevented `SqliteGigRepository.close()` from rethrowing cached open errors during teardown.
  - Replaced the fixed footer `Row` in `MetadataReviewView` with a wrapping `Wrap` layout to eliminate a 119 px RenderFlex overflow on narrow (`420 px`) phone viewports.
- **Windows Song Library Folder Selection & Unavailable Root Handling**:
  - Added `SongLibraryDirectoryPickerHelper` (`lib/src/features/song_loader/data/song_library_directory_picker.dart`) to normalize and validate `initialDirectory` (walking up to the nearest existing ancestor, falling back safely, or omitting `initialDirectory`) and retry without `initialDirectory` if `DirectoryPicker.getDirectory()` throws a Win32 `SHCreateItemFromParsingName` error (such as `WindowsException HRESULT(0x80070002)` on deleted, moved, or disconnected folders).
  - Updated `SongLibraryScanResult` / `IoSongLibraryScanner` to report `rootUnavailable` when a remembered song library directory does not exist, and updated `MainView` to surface the unavailable-library state with an inline **Choose song library folder** recovery button and graceful picker error handling while keeping the remembered path intact until changed.
- **Windows Accessibility Bridge (`ui::AXTree`)**:
  - Wrapped `MaterialApp.router` in `ExcludeSemantics` on Windows (`lib/src/app.dart`) to prevent Flutter `3.47.1` Windows `accessibility_bridge.cc` `Failed to update ui::AXTree` runtime errors while screen-reader support remains deferred and keyboard-only navigation stays intact.
- **Release 2 set mode**: Blocked Songs library selection and panel tab switching while a gig song is active; **Close set** restores access and clears active navigation state. The song header now uses readable gig/set/position separators.
- **Static Analysis**:
  - Removed unused optional constructor parameters (`type`, `label`) from `_SongSectionBuilder` in `lib/src/features/lyrics_scroller/domain/song_formatting.dart` to resolve `unused_element_parameter` analyzer warnings.

- **Project Structure**:
  - Adopted a feature-first layered layout under `lib/src/` and moved the app into `core/` and `features/` folders for `lyrics_scroller`, `song_loader`, and `preferences`.
  - Removed the old top-level `models/`, `providers/`, `service/`, `views/`, and `widgets/` folders so the source tree now matches the layered architecture docs.

- **Song Loading / Repository Pattern**:
  - Introduced `SongRepository` as the domain boundary for file picking and file loading, with `SongFile` used as a platform-neutral file handle.
  - Split file access into `SongFilePicker`, `SongFileReader`, and `SongRepositoryImpl`, and moved the Windows picker behind a platform-specific implementation.
  - Updated the Windows file picker to present a single combined filter for allowed song files (`.cho`, `.crd`, `.chopro`, `.chordpro`, `.pro`, and `.txt`) instead of separate file-type entries.
  - Refactored `MainView` to call the repository instead of directly orchestrating file dialogs, file reads, and decoding.
  - Extracted the song-loading workflow into `SongLoaderController`, with `SongLoaderEffectsListener` now handling snackbars, route transitions, and transpose resets outside the page layout.
  - Standardized app navigation on `GoRouter` with nested named routes for the main screen, lyrics view, and preferences view.
  - Added a payload guard to the lyrics route so direct navigation without a `Song` redirects back to the home screen.
  - Hardened the `MainView` and lyrics scroller listener lifecycles by deferring snackbars, navigation, and scroll-state cleanup to post-frame callbacks so they do not act on a deactivated widget tree.
  - Updated `Song` so it no longer depends on `dart:io File`, and added file-type-aware transposition gating so plain text songs keep transpose controls disabled and reset to concert pitch when opened.
  - Added unit coverage for the repository implementation in `test/src/features/song_loader/data/song_repository_impl_test.dart`.

- **Auto Scrollable Text Module (`auto_scrollable_text`)**:
  - Unified jump navigation and scroll state into a single `AutoScrollableTextNotifier` flow by adding `pendingCommand` to the `AutoScrollableText` model and routing "Go to start" / "Go to end" through the same Riverpod state used for play, stop, font size, and speed controls.
  - Fixed scroll-speed controls so they now disable when the song fits on screen and re-evaluate automatically after viewport resize events, keeping the button state in sync with the current layout.
  - Removed the separate event-stream style jump path from the architecture docs and aligned the README project structure with the current provider/model layout.
  - Kept the existing auto-scroll boundary and toggle behavior covered by the unit and widget tests in `test/auto_scrollable_text_test.dart` and `test/widget_test.dart`.

- **Rich Chord & Song Formatting**:
  - Added a pure Dart `SongFormatter` that parses ChordPro-style chord charts, metadata, and section markers into renderable song sections.
  - Introduced chord transposition controls in `SongView`, with a `SongTransposeNotifier` to shift the displayed key up or down semitones. Those controls are enabled only for ChordPro songs, and plain text songs automatically reset the transpose offset to zero when opened.
  - Updated the lyric renderer to preserve plain-text songs while rendering chord charts in rich chord-over-lyric rows, using a predictable single-column layout in `AutoScrollableTextWidget` (`allowMultiColumnLayout: false`) for performance auto-scrolling.
  - Added unit coverage for chord parsing and transposition in `test/src/features/lyrics_scroller/domain/song_formatting_test.dart`.

### Documentation
- **Product & Requirements Documentation**:
  - Added **Release 6: Data Import and Export** specifications to `docs/requirements.md`, `docs/roadmap.md`, and `docs/prd.md`, defining full and granular export/import of songs, setlists, and app preferences via portable `.zip` bundles with interactive overwrite warnings and skip/proceed choices.
  - Specified cross-device relative path referencing for song assignments in gigs and sets.
  - Added broken-link specifications for gigs containing missing song files, enabling performers to re-link or remove missing items while keeping the gig editable.
  - Added user confirmation prompts (Save / Discard / Cancel) when navigating away from the editor or switching songs with unsaved changes.
  - Added `docs/release_3_tech_debt.md`, `docs/release_4_tech_debt.md`, and synchronized `AGENTS.md`, `README.md`, `docs/index.md`, `docs/roadmap.md`, `docs/prd.md`, `docs/requirements.md`, `docs/architecture.md`, `docs/architecture_recommendations.md`, `docs/release_2_tech_debt.md`, and `docs/release_3_tech_debt.md` with the implemented Release 4 codebase.

## [1.0.3] - 2026-09-11

### Fixed
- **Auto Scrollable Text Module (`auto_scrollable_text`)**:
  - Fixed issue where "Go to end" and "Go to start" buttons were non-functional because `autoScrollableTextEventProvider` was auto-disposed immediately after `initState()`, closing the underlying event `StreamController` and routing subsequent button actions to a newly instantiated, unlistened service stream.
  - Configured `@Riverpod(keepAlive: true)` on `AutoScrollableTextEvent` and regenerated provider bindings to ensure the broadcast event stream persists across the view lifecycle.
  - Fixed issue where triggering "Go to start" or "Go to end" while auto-scrolling did not cancel active scrolling, leaving `isScrolling: true` in an inconsistent state; both actions now explicitly reset scrolling (`setIsScrolling(false)`) and restore the play icon.
  - Refactored `_scrollToStart()` and `_scrollToEnd()` in `AutoScrollableTextWidget` to check boundary limits against `_scrollController.offset` directly.
  - Fixed Flutter Riverpod 3 `Bad state: Using "ref" when a widget is about to or has been unmounted is unsafe` exception during widget unmount by caching `_textNotifier` during `initState()` instead of reading `ref` in `dispose()`.
  - Removed unused `auto_scrollable_text.dart` import from `AutoScrollableTextWidget`.

### Added
- Widget test in `test/widget_test.dart` verifying "Go to end" and "Go to start" buttons animate to boundaries and appropriately update button enabled/disabled states.
- Widget test in `test/widget_test.dart` verifying that "Go to start" stops an active auto-scrolling session and resets the scroll position to the top.

## [1.0.2] - 2026-08-30

### Fixed
- **Auto Scrollable Text Module (`auto_scrollable_text`)**:
  - Fixed issue where stopping the auto-scroll caused the view to pause briefly and then resume scrolling automatically due to a 1-second restart `Timer` triggered by `ScrollEndNotification`.
  - Replaced animated deceleration on stop with immediate `_scrollController.jumpTo(_scrollController.offset)`, halting active scroll animations instantaneously.
  - Removed restart `Timer` from `NotificationListener<ScrollNotification>` and added direct detection for natural scroll completion and user touch gestures.
  - Fixed issue where font size and scroll speed buttons only allowed a single step adjustment due to Riverpod `StreamNotifier` state deduplication dropping identical consecutive stream events.
  - Refactored `SongView` font size, scroll speed, and scrolling toggle actions to invoke `autoScrollableTextProvider.notifier` methods directly.
  - Updated `AutoScrollableTextWidget` to listen directly to `autoScrollableTextProvider` state changes for live animation adjustments when scroll speed or scrolling status changes.
  - Fixed issue where the play button remained inactive when opening a new song if a previously viewed song completed scrolling to the end.
  - Added `resetScrollState()` to `AutoScrollableTextNotifier` to reset scroll flags (`isScrolling: false`, `isAtStart: true`, `isAtEnd: false`) on song load while preserving custom `scrollSpeed` and `textFontSize` preferences.
  - Added post-frame layout validation in `AutoScrollableTextWidget` during initialization, widget rebuilds, and viewport metric changes to automatically determine if a song is fully visible on screen (`maxScrollExtent <= 0.0`) or scrollable.
  - Added disposal cleanup in `AutoScrollableTextWidget` to cancel stream subscriptions and ensure scrolling is stopped when leaving the song view.

### Added
- Unit test in `test/auto_scrollable_text_test.dart` verifying that `resetScrollState()` resets boundary and scrolling flags without altering user-configured font size and scroll speed.
- Widget test in `test/widget_test.dart` verifying that font size and scroll speed can be repeatedly adjusted across multiple consecutive taps.
- Widget test in `test/widget_test.dart` verifying start and stop auto-scrolling toggle states.

## [1.0.1] - 2026-08-28

### Fixed
- **App Infrastructure & Routing (`main.dart`)**:
  - Added `WidgetsFlutterBinding.ensureInitialized()` in `main()` to guarantee binary messenger platform channel binding prior to asynchronous provider initialization.
  - Replaced static route map with dynamic `onGenerateRoute` handler, enabling argument extraction (`RouteSettings.arguments`) for `/lyrics` to pass song text dynamically to `SongView`.
  - Resolved theme loading flash by using `themeAsync.value ?? appThemeData[AppTheme.blueDark]!` fallback during initial load.

- **App Themes Module (`app_themes_provider`)**:
  - Fixed illegal Riverpod state mutation inside `AppThemeNotifier.build()`.
  - Refactored `setAppTheme` and `preference_service.dart` to operate on `AppTheme` enum directly, eliminating fragile `ThemeData` object identity (`==`) comparisons.
  - Made theme persistence asynchronous and awaited `SharedPreferences` disk operations.
  - Removed `autoDispose` from `appThemeProvider` to ensure global app theme persists across view transitions.

- **Auto Scrollable Text Module (`auto_scrollable_text`)**:
  - Fixed bug in `SongView` where pressing the "Decrease text font size" button mistakenly sent `TextEvent.decreaseScrollSpeed`.
  - Fixed double-toggling bug in `AutoScrollableTextWidget` when modifying scroll speed during an active scroll session.
  - Fixed single-subscription `StateError` in `AutoScrollableTextService` by making the event `StreamController` broadcast.
  - Added stream disposal via `ref.onDispose` in `autoScrollableTextEventProvider` to eliminate memory leaks.
  - Added state equality guards in `AutoScrollableTextNotifier.setPositionState` to prevent unnecessary widget rebuilds on every pixel scroll.
  - Deferred scroll notification state updates using `addPostFrameCallback` to prevent Flutter build phase state mutation errors.
  - Added `ScrollController.hasClients` and non-zero duration guards across all scrolling animation logic.

- **Refactoring & Package Dependencies**:
  - Fixed file and class name typos (`auto_scollable` -> `auto_scrollable`).
  - Corrected `freezed_annotation` (`dependencies`) and `freezed` (`dev_dependencies`) placement in `pubspec.yaml` for Freezed 4 compatibility.
  - Updated `AutoScrollableText` freezed model definition to use `abstract class`.

### Added
- Comprehensive unit tests for `appThemeProvider` in `test/app_themes_provider_test.dart`.
- Unit tests for `AutoScrollableTextNotifier` bounds, font size, speed limits, and position state handling in `test/auto_scrollable_text_test.dart`.
- Widget tests for `MyApp` initial routing, `SongView`, and `PreferenceView` UI components in `test/widget_test.dart`.
