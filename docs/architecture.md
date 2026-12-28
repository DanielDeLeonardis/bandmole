# Architectural Analysis of BandMole

> Documenting the architectural design, components, data flows, and technical characteristics of the BandMole codebase.

---

## 1. Executive Summary

BandMole is an offline-first Flutter application targeting Windows 10 and Android 10 first, with Linux and Web implemented next and macOS/iOS configurations and bookmarks in place (`com.bandmole.app`). The codebase implements song-library and lyrics-performance flows, gig/set management, ChordPro 6.101 editing, Song Charts for 12 popular instruments (Guitar 6/7-string, Bass 4/5-string, Ukulele/Baritone Ukulele, Mandolin, Banjo 5-string/Tenor, Cavaquinho, Irish Bouzouki, and Piano/Keyboard) with 33 built-in alternate tunings and custom tunings, MusicBrainz Metadata lookup/review, `.zip` Data Import/Export, and Online ChordPro Discovery (`/discover`) (see [index.md](index.md) for the platform matrix and [tech_debt.md](tech_debt.md) for remaining external device sign-off and deferred items). Native persistence—gigs/sets, global custom ChordPro directives, editor chord palette, favorite chord charts, built-in & custom instrument tunings, seeded & custom guitar licks plus favorite licks, seeded starter chords/ignored filename tokens, offline MusicBrainz search & work-credits caches, online discovery catalog caches & custom sources, and `app_settings`—is consolidated in a single SQLite database (`bandmole.db` via `BandMoleDatabase`, schema v5), while Web persists settings/gigs/favorites/custom tunings/custom licks/caches via `SharedPreferences` (`localStorage`) and song folders via `WebSongLibraryStore`; song assignments use library-root-relative paths.

The architecture blends Flutter Riverpod state management, Freezed immutable data models, and Flutter widget lifecycle hooks with platform abstractions for file picking, decoding, and writing.

Auto-scroll jump actions are unified into a single `AutoScrollableTextNotifier` flow. Instead of a separate event stream, jump navigation is represented as a one-shot `pendingCommand` on the shared `AutoScrollableText` state.

The codebase is organized in a feature-first structure under `lib/src/` with shared SQLite/settings infrastructure and UI primitives in `core/` (`data/`, `domain/`, `providers/`, `widgets/`) and feature folders for `chordpro_editor`, `data_transfer`, `lyrics_scroller`, `metadata`, `preferences`, `song_charts`, `song_discovery`, `song_groups`, and `song_loader`.

The implemented architecture includes a recursively scanned song library (`SongLibraryScanner`), persisted access state, gig/set validation, broken-link handling, performance set mode, the Release 3 ChordPro 6.101 editor/renderer (including instrument-profile conditional directive filtering and integrated chart picker), the Release 4 Song Charts search/generator/favorites subsystem with a shared `FretboardDiagramPainter` (expanded with Phases 4–6 instruments, tunings, harmony, and Theory Studio), the Release 5 rate-limited/cached MusicBrainz metadata import and mandatory review workflow, the Release 6 `.zip` backup/restore subsystem (`DataTransferService`, `BandMoleArchiveCodec`, `ArchiveMigrator`, `ArchivePathValidator`, `IoDataTransferFileGateway`, and `DataTransferView`), and the Phase 7 Online ChordPro Discovery subsystem (`DiscoveryService`, `DiscoveryHttpClient`, `OzBCozDiscoverySource`, `GitHubChordProDiscoverySource`, `CustomCatalogAndUrlSource`, `SongDiscoveryView`, and `DiscoveryPreferencesCard`).

---

## 2. High-Level System Architecture

The application is structured into five primary vertical tiers:

```text
Presentation Layer
  - Views: MainView, GigsPanelView, SongView, ChordProEditorView, ChartsPanelView, MetadataReviewView, DataTransferView, SongDiscoveryView, PreferenceView
  - Widgets: AutoScrollableTextWidget, SongTextRenderer, ChordDiagramWidget, FretboardDiagramPainter, KeyboardDiagramPainter, ChordSearchDropdown, ChordShorthandHelpDialog, InstrumentPickerDialog, CustomTuningDialog, ScalesModesView, ScalesModesHelpDialog, ScaleFretboardWidget, CircleOfFifthsView, CircleOfFifthsHelpDialog, LicksPanelView, CustomLickDialog, LickTabHelpDialog, ChordProPaletteDock, ChordProChordPalette, ChordProDirectivePalette, ChordProOutlinePanel, ChangeKeyDialog, ConversionPreviewDialog, CharacterCompatibilityDialog, chordpro_editor_dialogs, ConflictResolutionDialog, DiscoveryPreferencesCard
  - Reads and writes Riverpod state

Navigation & Routing
  - appRouterProvider (GoRouter)
  - Nested named routes for main, lyrics, preferences, editor, charts, metadata, data-transfer, and discover
  - Payload-guarded routes for lyrics (`Song`), editor (`ChordProEditorRequest`), metadata (`MetadataReviewRequest`), and discover (`SongDiscoveryRequest`)

State Management & Logic
  - AutoScrollableTextNotifier (Notifier<AutoScrollableText>, persists default font size)
  - SongTransposeNotifier (Notifier<int>)
  - AppThemeNotifier (AsyncNotifier<ThemeData>)
  - SongLoaderController (AsyncNotifier<Song?>)
  - GigsController (gig/set CRUD, selection, and set-mode navigation)
  - SongChartsController (persisted instrument & left-handed mode, unified chord search/filtering, favorite charts, and error state)
  - MetadataPreferencesController (persisted filename matching, automatic lookup, release selection, no-match behavior, and runtime lookup config)
  - MetadataReviewController (ChangeNotifier owning lookup/enrichment generation guards, release-preserving updates, selection state, and directive preview)

Services & Infrastructure
  - BandMoleDatabase (unified native SQLite `bandmole.db`, schema v5, legacy split-DB & v1/v2/v3/v4 migration, seeded lookup tables, custom tunings, seeded & custom guitar licks + favorites, discovery catalog caches & custom discovery sources)
  - AppSettingsRepository (SqliteAppSettingsRepository / SharedPreferencesAppSettingsRepository with legacy SharedPreferences read-through migration)
  - PreferenceService (delegates theme storage to AppSettingsRepository)
  - SongRepository + SongFileReader (IoSongFileReader / WebSongFileReader); SongLibraryScanner (IoSongLibraryScanner / WebSongLibraryScanner) handles recursive library scanning and warnings while MainView coordinates root selection; `song_asset_loader.dart` (`_io.dart` / `_stub.dart`) loads validated relative `{image}` bytes from the active library root without exposing `dart:io` to Web
  - Platform-specific directory access and persisted access capabilities (Windows/Linux `SongLibraryDirectoryPickerHelper` + `file_picker` v13, Android `AndroidSafLibrary`, macOS/iOS `AppleBookmarkLibrary`, Web `WebSongLibraryStore` via `webSongLibraryStoreProvider` + IndexedDB handle reconnect)
  - GigRepository / SqliteGigRepository (shared `bandmole.db` and legacy JSON migration) / SharedPreferencesGigRepository (Web `localStorage` with quota cache-pruning retry)
  - ChordProSongStore / IoChordProSongStore / WebChordProSongStore (conditional IO/Web providers; atomic desktop writes, Android SAF write channel, and Web write-through/in-memory store)
  - ChordProPreferencesRepository / SqliteChordProPreferencesRepository / SharedPreferencesChordProPreferencesRepository (SQLite global custom directives & editor chord palette with legacy SharedPreferences migration, plus hint dismissal)
  - ChordChartFavoritesRepository / SqliteChordChartFavoritesRepository / SharedPreferencesChordChartFavoritesRepository (SQLite favorite charts by instrument & chord)
  - GuitarLickRepository / SqliteGuitarLickRepository / SharedPreferencesGuitarLickRepository (SQLite seeded & custom guitar licks and favorite licks)
  - MusicBrainzClient (Retry-After retry, build-derived User-Agent omitted on Web via `omitUserAgentHeader: kIsWeb`) + RequestRateLimiter + MetadataLookupService + MetadataCacheRepository (SqliteMetadataCacheRepository with LRU/TTL pruning & work-credits cache / SharedPreferences fallback) + SharedPreferencesMetadataPreferencesRepository
  - DataTransferService + DataTransferFileGateway (IoDataTransferFileGateway with desktop temp-dir staging and Android SAF binary staging / WebDataTransferFileGateway with Blob `.zip` download and staged rollback)
  - DiscoveryService + DiscoveryHttpClient (rate-limited `>= 1000 ms`, `Retry-After` single retry, ETag `304`, size caps, Web Fetch-safe headers & CORS classification) + OzBCozDiscoverySource + GitHubChordProDiscoverySource + CustomCatalogAndUrlSource + SqliteDiscoveryCacheRepository / SharedPreferencesDiscoveryCacheRepository

  - Domain Models
    - AppSettingsRepository, Song, SongFile, SongRepository, SongLibrary, SongLibraryScanner, SongLibraryScanResult, SongPathUtils, Gig, SongSet, GigSong, GigRepository, ChordProDocument, ChordProKeySpec, ChordProKeyTransposer, ChordProKeyTransposeResult, ChordProDirectiveCatalog, ChordProDirectiveSpec, ChordProSongSlice, TextToChordProConverter, TextToChordProOptions, TextToChordProConversionSummary, TextCompatibilityScanner, TextCompatibilityReport, TextCompatibilityIssue, ChordProSongStore, ChordProPreferencesRepository, ChordInstrument, InstrumentProfile, InstrumentTuning, BuiltInInstrumentCatalog, InstrumentTuningRepository, ParsedChord, ChordInversion, ChordInversionFilter, ChordNameFormatter, ChordCatalog, ChordChart, ChordVoicingType, BuiltInChordLibrary, ChordChartGenerator, ChordChartSearchService, ChordChartFavoritesRepository, SongMetadata, MetadataPreferences, MetadataQuery, MetadataCandidate, MetadataReleaseOption, FilenameMetadataParser, ChordProMetadataMerger, MetadataLookupService, MetadataCacheRepository, MetadataRemoteSource, DataTransferManifest, DataTransferBundle, DataTransferSelection, ExportableSongEntry, ImportConflict, ImportSummary, ArchivePathValidator, ArchiveMigrator, BandMoleArchiveCodec, DataTransferFileGateway, ChordProDiscoverySource, DiscoveryCandidate, DiscoveryCustomSource, DiscoveryDownloadedSong, DiscoverySearchQuery, DiscoverySearchResult, DiscoveryCacheRepository, DiscoveryService, AutoScrollableText (Freezed), SongFormattingResult, SongInlineMarkupParser, SimpleSvgParser, AppTheme
```

