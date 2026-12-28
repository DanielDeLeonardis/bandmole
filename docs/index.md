# BandMole Documentation

> Start here for an overview of BandMole's documentation and current implementation status.  
> For step-by-step end-user instructions and screenshots, see the [User Guide](./user_guide.md) or [README.md](../README.md); for manual QA checklists, see the [Functional Test Plan](./functional_test_plan.md).

---

## Core Documentation

| Document | Purpose |
| --- | --- |
| [User Guide](./user_guide.md) | Illustrated end-user walkthrough with 24 screenshots, platform notes, and keyboard shortcuts. |
| [Functional Test Plan](./functional_test_plan.md) | Feature-by-feature manual QA test cases and end-to-end functional test sweep checklist. |
| [Requirements & Product Scope](./requirements.md) | Product goals, non-goals, feature specifications, acceptance criteria, and cross-cutting technical requirements. |
| [Architecture](./architecture.md) | System layers, Riverpod state management, unified SQLite & Web persistence, data/control flows, and UI design conventions. |
| [Multi-Platform & Responsive Design](./platforms.md) | Platform matrix (Windows, Android, Linux, Web, macOS, iOS), native file/bookmark integrations, build config, and responsive layout rules. |
| [Testing & Release Sign-Off](./testing_and_signoff.md) | Unit, widget, and functional integration test suites, 90% branch-coverage policy, CI matrix, and manual hardware/browser sign-off checklist. |
| [Technical Debt & Decisions](./tech_debt.md) | Consolidated register of open technical debt, deferred enhancements, hard-coded-values database status, and resolved engineering decisions. |
| [Extended Functionality Plan](./extended_functionality.md) | Phased roadmap and success criteria for full ChordPro 6.101 authoring, smart text conversion, multi-instrument/alternate-tuning charts, theory studio (scales/modes/Circle of Fifths), licks, file character hygiene, and online ChordPro discovery. |
| [Changelog](../CHANGELOG.md) | Chronological record of notable user-facing and engineering changes. |

---

## Implementation Status

| Feature Area | Desktop (Windows / Linux) | Android (10+ SAF) | Web | Integration Suite |
| --- | --- | --- | --- | --- |
| **Song Library, Deletion & Lyrics Performance (Phase 8 §9.2 & v1.0)** | Implemented & verified (confirmed delete, Capo Calculator, Visual Stage Metronome, Bluetooth foot-pedal shortcuts, clickable inline HTTP links, PDF song export with clickable URI links & 22 pt section spacing) | Implemented; emulator verified | Implemented (FS Access / `webkitdirectory`, Blob PDF download, `window.open` links) | `integration_test/song_library_and_playback_test.dart` |
| **Gigs, Sets, Heuristic Relink & Setlist PDF (Phase 8 §9.2)** | Implemented & verified (filename-heuristic relinking, setlist booklet PDF export) | Implemented | Implemented (`localStorage` + quota retry, Blob PDF download) | `integration_test/gigs_and_sets_test.dart` |
| **ChordPro Editor, Key Transposition & Full 6.101 Palettes (Phases 2 & 8)** | Implemented & verified | Implemented; physical SAF write sign-off open | Implemented (write-through / session-only) | `integration_test/chordpro_editor_test.dart` |
| **Smart Text-to-ChordPro Conversion (Phase 3)** | Implemented & verified | Implemented; physical SAF write sign-off open | Implemented (`TextToChordProConverter` + `ConversionPreviewDialog`) | `integration_test/chordpro_editor_test.dart` |
| **Character Hygiene, Trailing Whitespace & Guided Repair (Phases 1 & 8)** | Implemented & verified | Implemented; physical SAF write sign-off open | Implemented (UTF-16/CP1252/syntax/line-ending/trailing-whitespace repair) | `integration_test/chordpro_editor_test.dart` |
| **Music Theory Studio & Guitar Licks (Phases 4–6 & 8)** | Implemented & verified (renamed **Music Theory Studio** tab, 12 instruments, 33 built-in tunings, custom tunings, Piano keyboard, extended chords, inversions, polychords, full names, searchable dropdown & shorthand help, 32 Scales & Modes + `?` help, interactive Circle of Fifths + `?` help, 42 curated + custom Guitar Licks + TAB help) | Implemented | Implemented | `integration_test/song_charts_test.dart` |
| **Metadata Import — Original Album Preference (MusicBrainz, Phase 8)** | Implemented & verified | Implemented; live HTTPS sign-off open | Implemented (Fetch-safe headers; CORS check open) | `integration_test/metadata_import_test.dart` |
| **Backup & Restore (ZIP Transfer)** | Implemented & verified | Implemented; physical SAF sign-off open | Implemented (Blob download + staged rollback) | `integration_test/data_transfer_test.dart` |
| **Online ChordPro Discovery & Import (Phase 7)** | Implemented & verified (OzBCoz, GitHub, Custom JSON catalogs & direct URLs, formatted/raw preview, Phase 1 hygiene cleanup, safe subfolder import, SQLite v5 cache) | Implemented; physical SAF subfolder write & HTTPS sign-off open | Implemented (Fetch-safe headers + CORS guidance fallback) | `integration_test/song_discovery_test.dart` |
| **Responsive UI, Branding, License & Light/Dark Polish** | Verified (`320 px`–`2560 px`, `2.0x` text scale, `AGPL-3.0-or-later`, mascot splash & icon) | Verified (phone & tablet emulators) | Verified (`flutter build web` JS + Wasm) | `test/responsive_layout_matrix_test.dart` |
| **macOS & iOS Configuration** | Bookmarks & CI build jobs (`macos-build`, `ios-build`) | — | — | Interactive Mac/Xcode sign-off open |

Last updated: 2026-12-28
