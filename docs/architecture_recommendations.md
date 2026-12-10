# Architectural Recommendations for BandMole

> Strategic and technical recommendations to enhance modularity, maintainability, testability, and multi-platform readiness.

---

## 1. Overview & Objectives

BandMole implements the Release 1 Songs Panel, Release 2 Song Groups, Release 3 ChordPro Editor (desktop; Android SAF device write verification open), Release 4 Song Charts, Release 5 Metadata (desktop verified), and Release 6 Data Import and Export (desktop verified; Android SAF device verification open) workflows. These recommendations record completed structural changes and architectural conventions—especially the layered Presentation / Domain / Data approach—for ongoing maintenance and future platform expansion (Linux and Web).

Key goals of these recommendations:
1. Eliminate redundant state channels between UI components.
2. Decouple business and platform logic from the widget layer.
3. Abstract platform-specific dependencies (`filepicker_windows`, `dart:io`) to enable multi-platform support.
4. Transition to a feature-first, layered codebase organization.

---

## 2. Recommendation 1: Unify Auto-Scroll State Management

### Status
Implemented in the current codebase.

### Result
Scrolling interactions now flow through a single Riverpod notifier:
- `autoScrollableTextProvider` (`NotifierProvider`): stores scroll speed, font size, boundary flags (`isScrolling`, `isAtStart`, `isAtEnd`), and one-shot jump commands via `pendingCommand`.

This removes the separate event-stream jump path, avoids manual stream subscription management inside widgets, and keeps jump navigation in the same reactive state flow as the rest of the scroll controls.
The same layout-driven boundary state now refreshes after viewport resize events so the scroll speed buttons stay aligned with whether the song currently fits on screen.

### Flow
The `AutoScrollableTextNotifier` exposes scroll commands directly, while `AutoScrollableTextWidget` listens for state changes and consumes `pendingCommand` when a jump is requested:

```text
+--------------------------------------------------+
| Unified Auto-Scroll State                        |
| - State: AutoScrollableText                      |
|   (speed, font, boundaries, pendingCommand)      |
| - Commands: toggleIsScrolling(), jumpToStart(), jumpToEnd() |
+--------------------------------------------------+
                         |
            +------------+-------------+
            |                          |
       [SongView UI]       [AutoScrollableTextWidget]
```

### Implementation Note
When `jumpToStart()` is called, the notifier sets `pendingCommand = ScrollCommand.jumpToStart`. The widget's manual listener consumes the command, animates, and calls `notifier.clearPendingCommand()`. This eliminates `AutoScrollableTextService`, `autoScrollableTextEventProvider`, and raw `StreamSubscription` lifecycle management.
`AutoScrollableTextWidget` also observes viewport metric changes and re-runs its boundary check after the next frame, which keeps the start/end flags and related button state current if the window is resized.

---

## 3. Recommendation 2: Adopt a Feature-First Layered Project Structure

### Status
Implemented in the current codebase.

### Result
The implemented app lives under a feature-first tree in `lib/src/`, including the layered Release 3 `chordpro_editor`, Release 4 `song_charts`, Release 5 `metadata`, and Release 6 `data_transfer` features plus shared SQLite/settings infrastructure and UI primitives (`core/widgets/fretboard_diagram_painter.dart`):

