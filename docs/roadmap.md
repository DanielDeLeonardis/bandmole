# BandMole Roadmap

## Purpose

This roadmap turns the full requirements into a release sequence that is easier to scan at a glance. It keeps the same feature ordering as the requirements document, but trims the detail down to release goals, dependencies, and completion signals.

Each feature area is delivered as a separate release for the first-release platforms. Releases 1, 2, 4, 5, and 6 are implemented on desktop, and Releases 3 (ChordPro Editor) and 6 (Data Import and Export) have Android SAF device write verification still open. Success signals below describe product goals and do not assert that every platform-specific acceptance check has been independently verified.

## Release Sequence

### Release 1: Songs Panel

Status: implemented.

Goal:
- Provide a browsable song library with search, persistent folder state, and a responsive panel layout.

Depends on:
- File system access
- Persistent user preferences

Success signal:
- The app prompts for a folder with a directory-only picker, remembers unavailable roots, and restores them when available again.
- The library scans subdirectories, surfaces file and path warnings, persists Android SAF directory access, supports Web IndexedDB `FileSystemDirectoryHandle` reconnect (with `<input webkitdirectory>` fallback), and persists macOS/iOS security-scoped bookmarks (`AppleBookmarkLibrary`). External CI and hardware sign-off gates are tracked in [release_signoff_checklist.md](release_signoff_checklist.md).
- It restores expanded folders and the last selected song, and replaces the current song immediately when a file is selected.
- Gig loading marks unresolved relative song references as broken links and supports manual relinking. Automatic filename-heuristic matching for renamed or moved songs remains planned.
- The songs panel moves into a selectable tabbed layout on smaller screens.

### Release 2: Song Groups

Status: implemented; see [Release 2 Technical Debt](release_2_tech_debt.md) for verification limits.

Goal:
- Let a musician build, reorder, and navigate gigs and sets using songs selected from the Songs Panel.

Depends on:
- Song storage and persistence
- Song selection from the Songs Panel

Success signal:
- A gig can be created, saved, reopened, and used to move through songs and sets in order.
- Gig titles can be entered as user input and remain unique after case-insensitive whitespace normalization.
- Songs can be added to sets from the Songs Panel by selection or by drag-and-drop.
- Set titles can be entered and renamed as long as they remain unique within the gig.
- Set titles use case-insensitive comparison with normalized whitespace, and deleted songs remain as broken links in existing gigs.
- Missing songs remain editable as clearly marked broken links and can be removed or re-linked.
- Opening a song from a gig enters set mode: previous/next navigates the setlist, the Songs library and panel tabs remain locked, and **Close set** restores normal navigation.
- Native gig data is stored in SQLite, with migration of legacy JSON records.

### Release 3: ChordPro Editor

Status: implemented on desktop; Android SAF device write verification remains open. See [Release 3 Technical Debt](release_3_tech_debt.md).

Goal:
- Create and edit ChordPro songs with preview, outline, and conversion support.

Depends on:
- Song file persistence
- Lyrics rendering
- Directive parsing and formatting

Success signal:
- Users can author or explicitly convert plain-text songs (kept read-only until converted) with minimal cleanup, explicit overwrite confirmation, and valid ChordPro 6.101 output.
- Global custom directives persist in native SQLite, keyboard shortcuts/reordering work on desktop, and saving a new `.chopro` clears matching gig broken links.

### Release 4: Song Charts

Status: implemented on desktop with resolved Release 4 technical debt and core UX upgrades (persisted instrument and left-handed mode, integrated ChordPro Editor `{define}` picker, performance chord popovers, and instrument-profile directive filtering). Android device verification remains open; see [Release 4 Technical Debt](release_4_tech_debt.md).

Goal:
- Help users find, generate, and save chord charts for supported instruments.

Depends on:
- Chord chart data and chart-generation logic

Success signal:
- Users can search chord diagrams, voicings, and fingerings (together or filtered individually) for guitar, bass guitar, and ukulele across sharps, flats, slash, altered, and extended chords.
- Built-in and dynamically generated charts are ranked by musical preference, common voicing, difficulty, and fret movement, display difficulty/confidence info, and save favorites to native SQLite across restarts.

### Release 5: Metadata

Status: implemented on desktop with rate-limited MusicBrainz lookup (`Retry-After` handling), unified SQLite offline caching, configurable metadata preferences, mandatory review screen (fill-missing-first default, explicit overwrite opt-in, manual editing, release selection, inline directive preview, repeated composer/lyricist directives), and MusicBrainz attribution. Android device verification remains open; see [Release 5 Technical Debt](release_5_tech_debt.md).

Goal:
- Import and review MusicBrainz metadata before writing changes.

Depends on:
- External metadata lookup
- Review and write-back workflow

Success signal:
- Users can search for metadata, review proposed changes, and choose whether to write them.
- Lookup results are cached, requests are rate-limited, and MusicBrainz attribution is displayed.

### Release 6: Data Import and Export

Status: implemented on desktop with full and granular `.zip` export/import, versioned manifest migration hooks, relative-path containment validation, silent identical-song reuse, interactive conflict resolution (`Overwrite`, `Skip`, `Overwrite All`, `Skip All`, `Cancel`), broken-link warnings, and atomic SQLite + staged file rollback. Android SAF device verification remains open.

Goal:
- Provide full and granular export/import of library data, songs, and preferences packaged in ZIP archives, with conflict warnings and skip/overwrite options.

Depends on:
- Song file persistence
- Gig and set persistence
- Archive packaging (ZIP) and JSON serialization

Success signal:
- Users can export or import the entire library or specific objects.
- Overwrite warnings are displayed when conflicts are detected, with options to proceed, skip, or apply bulk actions.
- Imports validate relative paths, stage database and file changes together, and roll back both when an import fails or is cancelled.

## Cross-Cutting Milestones

### Milestone A: Offline Foundation

- Offline-only workflows remain usable when the network is unavailable.
- Native persistence is in place.
- Basic responsive layout works across desktop and mobile sizes.

### Milestone B: Library and Setlist Workflow

- Songs can be selected from a single root directory.
- Songs can be dragged or selected into gigs and sets.
- Gigs and sets can be created and navigated.
- Set title renames are validated so duplicate titles in the same gig are rejected.
- Broken links are surfaced clearly.

### Milestone C: Editing Workflow

- ChordPro editing and preview are available.
- The defined ChordPro 6.101 directives and conservative conversion workflows are supported.

### Milestone D: Discovery and Enrichment

- Chord chart search and metadata lookup are available.
- Review steps are used before writing metadata.

### Milestone E: Backup and Migration

- Full and granular import and export workflows are available.
- Overwrite protection, conflict warnings, and ZIP packaging are supported.

### Milestone F: Verification

- Each tracked feature/core area enforces at least 90% branch coverage via `tool/check_coverage.dart` (verified in [Test Suite Review](tests_review.md)).
- Integration tests (`integration_test/release_1..6_workflow_test.dart`) run against isolated unified `BandMoleDatabase` instances and cover file browsing, persistence, and core UI flows.

## Priority Summary

P0:
- Offline-first app shell
- Songs Panel
- Song Groups

P1:
- ChordPro Editor
- Song Charts

P2:
- Metadata enrichment
- Data import and export
- Broader platform expansion

## Notes

- Windows 10 and Android 10 are first-release platforms.
- Linux and Web come next.
- iOS and macOS remain aspirational until the core workflow is stable.