---

## 3. Detailed Component Breakdown

### 3.1 Presentation Layer (`lib/src/features/.../presentation/`)

- **`MainView` (`lib/src/features/song_loader/presentation/views/main_view.dart`)**
  - Renders a dedicated top `AppBar` toolbar (`main_top_toolbar`) housing library/song actions including **Export song PDF** (`toolbar_export_pdf_button`, collapsing into a `More actions` overflow menu below `600 px`), a one-tap **Light / Dark mode** toggle (`toolbar_theme_toggle_button`, usable even in set mode), **Preferences**, and a contextual **Close set** button (`close_gig_set_button`) rendered **only** while working on an active gig set.
  - Hosts the Songs library (showing folder basename with full-path tooltip, song count badge, search + `aA` case-sensitivity toggle, confirmed song deletion via `songFileDeleterProvider` that leaves gig references visible as relinkable broken links, and unavailable-library guidance with an inline folder-recovery action when the remembered root is missing), embedded song display, Gigs panel, and Music Theory Studio (`ChartsPanelView`).
  - Persists root directory, selected song, and expanded folders via `appSettingsRepositoryProvider`, and delegates folder picking to `songLibraryDirectoryPickerProvider` (`SongLibraryDirectoryPickerHelper` + `file_picker` v13 on Windows/Linux with `zenity`/`kdialog` fallback, `AndroidSafLibrary` on Android, `AppleBookmarkLibrary` on macOS/iOS, and `reconnectWebSongDirectory` / `pickWebSongDirectory` on Web). On Web, displays a localized session-only info indicator (`web_session_only_library_indicator`) whenever the browser folder cannot write through directly to disk.
  - Dispatches song loading to `SongLoaderController`, while `SongLoaderEffectsListener` handles success/error outcomes via a lifecycle-safe listener. On load, runs `TextCompatibilityScanner.scan` (`isChordPro: song.file.isChordPro`) and surfaces an actionable **Inspect & Fix Characters** banner (`main_character_compatibility_banner`, clamped to `>= 1` issue count when `isMalformed`) above `SongView` outside Set Mode when encoding or syntax-breaking issues are detected.
  - Uses responsive panel tabs on narrow screens and a side-by-side library on wide screens. When a gig song opens in set mode, it blocks library and tab input until **Close set** is selected.
  - Uses the centralized router for standalone lyrics, editor, charts, metadata, data-transfer, and preferences routes; the performance song display and Charts tab are embedded in `MainView`.
  - Resets transpose state before opening non-ChordPro songs so the lyrics view starts at concert pitch for plain text files.

- **`GigsPanelView` (`lib/src/features/song_groups/presentation/views/gigs_panel_view.dart`)**
  - Presents gig/set selection, editing, reordering, song assignment, deterministic filename-heuristic missing-song recovery (`SongRelinkMatcher` + `SongRelinkDialog`), and complete gig setlist PDF booklet export (`BandMolePdfExporter.exportGigSetlist` + `pdfFileSaverProvider`).
  - `GigsController` holds selected gig, set, and active song indices; previous/next navigation crosses set boundaries without wrapping after the last set.