```text
lib/
|-- src/
|   |-- app.dart
|   |-- core/
|   |   |-- data/
|   |   |-- domain/
|   |   |-- providers/
|   |   `-- widgets/
|   |-- features/
|   |   |-- chordpro_editor/
|   |   |   |-- data/
|   |   |   |-- domain/
|   |   |   `-- presentation/
|   |   |-- data_transfer/
|   |   |   |-- data/
|   |   |   |-- domain/
|   |   |   `-- presentation/
|   |   |-- lyrics_scroller/
|   |   |   |-- domain/
|   |   |   `-- presentation/
|   |   |-- metadata/
|   |   |   |-- data/
|   |   |   |-- domain/
|   |   |   `-- presentation/
|   |   |-- preferences/
|   |   |   |-- data/
|   |   |   |-- domain/
|   |   |   `-- presentation/
|   |   |-- song_charts/
|   |   |   |-- data/
|   |   |   |-- domain/
|   |   |   `-- presentation/
|   |   |-- song_groups/
|   |   |   |-- data/
|   |   |   |-- domain/
|   |   |   `-- presentation/
|   |   `-- song_loader/
|   |       |-- data/
|   |       |-- domain/
|   |       `-- presentation/
|   `-- navigation/
```

The old top-level `models/`, `providers/`, `service/`, `views/`, and `widgets/` folders have been removed.

---

## 4. Recommendation 3: Implement the Repository Pattern for File Access

### Current Issue
Before the refactor, the file picker hardcoded a dependency on `filepicker_windows`, and `MainView` directly orchestrated file dialogs, asynchronous I/O, error formatting, and navigation.

### Proposed Solution
Implemented in the current codebase.

### Result
The song-loading flow now goes through a repository boundary and a presentation controller instead of calling platform APIs directly from the view layer:

```text
MainView
  -> SongLoaderController
  -> SongRepository
      -> SongFilePicker
      -> SongFileReader
```

The domain layer now owns a platform-neutral file model:
- `SongFile` stores a platform-neutral path and optional display path without exposing `dart:io File`.
- `SongFile` also exposes extension-based ChordPro detection so the UI can gate transposition behavior on the loaded source type.
- `SongRepository` exposes `pickSongFile()` and `loadSong(SongFile)`. Recursive directory scanning and root-relative path normalization now live behind `SongLibraryScanner` (`IoSongLibraryScanner` / `UnsupportedSongLibraryScanner`) and `SongPathUtils`, while `MainView` still coordinates root directory picking and library preferences; extracting root picking into a dedicated library controller/repository remains a future option ahead of Linux/Web targets.

The data layer provides platform-specific file access behind the repository. Directory access and persisted platform capabilities are currently handled separately:
- `WindowsSongFilePicker` wraps `filepicker_windows`.
- Android library access uses a persisted Storage Access Framework tree grant; Web handle persistence belongs to the planned Web expansion.
- Capability-specific fallbacks should report unavailable access clearly rather than treating required platforms as unsupported.
- `IoSongFileReader` reads the selected file bytes for decoding.

`MainView` reacts to controller outcomes:
- dispatches the button tap to `SongLoaderController`,
- show a snackbar when no file is selected,
- show a snackbar when the file has encoding issues,
- reset transpose state for plain-text songs and display the song in the embedded `SongView` when text loads successfully.

---

## 5. Recommendation 4: Extract Presentation Logic to ViewModels / Controllers

### Current Issue
`MainView` previously contained inline logic for file picking, error handling, snackbars, and navigation.

### Proposed Solution
Implemented in the current codebase.

### Result
The song-loading workflow now lives in `SongLoaderController` as an `AsyncNotifier<Song?>`:

```text
MainView
  -> SongLoaderController.pickAndLoadSong()
      -> SongRepository.pickSongFile()
      -> SongRepository.loadSong(file)

Library and gig-reference flow:
  -> MainView selects a root and refreshes the library
  -> GigLoadValidator checks saved relative song references
  -> GigsPanelView offers manual relinking for missing songs
```

`MainView` now stays focused on layout while a dedicated `SongLoaderEffectsListener` reacts to controller state changes:
- show a snackbar when the repository reports no file selected,
- show a snackbar when the file is malformed or cannot be loaded,
- display the loaded song in the embedded `SongView` (the standalone lyrics route remains available).

To keep those reactions lifecycle-safe, the listener defers snackbars and the loaded-song callback to post-frame callbacks. The lyrics scroller follows the same pattern for scroll commands and state cleanup, which avoids mutating Riverpod state or looking up ancestors from a deactivated context.
The lyrics view also disables transpose controls for plain-text files and resets the transpose offset to zero when a non-ChordPro song is opened.

---

## 6. Recommendation 5: Standardize Declarative Navigation

### Current Issue
`main.dart` previously configured a named route map via `onGenerateRoute`, but views bypassed that router by creating explicit `MaterialPageRoute` instances.

### Proposed Solution
Implemented in the current codebase.

### Result
The app now uses `GoRouter` through `MaterialApp.router` with a centralized route tree:

```text
MyApp
  -> MaterialApp.router
  -> appRouterProvider
      -> GoRoute(name: main, path: /)
          -> GoRoute(name: lyrics, path: lyrics)
          -> GoRoute(name: preferences, path: preferences)
          -> GoRoute(name: editor, path: editor)
          -> GoRoute(name: charts, path: charts)
          -> GoRoute(name: metadata, path: metadata)
          -> GoRoute(name: data-transfer, path: data-transfer)
```

Navigation now uses declarative named routes consistently:
- `MainView` opens preferences with `context.pushNamed(AppRoutes.preferences)`, the ChordPro editor with `context.pushNamed(AppRoutes.editor, extra: ChordProEditorRequest(...))`, metadata import/review with `context.pushNamed(AppRoutes.metadata, extra: MetadataReviewRequest(...))`, and backup/restore with `context.pushNamed(AppRoutes.dataTransfer)` (also reachable from `PreferenceView`).
- `MainView` embeds `SongView` for the active song and `ChartsPanelView` in the Charts tab; standalone guarded lyrics and `/charts` routes remain available.
- `GoRouter` builds `MainView`, `SongView`, `PreferenceView`, `ChordProEditorView`, `ChartsPanelView`, `MetadataReviewView`, and `DataTransferView` from one central route tree, with payload guards on `lyrics` (`Song`), `editor` (`ChordProEditorRequest`), and `metadata` (`MetadataReviewRequest`).

---

## 7. Recommendation 6: Rich Chord & Song Formatting Enhancements

### Status
Implemented in the current codebase.

### Result
BandMole now parses chord charts into a richer presentation model before rendering them:
- `SongFormatter` turns plain lyrics or ChordPro 6.101 source text into structured sections, lyric lines, chord markers, instrument-profile-filtered directives (`-guitar`, `-bass`, `-ukulele`/`-uke`, and negated selectors), diagrams, styling directives, `%{meta}` interpolations, and song metadata.
- `SongTransposeNotifier` lets the view shift chords up or down semitones and reset to concert pitch, while `MainView` and `SongView` keep that control disabled for plain-text songs.
- `SongTextRenderer` localizes app-owned metadata chip labels and default section headings while leaving song content untouched, renders fretboard diagrams via the shared `FretboardDiagramPainter` (honoring persisted left-handed mirroring), and supports tap-to-inspect chord popovers in `AutoScrollableTextWidget` (disabled while scrolling). `AutoScrollableTextWidget` uses single-column rendering (`allowMultiColumnLayout: false`) so auto-scrolling stays predictable for long songs.

This keeps the formatting logic out of the widget tree while still giving musicians a more expressive chord sheet experience.

---

## 8. Recommendation 7: Isolate Song-Loader Side Effects

### Status
Implemented in the current codebase.

### Result
`MainView` stays focused on composition, while `SongLoaderEffectsListener` owns transient song-loading messages. The Release 2 gig workflow is separate in `GigsController` and `GigsPanelView`; native gig persistence is isolated behind `GigRepository` and `SqliteGigRepository`.

That separation keeps the page layout easier to read and makes the effect handling reusable if another screen ever needs to respond to the same loader state:

```text
MainView
  -> SongLoaderEffectsListener
  -> songLoaderControllerProvider
  -> snackbars + loaded-song callback
```

The listener still performs the UI reactions in the presentation layer, but the orchestration is no longer embedded directly inside the page widget.

---

## 9. Recommendation 8: Nest Route Ownership and Guard the Song Payload

### Status
Implemented in the current codebase.

### Result
The router now groups feature routes beneath the main app route instead of keeping every destination in one flat top-level list.

`lyrics`, `editor`, and `metadata` are also guarded so they only open when their required payloads (`Song`, `ChordProEditorRequest`, and `MetadataReviewRequest`) are present:

```text
GoRoute(path: '/')
  -> MainView
  -> GoRoute(path: 'lyrics')
      -> requires Song extra
      -> SongView
  -> GoRoute(path: 'preferences')
      -> PreferenceView
  -> GoRoute(path: 'editor')
      -> requires ChordProEditorRequest extra
      -> ChordProEditorView
  -> GoRoute(path: 'charts')
      -> ChartsPanelView
  -> GoRoute(path: 'metadata')
      -> requires MetadataReviewRequest extra
      -> MetadataReviewView
  -> GoRoute(path: 'data-transfer')
      -> DataTransferView