- **`ChordProEditorView` (`lib/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart`)**
  - Coordinates raw ChordPro editing, instrument-aware/left-handed live `SongTextRenderer` preview (with local `{image}` asset loading via `song_asset_loader.dart`), and modular child widgets: `ChordProPaletteDock`, `ChordProChordPalette`, `ChordProDirectivePalette` (`chordpro_palettes.dart`), `ChordProOutlinePanel` (`chordpro_outline_panel.dart`), `ConversionPreviewDialog` (`conversion_preview_dialog.dart`), `CharacterCompatibilityDialog` (`character_compatibility_dialog.dart`), and editor dialogs (`chordpro_editor_dialogs.dart`).
  - Integrates a **Change key** action (`editor_change_key` / narrow overflow item, disabled for read-only `.txt`) backed by `ChangeKeyDialog`, `ChordProKeyTransposer`, and `ChordProDocument.transposeToKey` (requiring a valid `{key}`/`{meta: key}` directive, offering a quick `{key: }` insert helper if absent, scoping to the active `{new_song}` slice, transposing `{key}`, inline `[Chord]` tokens with target-key sharp/flat spelling, and `{define}`/`{chord}` directives while preserving comments, `[*annotation]` markers, `{start_of_tab}`, delegated blocks, BOM, and line endings without auto-saving), a **Check characters** action (`editor_check_characters` / narrow overflow item, also launchable automatically via `ChordProEditorRequest.openCharacterCheckOnStart`) opening the virtualized `CharacterCompatibilityDialog` (`CustomScrollView` + `SliverList.builder` with per-category toggles, highlighted visible markers including trailing spaces/tabs `[SPACE×N]`/`[TAB]`, jump-to-line navigation, and custom `U+FFFD` replacement inputs), a **Chord charts** toolbar button (`editor_open_charts`, also triggered from **Search chord...** in `ChordProChordPalette`) that opens `ChartsPanelView` in picker mode to insert either an inline `[Chord]` or a `_preferredLineEnding`-preserving `{define: ...}` directive directly into the active ChordPro document, and an **Import metadata** button (`editor_open_metadata`) opening `/metadata`.
  - Surfaces **In This Song**, cursor-aware enharmonic **Key Chords** (`ChordProDocument.keyForOffset` + `ChordProDirectiveCatalog.diatonicChordsForKey`), and starred Song Charts **Favorites** in the Chords tab; persists **Recent** directives (`recentDirectivesPrefsKey`, updated on tap and drag-and-drop) and palette collapsed state (`paletteCollapsedPrefsKey`) via `appSettingsRepositoryProvider`, while preserving directive filter/category state across tab switches.
  - Consumes `ChordProSongStore` and `ChordProPreferencesRepository` (persisting both global custom directives and the custom chord palette in SQLite) via Riverpod providers (`chordpro_song_store_provider*.dart`, `chordpro_preferences_provider*.dart`) without importing `dart:io` or `SharedPreferences` directly.
  - `ChordProDocument` preserves comments, unknown directives, whitespace, and line endings, skips delegated `{start_of_abc}`/`{start_of_ly}`/`{start_of_svg}` interiors in `directives`/`sections`/`songSlices`/`usedChords`, scopes `moveSection` to each `ChordProSongSlice`, and delegates conservative plain-text conversion (`convertDetailed`) to `TextToChordProConverter` (detecting Unicode first-line `Title - Artist` headers, colon and colon-less preamble metadata, `Chords:` headings above plain-text chord definitions with automatic high-fret `base-fret` normalization, full section headers with inline colon/dash progressions & chorus recall, 4–7 line ASCII tablature staves preserving tuning rows above tabs, structured inline/multi-line chord grids, BOM/NBSP-safe bar/dash/slash progressions, and chord-over-lyric lines while flagging ambiguous lines). Clicking **Convert to ChordPro** opens `ConversionPreviewDialog` so the user can toggle individual heuristics, inspect diff-highlighted Before/After output, and jump directly to flagged ambiguous lines before unlocking the buffer. Confirmed character repairs on `.txt` files set `_plainTextRepaired` without forcing conversion, allowing direct UTF-8 `.txt` saves (`ChordProSongStore.save(..., preservePlainText: true)`) or subsequent **Convert to ChordPro** saving into a separate `.chopro` file (with explicit overwrite confirmation if the destination exists). Unchecked mixed/legacy line endings are preserved verbatim on save (`TextCompatibilityScanner.hasMixedOrLegacyLineEndings`).
  - Captures `AppLocalizations` before every `showDialog` call (same pattern in `DataTransferView._promptConflict`) so Discard/Cancel route pops under `GoRouter` never look up ancestors on a deactivated `BuildContext`. Supports keyboard shortcuts (`Ctrl+S`, `Esc`), keyboard-accessible section reordering, and a dirty-editor guard (Save, Discard, or Cancel restoring focus). When returning to `MainView` after a save, `MainView._openEditor` refreshes the song library and re-validates gigs so newly created `.chopro` files clear matching broken links immediately. Android SAF write behavior still requires device-level verification.