```

This keeps route ownership clearer, gives payload-backed routes basic guards, and leaves room for future shells or redirects without changing the public navigation API.

---

## 10. Summary & Implementation Roadmap

| Priority | Initiative | Effort | Impact | Risk |
|---|---|---|---|---|
| **Completed** | Unified scrolling state into a single Riverpod notifier; removed the stream-based jump path | Low | High | Low |
| **Completed** | Transitioned to a feature-first directory structure (`lib/src/features/...`) | Medium | High | Medium |
| **Completed** | Relocated `FilePicker` into the `song_loader` feature data layer | Low | Medium | None |
| **Completed** | Standardize route navigation across `MainView` and `main.dart` with `GoRouter` | Low | Medium | Low |
| **Completed** | Introduce `SongRepository`, abstract platform file picker, and decouple `Song` from `dart:io` | Medium | High | Low |
| **Completed** | Introduce `SongLoaderController` to remove business logic from `MainView` | Medium | High | Low |
| **Completed** | Add ChordPro 6.101 parsing, chord transposition, localized renderer chrome, and single-column performance scrolling | Medium | High | Medium |
| **Completed** | Extract song-loader side effects into a dedicated listener widget | Low | Medium | Low |
| **Completed** | Nest lyrics/preferences/editor/charts routes beneath the main route and guard payloads | Low | Medium | Low |
| **Completed** | Decouple `ChordProSongStore` and `ChordProPreferencesRepository` (SQLite) behind domain contracts and modularize `ChordProEditorView` widgets | Medium | High | Low |
| **Completed** | Implement layered `song_charts` feature (`domain` parser/library/generator/ranking, SQLite favorites repository, `ChartsPanelView`, `/charts` route) | Medium | High | Low |
| **Completed** | Unify `FretboardDiagramPainter` (with left-handed mode), decouple `SongLibraryScanner`/`SongPathUtils`, add ChordPro instrument-profile filtering, editor `{define}` picker, and performance chord popovers | Medium | High | Low |
| **Completed** | Implement layered `metadata` feature (rate-limited MusicBrainz client, SQLite offline cache, filename parser, safe ChordPro merger with repeated directives, `MetadataReviewView`, `/metadata` route, and metadata preferences) | Medium | High | Low |
| **Completed** | Consolidate native SQLite into unified `BandMoleDatabase` (`bandmole.db` + `AppSettingsRepository` + seeded lookup tables), extract `MetadataReviewController`, harden MusicBrainz `Retry-After`/LRU cache/BOM merger, and localize theme names | Medium | High | Low |
| **Completed** | Implement layered `data_transfer` feature (versioned `.zip` codec, `ArchiveMigrator`, `ArchivePathValidator`, `DataTransferService`, `IoDataTransferFileGateway` desktop/SAF staging + atomic SQLite rollback, `DataTransferView`, `ConflictResolutionDialog`, `/data-transfer` route) | High | High | Low |
| **Completed** | Polish and simplify UI (`MainView` dedicated top `AppBar` toolbar, contextual `Close set`, Material 3 Light/Dark `ColorScheme.fromSeed` theme with toolbar toggle & legacy migration, streamlined `PreferenceView`, responsive `SongView` controls, dead tooltip widget cleanup) and harden Windows folder picker + unavailable-root recovery | Medium | High | Low |
| **Completed** | Harden unit/widget/integration test suite (shared localized test helpers, isolated unified-SQLite integration helpers across Releases 1–6, lifecycle & database recovery fixes in `MetadataReviewController`, `SongChartsController`, `BandMoleDatabase`, `SqliteGigRepository`, and `MetadataReviewView`) and raise `tool/check_coverage.dart` branch-coverage gate from 80% to 90% | Medium | High | Low |