- **`ChartsPanelView` (`lib/src/features/song_charts/presentation/views/charts_panel_view.dart`)**
  - Embedded in `MainView`'s **Music Theory Studio** tab (`charts_tab`, scrollable compact tab bar on narrow screens and ellipsized tooltipped tab on wide screens), reachable via the `/charts` route, and reusable as an inline `[Chord]` / `{define}` picker inside `ChordProEditorView`.
  - Supports **12 instruments** via `InstrumentPickerDialog`, **33 built-in alternate tunings** plus 4–7 string **Custom Tunings** (`CustomTuningDialog`), `ChordSearchDropdown` (backed by `ChordCatalog` with >950 combinations + dynamic slash/polychord search by symbol, alias, or full name with `ArrowDown`/`ArrowUp`/`Enter`/`Esc` keyboard navigation), `ChordShorthandHelpDialog` (8-category searchable notation help with **Copy** and **Try** actions), interactive **Inversion Filter** chips (`All`, `Root`, `1st`, `2nd`, `3rd`), stacked **Polychord** (`Upper|Lower`) voicing generation & Upper/Lower tone labels, prominent `ChordNameFormatter` full musical names on every card & summary banner, unified or individual **Diagrams / Voicings / Fingerings** filtering, 120 ms debounced search (`onSubmitted` immediate), **Left-handed** diagram mirroring, **All instruments** favorites browsing with non-standard tuning badges and **All voicings** jump, dismissible persistence error banners, `{define}` copy/insert actions, and desktop keyboard shortcuts (`Ctrl+F`, `Esc`, `Alt+1`/`Alt+2`/`Alt+3`).
  - Outside editor picker mode, renders a 4-mode Theory Studio switcher (**Chords** | **Scales & Modes** | **Circle of Fifths** | **Licks**): `ScalesModesView` + `ScalesModesHelpDialog` + `ScaleFretboardWidget` (`ScaleLibrary`, 32 scales across Diatonic, Modes, and Synthetic/World families with enharmonic spelling, Parallel/Relative comparison, Notes/Degrees, Position Boxes 1–5 / Piano keyboard strip, clickable diatonic triads/7ths, and searchable contextual `?` help), `CircleOfFifthsView` + `CircleOfFifthsHelpDialog` (`CircleOfFifths`, `CircleOfFifthsPainter`, `KeySignatureStaffPainter` with polar tap hit-testing, keyboard sector/ring chips, treble key signature staff, related modulation keys, progressions, **Sync with Open Song** using `MainView`'s active song `{key}` + `songTransposeProvider`, and searchable contextual `?` help), and `LicksPanelView` + `CustomLickDialog` + `LickTabHelpDialog` (`GuitarLick`, `BuiltInGuitarLicks` with 42 curated licks, `-6..+6` key transposition, favorites, custom lick CRUD persisted in `bandmole.db` v4 & Backup Archive v4, **View scale** jump, and `{start_of_tab}` export).

- **`SongView` (`lib/src/features/lyrics_scroller/presentation/views/song_view.dart`)**
  - The primary performance display (`ConsumerStatefulWidget`).
  - Accepts raw song lyrics text via its constructor.
  - Wraps `AutoScrollableTextWidget` and renders cohesive Material 3 `FilledButton` / `FilledButton.tonal` controls for text size (`TEXT`), chord transposition (`KEY`), **Capo Calculator** (`CapoAdvisor` / `CapoCalculatorDialog`), **Visual Stage Metronome** (`StageMetronomeConfig` / `StageMetronomeBar` with BPM `+/-`, Tap Tempo, Time Signature, beat LEDs, and optional synthesized click via `offlineAudioPlayerProvider`), scroll start/stop & boundary jumps (`SCROLL`), and scroll speed (`SPEED`) inside a labelled side rail on wide viewports (`>= 600 px`) or a compact full-width bottom control bar on narrow viewports (`< 600 px`), paired with a rounded gig-navigation banner when set mode is active and configurable Bluetooth HID foot-pedal `CallbackShortcuts` (`pedalBindingsProvider`, disabled by default).
  - Exposes chord transposition controls only for ChordPro songs and forwards the active semitone offset into the lyric formatter.
  - Interacts with state through a single Riverpod notifier:
    - Reads `autoScrollableTextProvider` for font size, speed, scroll toggle, and boundary flags.
    - Dispatches all scroll-related actions via `autoScrollableTextProvider.notifier`.
    - Reads `songTransposeProvider` for chord transposition state.
  - Disables the scroll speed controls when the rendered lyrics fit within the viewport, and recalculates that enabled state when the window is resized.

- **`PreferenceView` (`lib/src/features/preferences/presentation/views/preferences_view.dart`)**
  - Renders a centered `maxWidth: 720` card layout containing the **Appearance** Dark mode switch (synced with `appThemeProvider` and the top toolbar toggle), the promoted **Backup & Restore (Import / Export)** card navigating to `/data-transfer`, the **Bluetooth Stage Foot-Pedal** card (`PedalPreferencesCard`, collapsed when disabled, offering AirTurn/PageFlip and Setlist Arrows presets and persisted via `pedalBindingsProvider` + portable ZIP backups), the **Online Song Discovery** card (`DiscoveryPreferencesCard` for adding/removing custom GitHub/JSON catalog sources via `_AddDiscoverySourceDialog` and clearing the discovery cache while keeping `PreferenceView` single-`Scrollable`), and the grouped **Metadata Lookup (MusicBrainz)** settings card (filename matching, automatic lookup, responsive side-by-side release/no-match dropdowns, and clearing the offline metadata cache). Supports `Esc` dismissal.

- **`SongDiscoveryView` (`lib/src/features/song_discovery/presentation/views/song_discovery_view.dart`)**
  - Reachable via the guarded `/discover` route (`SongDiscoveryRequest` → `SongDiscoveryOutcome`) from **Find Songs Online** in `MainView`'s top toolbar and narrow overflow menu (disabled during active Set Mode).
  - Lets users search by title/keyword, artist, instrument, and source (`All Sources`, `OzBCoz`, `Public Domain / GitHub`, `Custom`) or paste a direct `.pro`/`.cho`/`.chopro`/`.chordpro` URL via `_ImportUrlDialog`.
  - Adapts between a wide split-pane (`>= 960 px`) and a narrow results/preview view with **Back to results** (`< 960 px`), offering **Formatted** (`SongTextRenderer`) vs. **Raw Source** preview, automatic Phase 1 `TextCompatibilityScanner` portability cleanup, source attribution & copyable source URL, a safe library subfolder picker (`(Library root)`, existing subfolders, or `+ Create new subfolder...`), an `ArchivePathValidator`-checked filename field, Overwrite/Rename/Cancel confirmation, writes via `ChordProSongStore` (`relativeDirectory` + `createSubfolders`), and post-import **Open Song** / **Open in Editor** actions that refresh `MainView` and gig broken links.

- **`DataTransferView` (`lib/src/features/data_transfer/presentation/views/data_transfer_view.dart`)**
  - Reachable via the `/data-transfer` route from `PreferenceView`.
  - Presents **Export** and **Import** tabs with tri-state category and individual item selection across Gigs & Sets, Favorite Chord Charts, Global Custom Directives, Portable Settings, and Song Files.
  - Displays pre-import validation errors, non-fatal broken-link warnings cards, interactive `ConflictResolutionDialog` (**Overwrite**, **Skip**, **Overwrite All**, **Skip All**, **Cancel**), completion summaries, and refreshes active theme/chart/metadata providers after a committed import. Supports `Esc` to dismiss.

- **`MetadataReviewView` (`lib/src/features/metadata/presentation/views/metadata_review_view.dart`)**
  - Reachable via the guarded `/metadata` route from both `ChordProEditorView` and `MainView` (`MetadataReviewRequest` → `MetadataReviewOutcome`).
  - Delegates lookup, credit enrichment, release-switch updates (preserving manual edits on unrelated fields), stale-response & post-dispose guards, and directive previews to `MetadataReviewController`.
  - Pre-fills queries via `FilenameMetadataParser` (using DB-seeded `filename_ignored_tokens`), presents MusicBrainz attribution and release options ranked to strongly prefer official original studio albums via MusicBrainz `release-group` primary/secondary types (`MetadataReleaseOption.compareOriginalAlbumPreference`) with release-type context in `displayLabel`, defaults to filling missing fields only, requires explicit opt-in to overwrite existing directives, supports manual editing and repeated composer/lyricist input, displays an inline **ChordPro directives to write** preview card, pins Cancel/Apply in a responsive wrapping `Scaffold.bottomNavigationBar`, and adapts between wide split-pane and narrow tabbed layouts.

- **`AutoScrollableTextWidget` (`lib/src/features/lyrics_scroller/presentation/widgets/auto_scrollable_text_widget.dart`)**
  - Core scroll rendering engine extending `ConsumerStatefulWidget` with `TickerProviderStateMixin`.
  - Manages a local `ScrollController` attached to a `SingleChildScrollView`.
  - Computes dynamic linear scroll durations based on `scrollSpeed`, `maxScrollExtent`, and `offset`.
  - Listens to `autoScrollableTextProvider` state updates, including `pendingCommand`, to adjust active animations and handle jump requests.
  - Observes viewport metric changes so resize events trigger a fresh boundary check, keeping `isAtStart`, `isAtEnd`, and the scroll speed control state in sync with the layout.
  - Intercepts scroll notifications via `NotificationListener<ScrollNotification>` to detect user touches and naturally completed scrolls.
  - Renders parsed song content through `SongFormatter` and `SongTextRenderer`, preserving plain text lyrics while adding isolated multi-song `{new_song}` documents, ChordPro 6.101 metadata, generic conditional directive filtering (`activeInstrument` from `songChartsControllerProvider` plus optional `activeSelectors`), local `{image}` loading (`song_asset_loader.dart`), distinct `Tab`/`Grid` styling, `{titles}` alignment, explicit `{column_break}` wide columns, XML-entity-aware inline markup (including clickable validated `http`/`https` `<span href="...">` and `<a href="...">` links launched cross-platform via `ExternalUrlLauncher`) and `viewBox`-aware offline SVG rendering, transposed `{define}`/`{chord}` diagrams (resolved via `buildTransposedChordDefinitionResolver` with alias-aware favorite preference, barre arcs, chromatic shift fallback, and deduplicated sibling keys), left-handed mirrored chord diagrams, tap-to-inspect chord popovers (displaying `ChordNameFormatter` full musical names and polychord `Upper:`/`Lower:` layers, preferring saved favorites via `ParsedChord.normalizeChordKey`, and disabled while scrolling), styling directives, and single-column auto-scrolling (`allowMultiColumnLayout: false`, since multi-column layout only suits songs that fit on one screen).

- **Supporting Widgets (`lib/src/core/widgets/`)**
  - `FretboardDiagramPainter`: Shared fretboard diagram `CustomPainter` (`FretboardDiagramSpec`, `FretboardBarreSpec`) supporting 4–7 strings, barre capsules, active tuning string labels, 5-string banjo short-string peg offset, and horizontal left-handed mirroring, used by both `ChordDiagramWidget` and `SongTextRenderer`.
  - `KeyboardDiagramPainter`: Shared 1–3 octave keyboard `CustomPainter` / `KeyboardDiagramWidget` supporting highlighted roots (`onTertiary` contrast), flat/sharp enharmonic note labels (`preferFlats`), and multi-octave stacked polychords, used by both `ChordDiagramWidget` and `SongTextRenderer`.

---

### 3.2 State Management & Application Logic (`lib/src/features/.../presentation/providers/`)

State management uses Riverpod:

1. **`AutoScrollableTextNotifier` (`auto_scrollable_text_provider.dart`)**
   - Manages the core reading session state encapsulated in the Freezed model `AutoScrollableText`.
   - Fields tracked: `isScrolling`, `isAtStart`, `isAtEnd`, `scrollSpeed` (1-99), `textFontSize` (min 8.0), and `pendingCommand` for one-shot jump actions.
   - Manages state transformations:
     - `increaseTextFontSize`
     - `decreaseTextFontSize`
     - `increaseScrollSpeed`
     - `decreaseScrollSpeed`
     - `toggleIsScrolling`
     - `setIsScrolling`
     - `jumpToStart`
     - `jumpToEnd`
     - `clearPendingCommand`
     - `resetScrollState`
     - `setPositionState`
   - `setPositionState()` is called after initial layout and after viewport metric changes so boundary flags stay accurate when the window size changes.
   - Defined via manual `NotifierProvider`.

2. **`AppThemeNotifier` (`app_themes_provider.dart`)**
  - Manages global theme state as an `AsyncNotifier<ThemeData>` for the simplified Material 3 Light/Dark pair (`AppTheme.light`, `AppTheme.dark`).
  - Asynchronously loads persisted preferences from disk during `build()`, transparently migrating legacy stored values (`blueLight`/`greenLight` → `light`, `blueDark`/`greenDark` → `dark`), and falls back to `AppTheme.dark`.
  - Exposes `setAppTheme(AppTheme)` and `toggleTheme()` (used by the top toolbar toggle and `PreferenceView`), persisting updates via `preference_service.dart`.

3. **`SongTransposeNotifier` (`song_transpose_provider.dart`)**
   - Manages the semitone offset used to transpose displayed chords.
   - Exposes increment, decrement, and reset actions for the lyrics view.

4. **`SongLoaderController` (`song_loader_controller.dart`)**
   - Manages the song-loading workflow as an `AsyncNotifier<Song?>`.
   - Dispatches repository calls for song file selection and loading.
   - Exposes loading, success, and error states to `SongLoaderEffectsListener`, which reacts with snackbars and invokes the loaded-song callback after the current frame has settled.

5. **`GigsController` (`gigs_controller.dart`)**
   - Manages gig/set CRUD, normalized uniqueness validation, broken-link load validation (`GigLoadValidator`), and performance set-mode navigation across sets.

6. **`SongChartsController` (`song_charts_controller.dart`)**
   - Manages the active `ChordInstrument` (12 instruments backed by `InstrumentProfile`, `InstrumentTuning`, and `BuiltInInstrumentCatalog`), active per-instrument tuning (`song_charts_selected_tunings`), user-defined custom tunings (`InstrumentTuningRepository`), persisted **Left-handed** diagram preference (via `appSettingsRepositoryProvider`), chord search query, aspect filter (All / Diagrams / Voicings / Fingerings), active `ChordInversionFilter` (`All` / `Root` / `1st` / `2nd` / `3rd`), LRU-backed `ChordChartSearchService` results, SQLite-persisted favorites (via `chordChartFavoritesRepositoryProvider`), typed `SongChartsError` banners, and `ref.mounted` guards after async gaps so rapid unmount does not throw `UnmountedRefException`.

7. **`MetadataPreferencesController` (`metadata_preferences_provider.dart`)**
   - Manages persisted MusicBrainz lookup preferences (`enableFilenameMatching`, `enableAutomaticLookup`, `releaseSelectionMode`, `noMatchBehavior`, plus runtime `cacheTtlDays`, `confidentScoreThreshold`, `searchResultLimit`, `rateLimitMs` floored at `>= 1000 ms`, and `baseUrl`).

8. **`MetadataReviewController` (`metadata_review_controller.dart`)**
   - `ChangeNotifier` coordinating filename query seeding (using DB-backed `filename_ignored_tokens`), MusicBrainz search and credit enrichment with monotonic generation and `_disposed` lifecycle guards against stale or post-dispose async callbacks, release-switch updates that preserve manual edits on unrelated fields, fill-missing-first defaults, explicit overwrite toggles, and live ChordPro directive previews.

---

### 3.3 Data & Infrastructure Services (`lib/src/core/data/` & `lib/src/features/.../data/`)

- **`bandmole_database.dart` & `sqlite_app_settings_repository.dart` (`lib/src/core/data/`)**
  - `BandMoleDatabase` manages the unified native SQLite database (`bandmole.db`, schema v5) behind `bandMoleDatabaseProvider`, performing one-time automatic migration from legacy split feature databases (`bandmole_editor.db`, `bandmole_charts.db`, `bandmole_metadata_cache.db`) and v1/v2/v3/v4 → v5 schema upgrades (backfilling `tuning_id = 'standard'` on existing favorites, adding `is_reentrant`/`is_custom`/`short_string_capo` on `instrument_tunings`, creating `guitar_licks` & `favorite_licks`, and creating `discovery_catalog_cache` & `discovery_custom_sources`), clearing cached `_databaseFuture` on transient open failure so retries recover cleanly, and seeding lookup tables (`editor_chord_palette`, `instrument_tunings` for all 12 instruments, `starter_chords`, `guitar_licks` with 42 curated licks, `filename_ignored_tokens`). During `flutter test`, `bandMoleDatabaseProvider` returns `null` so unit/widget tests never touch the developer's AppData database.
  - `SqliteAppSettingsRepository` implements `AppSettingsRepository` (`app_settings` table with automatic read-through migration from legacy `SharedPreferences`), with `SharedPreferencesAppSettingsRepository` serving non-IO/Web and test environments.
- **`song_repository_impl.dart`**
  - Implements the repository boundary for file access.
  - Delegates file selection to a `SongFilePicker` and file-byte reading to a `SongFileReader`.
  - Returns `Song` models that carry a platform-neutral `SongFile` rather than a raw `dart:io File`.
- **`io_song_library_scanner.dart` / `web_song_library_scanner.dart` / `web_song_library_store.dart` / `web_directory_bridge*.dart`**
  - Implements the pure-Dart `SongLibraryScanner` contract behind conditional IO/Web providers (`song_library_scanner_provider*.dart`).
  - On native platforms, `IoSongLibraryScanner` recursively scans local directories (activating macOS/iOS security-scoped bookmarks via `AppleBookmarkLibrary` first when applicable) or Android SAF `content://` trees, captures unreadable-path warnings for display in `MainView`, sets `rootUnavailable: true` when a remembered root does not exist, and feeds gig load validation (`GigLoadValidator`).
  - On Web, `WebSongLibraryScanner` and `WebSongFileReader` read from `WebSongLibraryStore` (scoped via `webSongLibraryStoreProvider`), backed by pure `dart:js_interop` File System Access API (`showDirectoryPicker` with IndexedDB handle persistence and `reconnectWebSongDirectory`) and `<input webkitdirectory>` fallback.
- **`song_library_directory_picker.dart`, `cross_platform_song_file_picker.dart`, `android_saf_library.dart`, `apple_bookmark_library.dart`**
  - `SongLibraryDirectoryPickerHelper` normalizes and validates `initialDirectory` (walking up to the nearest existing ancestor, falling back safely, or omitting `initialDirectory`), wraps Windows `file_picker` directory picking with a retry-without-`initialDirectory` guard, and wraps Linux XDG Desktop Portal picking with a `zenity` → `kdialog` → actionable `StateError` fallback.
  - `CrossPlatformSongFilePicker` uses `file_picker` v13 across all native IO targets for single-file song selection (`.cho`, `.crd`, `.chopro`, `.chordpro`, `.pro`, `.txt`).
  - `AndroidSafLibrary` (`bandmole/android_library`) handles Android SAF tree grants, background-thread scanning/reading, truncating writes (`"wt"` / `truncate(0)`), binary `writeBytes`, and `deleteDocument`.
  - `AppleBookmarkLibrary` (`bandmole/apple_bookmarks`) persists and resolves native macOS/iOS security-scoped folder bookmarks (`MainFlutterWindow.swift` / `AppDelegate.swift`) across app restarts.

- **`preference_service.dart`**
  - Loads and saves `themeData` by enum string representation via `AppSettingsRepository` (with `SharedPreferences` fallback).

- **`sqlite_gig_repository.dart` / `shared_preferences_gig_repository.dart`**
  - `SqliteGigRepository` persists gigs and sets transactionally in the shared native SQLite database (`bandmole.db`) through `GigRepository`, migrating legacy JSON gig records from `bandmole_gigs_store`.
  - `SharedPreferencesGigRepository` persists gigs as JSON on Web (`localStorage`), catching storage quota errors to prune `metadataCacheRepositoryProvider` and retry once.

- **`io_chordpro_song_store.dart` / `web_chordpro_song_store.dart`**
  - Implements the pure-Dart `ChordProSongStore` contract behind conditional IO/Web providers (`chordpro_song_store_provider*.dart`).
  - `IoChordProSongStore` performs atomic temp-file-and-rename desktop writes (with fallback cleanup on Windows rename failure and case-sensitive paths on Linux/macOS) and delegates Android SAF writes to `AndroidSafLibrary.writeSong`; `WebChordProSongStore` writes through `WebSongLibraryStore`. Both support optional `preservePlainText: true` to atomically save character-repaired `.txt` files in place without forcing `.chopro` conversion, as well as `ArchivePathValidator`-checked `relativeDirectory` and `createSubfolders` for targeted online song imports.

- **`sqlite_chordpro_preferences_repository.dart`**
  - Implements `ChordProPreferencesRepository` behind conditional IO/stub providers (`chordpro_preferences_provider*.dart`).
  - Persists global custom directives (`custom_directives`) and custom editor chords (`editor_chord_palette`) in `bandmole.db` with one-time migration from legacy `SharedPreferences` (`chordpro_custom_directives`), stores hint dismissal via `AppSettingsRepository`, and provides `SharedPreferencesChordProPreferencesRepository` as a non-IO fallback.

- **`sqlite_chord_chart_favorites_repository.dart`, `sqlite_instrument_tuning_repository.dart` & `sqlite_guitar_lick_repository.dart`**
  - Implement `ChordChartFavoritesRepository`, `InstrumentTuningRepository`, and `GuitarLickRepository` behind conditional IO/stub providers (`chord_chart_favorites_provider*.dart`, `instrument_tuning_repository_provider*.dart`, `guitar_lick_repository_provider*.dart`).
  - Persist favorite chord charts keyed by instrument, chord name, and `tuning_id` in `bandmole.db` (`favorite_chord_charts`), user-defined custom tunings (`instrument_tunings` with `is_custom = 1`), and seeded/custom guitar licks + favorite licks (`guitar_licks`, `favorite_licks`), with `SharedPreferences` fallbacks for Web/non-IO.

- **`musicbrainz_client.dart`, `rate_limiter.dart`, `sqlite_metadata_cache_repository.dart`, `shared_preferences_metadata_preferences_repository.dart`**
  - `MusicBrainzClient` queries MusicBrainz WS/2 recordings and linked work relations via `package:http` through `RequestRateLimiter` (serialized FIFO queue with `>= 1000 ms` minimum spacing, default `1100 ms`), attaches a build-derived `User-Agent` on native targets (omitted on Web via `omitUserAgentHeader: kIsWeb` for Fetch compliance), and performs a bounded single retry honoring `Retry-After` (`1–5 s`) on HTTP `503`/`429`.
  - `SqliteMetadataCacheRepository` stores search results (`metadata_lookup_cache`, bounded LRU `maxEntries = 250` with `pruneExpired()`) and independent recording credits (`metadata_work_credits_cache`) in `bandmole.db`, with `SharedPreferencesMetadataCacheRepository` as a non-IO fallback.
  - `SharedPreferencesMetadataPreferencesRepository` persists `MetadataPreferences` through `AppSettingsRepository` (`app_settings` on native, `SharedPreferences` on non-IO).

- **`data_transfer_service.dart`, `io_data_transfer_file_gateway.dart`, `web_data_transfer_file_gateway.dart`**
  - `DataTransferService` orchestrates full and selective snapshot loading, portable settings filtering (excluding machine-local paths), ZIP encoding/decoding through `BandMoleArchiveCodec` (schema v5 with `ArchiveMigrator` v1 → v2 → v3 → v4 → v5, `data/custom_tunings.json`, strictly validated `data/custom_licks.json`, and strictly validated `data/discovery_sources.json`), conflict detection across all eight categories (gigs, favorites, custom tunings, custom licks, custom directives, custom online discovery sources, portable settings, songs), silent byte-for-byte reuse of identical local song files, and atomic commit/rollback combining unified SQLite `BandMoleDatabase` transactions with `StagedSongImport` (plus full repository-level rollback when running without a unified SQLite handle).
  - `IoDataTransferFileGateway` (behind conditional IO/Web providers `data_transfer_file_gateway*.dart`) integrates `file_picker` v13 (`saveFile`/`pickFile`), temp-directory staged file writes with backup/restore rollback on desktop, and `AndroidSafLibrary` binary `writeBytes` staging/rollback on Android; `WebDataTransferFileGateway` exports `.zip` Blobs via DOM-attached `<a>` downloads, imports via `FilePicker.pickFile`, and stages Web writes with rollback.

- **Offline Audio Preview & Pure-Dart PDF Export (`lib/src/core/audio/`, `lib/src/core/data/pdf_file_saver*.dart`, `lib/src/features/data_transfer/domain/bandmole_pdf_exporter.dart`)**
  - `OfflineAudioSynth` synthesizes 16-bit PCM WAV buffers in pure Dart for chords, scales, transposed guitar licks, and metronome clicks; conditional `OfflineAudioPlayer` (`_io.dart`, `_web.dart`, `_stub.dart`) plays audio offline across Desktop and Web via `offlineAudioPlayerProvider`.
  - `BandMolePdfExporter` generates portable PDF 1.4 documents in pure Dart for individual songs (metadata, vector chord diagrams, aligned chords/lyrics, tabs, page numbers) and gig setlist booklets (cover, TOC, set dividers, missing-file markers), saved via conditional `PdfFileSaver` (`_io.dart`, `_web.dart`, `_stub.dart`).

---

### 3.4 Domain Models (`lib/src/core/domain/` & `lib/src/features/.../domain/`)

- **`AppSettingsRepository` (`lib/src/core/domain/app_settings_repository.dart`)**
  - Pure-Dart key-value contract decoupling feature controllers and views from direct `SharedPreferences` or SQLite dependencies.

- **`Song` (`song.dart`)**
  - Represents a loaded song file.
  - Contains `file` (`SongFile`), `text` (`String?`), `isMalformed` (`bool`), and optional `rawBytes` (`Uint8List?`, retained by `SongRepositoryImpl` so `TextCompatibilityScanner` can inspect UTF-16 BOMs and raw Windows-1252 / malformed UTF-8 byte sequences).
  - Exposes `canTranspose` so the UI can distinguish ChordPro songs from plain text songs.

- **`SongFile` (`song_file.dart`)**
  - A platform-neutral handle for a selected song file path.
  - Provides extension-based ChordPro detection used to decide whether transpose controls should be enabled.

- **`SongRepository`, `SongLibrary`, `SongLibraryScanner`, `SongPathUtils` (`lib/src/features/song_loader/domain/`)**
  - Platform-neutral contracts and helpers for picking/loading song files, scanning root libraries with structured `SongLibraryScanResult` warnings, and normalizing root-relative song paths (`SongPathUtils.relativePath`).

- **`Gig`, `SongSet`, `GigSong`, `GigRepository` (`lib/src/features/song_groups/domain/`)**
  - Model gig/set ordering and relative song references behind the gig persistence contract.

- **`ChordProDocument`, `ChordProDirectiveCatalog`, `TextToChordProConverter`, `TextCompatibilityScanner`, `ChordProSongStore`, `ChordProPreferencesRepository` (`lib/src/features/chordpro_editor/domain/`)**
  - Pure-Dart ChordPro 6.101 directive catalog (`ChordProDirectiveCatalog` covering all 7 categories, aliases, smart insertion templates, tooltips, and diatonic key chords), document parser (`ChordProDocument` with multi-song `{new_song}` slices, section reordering, custom-directive validation), deterministic plain-text converter (`TextToChordProConverter` recognizing Phase 5 chord tokens including `6/9`, `6ad9`, `7alt`, `dim5`, `b5`, and `Upper|Lower` polychords while guarding English words), cross-platform text/encoding compatibility analyzer (`TextCompatibilityScanner`), and platform-neutral persistence contracts.

- **`ChordInstrument`, `InstrumentProfile`, `InstrumentTuning`, `BuiltInInstrumentCatalog`, `ParsedChord`, `ChordInversion`, `ChordInversionFilter`, `ChordNameFormatter`, `ChordCatalog`, `ChordChart`, `BuiltInChordLibrary`, `ChordChartGenerator`, `ChordChartSearchService`, `ChordChartFavoritesRepository`, `InstrumentTuningRepository`, `ScaleLibrary`, `CircleOfFifths`, `GuitarLick`, `BuiltInGuitarLicks`, `GuitarLickRepository` (`lib/src/features/song_charts/domain/`)**
  - Pure-Dart 12-instrument catalog and 33 built-in tunings (including 5-string banjo short-drone capo physics and octave-aware `{meta: tuning}` hint resolution), expanded chord parser (sharps, flats, altered 5ths, diminished/half-diminished aliases, `6add9`/`6ad9`, extensions/omissions, computed `ChordInversion`, interactive `ChordInversionFilter`, `intervalFormula`, and `Upper|Lower` polychords), `ChordNameFormatter` (with pluggable `ChordNameVocabulary`), structured `ChordCatalog` (>950 entries + 8-category shorthand table), curated open shapes and movable barre/shell templates, dynamic per-window fretted & 1–3 octave keyboard voicing generator (with inversion bass filtering, re-entrant slash bass, upper-finger barres, Piano inversions/spreads, stacked polychord layers, and multi-factor ranking), tuning- and inversion-aware bounded LRU search service, 32-scale/mode theory engine (`ScaleLibrary` with enharmonic spelling, canonical Circle-of-Fifths parent major keys, and banjo-capo/box fretboard solving), 12-sector `CircleOfFifths` (enharmonic key signatures, modulations, progressions, and `{key}` sync), 42-lick `BuiltInGuitarLicks` + token-aware transposable `GuitarLick`, and favorites/custom-tuning/guitar-lick repository contracts.

- **`SongMetadata`, `MetadataPreferences`, `MetadataQuery`, `MetadataCandidate`, `MetadataReleaseOption`, `FilenameMetadataParser`, `ChordProMetadataMerger`, `MetadataLookupService`, `MetadataCacheRepository`, `MetadataRemoteSource` (`lib/src/features/metadata/domain/`)**
  - Pure-Dart metadata models for all 7 Release 5 fields, configurable preferences, filename heuristic parsing with injectable ignored tokens, safe ChordPro extraction/merge/preview (preserving UTF-8 BOM, comments, unknown directives, line endings, `{meta: key: value}`, and repeated `{composer}`/`{lyricist}` directives), and offline-first cache-backed lookup orchestration.

- **`BandMoleArchiveCodec`, `ArchiveMigrator`, `ArchivePathValidator`, `DataTransferBundle`, `DataTransferSelection`, `DataTransferFileGateway` (`lib/src/features/data_transfer/domain/`)**
  - Pure-Dart ZIP archive encoder/decoder validating ZIP integrity, `manifest.json` structure and schema version (running extensible migrations or rejecting unmigratable versions), JSON payload schemas, and relative song path containment (rejecting traversal and absolute paths while flagging missing/broken gig song references as non-fatal warnings).

- **`AutoScrollableText` (`auto_scrollable_text.dart`)**
  - An immutable Freezed value object representing reading and scrolling state (with `AutoScrollableTextNotifier` persisting the user's preferred default font size).
  - Includes `pendingCommand` so jump navigation can be expressed as part of the same state object that stores scrolling flags and user preferences.

- **`SongFormattingResult` / `SongSection` / `SongLine` (`song_formatting.dart`)**
  - Pure Dart formatting models that parse plain lyrics or full ChordPro 6.101 charts into renderable sections and multi-song `{new_song}` slices, supporting metadata (including `{meta: tuning}`), conditional `%{key|true|false}` interpolation, delegated ABC/LilyPond/SVG blocks, inline Pango-style markup, local `{image}` assets, conditional directive filtering across all 12 instrument aliases and generic/negated selectors, transposed inline `{chord}` and `{define}` diagrams (fretted and keyboard), per-line style overrides, and semitone transposition (including `Upper|Lower` polychords, `6/9` chords, and `Cb5`/`Fb5` flat-5 chords).
  - `SongTextRenderer` localizes app-owned metadata chip labels and default section headings via `AppLocalizations` while leaving song content and user-authored labels untouched.

- **`AppTheme` (`app_themes.dart`)**
  - An enum (`light`, `dark`, defaulting to `dark`) paired with Material 3 `ColorScheme.fromSeed` themes in `appThemeData` and automatic legacy storage migration (`blueLight`/`greenLight` → `light`, `blueDark`/`greenDark` → `dark`).

---

## 4. Key Data & Control Flows

### 4.1 Song Selection & Loading Flow

```text
[User opens the Songs Panel]
  -> MainView restores or selects the persisted root directory
  -> songLibraryScannerProvider (IoSongLibraryScanner / WebSongLibraryScanner) scans Android SAF, native filesystem (with Apple bookmarks on macOS/iOS), or WebSongLibraryStore and returns files + warnings
  -> GigLoadValidator checks saved relative song references for missing files
  -> Missing assignments can be manually relinked; unresolved references remain broken links
  -> User selects a song and SongLoaderController loads it through SongRepository
  -> Decode bytes as UTF-8
     - Success: isMalformed = false
     - Failure: fallback with allowMalformed = true, isMalformed = true
  -> SongLoaderEffectsListener resets transpose state for plain-text songs
  -> MainView displays the loaded song in its embedded SongView

[User selects a gig song]
  -> GigsController enters set mode and tracks the active set/song indices
  -> MainView blocks Songs library and tab input while set mode remains active
  -> Previous/next moves across set boundaries; Close set clears active navigation
```

### 4.2 Auto-Scroll Execution & Animation Flow

```text
[User taps Play Icon]
  -> SongView calls autoScrollableTextProvider.notifier.toggleIsScrolling()
  -> Riverpod emits updated AutoScrollableText (isScrolling: true)
  -> AutoScrollableTextWidget.manual listener detects state change
  -> Calculates duration = (maxScrollExtent - offset) / (scrollSpeed * 2.5)
  -> ScrollController.animateTo(maxScrollExtent, curve: Curves.linear)
  -> Scroll notifications update setPositionState(screenOffset, screenMaxExtent)
  -> User manually touches / drags -> setIsScrolling(false), halts animation
  -> User taps Stop -> ScrollController.jumpTo(offset), setIsScrolling(false)
  -> Reaches bottom -> ScrollEndNotification triggers setIsScrolling(false)
```

### 4.3 Jump Navigation Flow

```text
[User taps 'Go to end' / 'Go to start']
  -> SongView calls autoScrollableTextProvider.notifier.jumpToEnd() / jumpToStart()
  -> AutoScrollableTextNotifier sets pendingCommand on AutoScrollableText
  -> AutoScrollableTextWidget.manual listener consumes pendingCommand and clears it
  -> AutoScrollableTextWidget animates to minScrollExtent or maxScrollExtent
  -> Post-frame callback triggers setPositionState to update isAtStart and isAtEnd
  -> SongView rebuilds and the appropriate button disables automatically
```

---

## 5. Architectural Strengths

1. **Reactive UI State Binding**: Core UI controls subscribe to immutable state generated by Freezed through Riverpod.
2. **Robust Scroll Synchronization**: Post-frame callbacks and `ScrollNotification` listeners help avoid mutating provider state during Flutter build phases.
3. **Unified Command State**: Jump navigation uses the same notifier and model as the rest of the scroll controls, which keeps state transitions easier to follow and avoids stream lifecycle management.
4. **Presentation Controller Separation**: `SongLoaderController` keeps the file-picking workflow out of `MainView`, which leaves the view focused on user interaction and navigation.
5. **Declarative Routing**: `MyApp` uses `MaterialApp.router` with a centralized `GoRouter`, which standardizes route handling across the app and makes future deep-link support easier to add.
6. **Repository-Based File Access**: Song loading flows through `SongRepository`, `SongFilePicker`, and `SongFileReader`, which keeps file selection and decoding out of the presentation layer and makes the data boundary easier to test.
7. **Rich Song Presentation**: The formatter/parser layer understands ChordPro 6.101 markup, metadata, chord diagrams, styling directives, transposition, and single-column auto-scrolling in performance view (`SongTextRenderer` also supports multi-column layouts where appropriate), while plain-text songs keep transpose controls disabled and reset to concert pitch.
8. **Feature-First Layout**: Related code lives together under `lib/src/features/`, which makes the current implementation areas and planned release boundaries easier to navigate.
9. **Defensive Decoding**: File ingestion accounts for character encoding anomalies, preventing crashes on non-UTF-8 song files.
10. **Measurable Test Target**: Each tracked area enforces at least 90% branch coverage via `tool/check_coverage.dart` (11 tracked areas), with isolated unified-SQLite functional integration suites (`integration_test/song_library_and_playback_test.dart`, `gigs_and_sets_test.dart`, `chordpro_editor_test.dart`, `song_charts_test.dart`, `metadata_import_test.dart`, `data_transfer_test.dart`, `song_discovery_test.dart`) covering file browsing, persistence, online discovery, and core UI flows alongside unit and widget tests (see [Testing & Release Sign-Off](testing_and_signoff.md)).

---

## 6. Architectural & UI Conventions

1. **Feature-First Layered Isolation**: Every feature under `lib/src/features/` separates `domain/` (pure Dart models & repository contracts), `data/` (SQLite, filesystem, SAF, Web JS interop, HTTP clients), and `presentation/` (Riverpod controllers, views, widgets). Platform-specific `dart:io` and `dart:js_interop` implementations live behind conditional providers so shared code stays portable (see [platforms.md](platforms.md)).
2. **Lifecycle-Safe Side Effects**: `SongLoaderEffectsListener` owns snackbar and navigation side effects for song loading, keeping page layouts focused on composition.
3. **Guarded Declarative Routing**: `appRouterProvider` uses a grouped `GoRouter` tree with payload guards on `lyrics` (`Song`), `editor` (`ChordProEditorRequest`), and `metadata` (`MetadataReviewRequest`).
4. **Simplified Stage-First UI**: `MainView` uses a dedicated top `AppBar` toolbar with a one-tap Material 3 Light/Dark mode toggle (defaulting to low-glare Dark mode) and a contextual **Close set** button rendered only during active Set Mode. `PreferenceView` uses a centered `maxWidth: 720` card layout.
5. **Windows Accessibility Workaround**: On Windows desktop (`!kIsWeb && defaultTargetPlatform == TargetPlatform.windows`), `lib/src/app.dart` wraps `MaterialApp.router` in `ExcludeSemantics` because Flutter `3.47.1` still triggers `accessibility_bridge.cc` `ui::AXTree` errors during interactive desktop sessions when Windows UI Automation attaches while screen-reader support remains deferred (tracked as **TD-01** in [tech_debt.md](tech_debt.md)).
