# BandMole Technical Debt & Engineering Decisions Register

> Last updated: 2026-12-19  
> Consolidated living register replacing the historical per-release and platform-review tech debt documents.  
> Verified baseline: `flutter analyze --no-pub` **0 issues**, `flutter test --no-pub --coverage --branch-coverage` **296/296 passed**, `dart run tool/check_coverage.dart` **94.9% overall tracked branch coverage (`3470/3655`, all 10 areas 92.5%–100.0%)**, all 6 Windows functional integration suites **PASS** (including `chordpro_editor_test.dart` 2/2 with Phase 1 character hygiene), Android 11 emulator `song_library_and_playback_test.dart` **2/2 PASS**, `flutter build web --no-pub` **PASS** (JS + Wasm dry run), `flutter build apk --debug --no-pub --target-platform android-x64` **PASS**, `flutter build linux --debug` **PASS**.

---

## 1. Open Technical Debt & Deferred Items

| ID | Area / Platform | Priority | Status | Summary & Action Path |
| --- | --- | --- | --- | --- |
| **TD-01** | Windows / Accessibility | Medium | Blocked upstream | [app.dart](../lib/src/app.dart) wraps `MaterialApp.router` in `ExcludeSemantics` on Windows (`!kIsWeb && defaultTargetPlatform == TargetPlatform.windows`) because Flutter `3.47.1` still triggers `[ERROR:flutter/shell/platform/common/accessibility_bridge.cc(114)] Failed to update ui::AXTree` during interactive Windows desktop sessions when UI Automation attaches (even though automated headless `flutter test -d windows` runs pass). Keyboard-only navigation is unaffected. Re-test interactively on a future Flutter SDK upgrade and remove once upstream fixes land and screen-reader support is prioritized. |
| **TD-02** | Song Library / Requirements Parity | Medium | Deferred (post-v1.0) | Two requirements in [requirements.md](requirements.md) are intentionally deferred: (a) confirmed **song deletion** from the Songs Panel leaving existing gig references as broken links, and (b) **automatic filename-heuristic relinking** when songs are renamed or moved (manual relinking via `SongRelinkDialog` is implemented and tested). |
| **TD-03** | External Release Sign-Off Gates | High (pre-release) | Open (external) | External environment/hardware checks tracked in [testing_and_signoff.md](testing_and_signoff.md): (1) remote GitHub Actions pass across all 7 jobs on push/PR, (2) physical Android 10+ SAF device reboot/overwrite/ZIP/HTTPS sign-off, (3) live multi-browser Web verification (Chrome/Edge, Firefox, Safari) including MusicBrainz CORS behavior, and (4) interactive macOS & iPadOS Xcode testing of `AppleBookmarkLibrary` bookmarks across app restarts. |
| **TD-04** | Architecture / Modularity | Low | Deferred | Extracting a dedicated `SongLibraryController` out of [main_view.dart](../lib/src/features/song_loader/presentation/views/main_view.dart) (and optionally a `DataTransferController` out of `DataTransferView`) would further thin the presentation widgets. |
| **TD-05** | Song Charts / Future Enhancements | Low | Deferred | Curated chord shapes in [built_in_chord_library.dart](../lib/src/features/song_charts/domain/built_in_chord_library.dart) remain compiled in Dart for zero-latency sync search (can move to a seeded SQLite table if user-editable custom shapes are added). `instrument_tunings` and `starter_chords` tables are seeded in `bandmole.db`, while an alternate-tuning UI selector, capo-aware chart lookup, auto-populated song diagrams, and custom user-authored themes remain future enhancements. |

---

## 2. Hard-Coded Values & Database Migration Status

All high-value mutable settings and lookup catalogs have been consolidated into `bandmole.db` (`BandMoleDatabase`, schema v2):

| Data Category | Storage Status | Location |
| --- | --- | --- |
| App settings (theme, library root/selection/expanded folders, active chart instrument, left-handed mode, default lyrics font size, metadata prefs, editor hint dismissal) | **Migrated to SQLite** (with Web `SharedPreferences` fallback) | `bandmole.db` → `app_settings` (`SqliteAppSettingsRepository`) |
| Gigs, sets, and relative song references | **SQLite** (Web: `SharedPreferencesGigRepository` with quota retry) | `bandmole.db` → `gigs`, `song_sets`, `gig_songs` |
| Global custom ChordPro directives & custom editor chord palette | **Migrated to SQLite** | `bandmole.db` → `custom_directives`, `editor_chord_palette` |
| Favorite chord charts | **SQLite** | `bandmole.db` → `favorite_chord_charts` |
| MusicBrainz lookup cache (250-entry LRU + TTL) & work-credits cache | **SQLite** | `bandmole.db` → `metadata_lookup_cache`, `metadata_work_credits_cache` |
| Ignored filename tokens, instrument tunings, starter chords | **Seeded in SQLite** | `bandmole.db` → `filename_ignored_tokens`, `instrument_tunings`, `starter_chords` |
| Built-in chord shape catalog (`BuiltInChordLibrary`) | **Compiled in Dart** (deferred; see **TD-05**) | [built_in_chord_library.dart](../lib/src/features/song_charts/domain/built_in_chord_library.dart) |
| Spec constants (ChordPro 6.101 directives/aliases/CSS colors, 12-TET pitch math, supported file extensions, platform channels, routes, breakpoints) | **Intentionally in code** | Domain & navigation layers |

---

## 3. Resolved Technical Debt & Key Engineering Decisions

### Song Library & Lyrics Performance
- **End-to-end Android SAF & background I/O**: Moved SAF `scan`, `read`, `writeSong`, `writeBytes`, and `deleteDocument` onto an `ExecutorService` in [MainActivity.kt](../android/app/src/main/kotlin/com/bandmole/app/MainActivity.kt), added `"wt"` + `ParcelFileDescriptor` `truncate(0)` fallback (preventing trailing stale bytes on shorter overwrites), added binary `writeBytes` for byte-exact ZIP restore/rollback, captured per-subfolder partial-scan warnings, guarded concurrent `pickRoot` calls, and set `android:allowBackup="false"`.
- **Decoupled scanner & path helpers**: Extracted pure-Dart [song_library_scanner.dart](../lib/src/features/song_loader/domain/song_library_scanner.dart) and [song_path_utils.dart](../lib/src/features/song_loader/domain/song_path_utils.dart), surfacing missing persisted roots (`rootUnavailable: true`) with inline folder recovery in `MainView` while keeping the remembered path intact.
- **Safe desktop directory picking & dependency cleanup**: Consolidated Windows folder and single-file picking onto `file_picker` v13 via `SongLibraryDirectoryPickerHelper` (validating/walking up `initialDirectory` with null-retry against Win32 `HRESULT(0x80070002)` errors) and `CrossPlatformSongFilePicker`, removing `WindowsSongFilePicker`, `filepicker_windows`, and redundant `shared_preferences_windows` from [pubspec.yaml](../pubspec.yaml). Added a Linux `zenity` → `kdialog` → actionable `StateError` fallback when `xdg-desktop-portal` is absent.
- **Transposed chord diagrams**: Updated [song_formatting.dart](../lib/src/features/lyrics_scroller/domain/song_formatting.dart), [transposed_chord_definition_resolver.dart](../lib/src/features/lyrics_scroller/presentation/widgets/transposed_chord_definition_resolver.dart), and [song_text_renderer.dart](../lib/src/features/lyrics_scroller/presentation/widgets/song_text_renderer.dart) so `{define}` and inline `{chord}` diagrams transpose with the key, resolve playable voicings and barre arcs (`SongChordBarre`), fall back to chromatic/keyboard shifting, and deduplicate enharmonic sibling `ValueKey`s.
- **Single-column auto-scrolling**: `AutoScrollableTextWidget` intentionally sets `allowMultiColumnLayout: false` for predictable vertical scrolling on long songs.

### Gigs & Sets
- **Unified SQLite persistence & broken-link integrity**: Migrated gigs/sets into `bandmole.db` (with legacy JSON migration), enforced normalized title uniqueness and single-assignment-per-gig, locked library/tabs during Set Mode until contextual **Close set** is pressed, localized all gig/set errors and dialogs, and synced broken links automatically after editor saves and backup imports.

### ChordPro Editor
- **Platform-neutral persistence & modular UI**: Extracted `ChordProSongStore` (`IoChordProSongStore` with atomic temp-file-and-rename desktop writes and case-sensitive Unix path handling; `WebChordProSongStore` on Web) and `ChordProPreferencesRepository` (SQLite directives and custom chord palette); split dialogs, palettes, and outline into dedicated presentation modules; localized renderer labels while leaving song content untouched; added `.gitattributes` for consistent line endings.
- **Phase 1 character hygiene hardening (TD-06–TD-10 resolved)**:
  - **UTF-16 & UTF-8 decoding (TD-06)**: Added `TextCompatibilityIssueType.utf16EncodedFile` for UTF-16LE (`FF FE`) and UTF-16BE (`FE FF`) BOM files with clean file-level UTF-8 restoration alongside RFC 3629 / WHATWG multi-byte malformed UTF-8 maximal subpart hints.
  - **Line-ending & plain-text save fidelity (TD-07)**: Added `preservePlainText` save support across desktop/SAF/Web so `.txt` files can be repaired and saved directly OR converted to `.chopro` afterwards; added `TextCompatibilityScanner.hasMixedOrLegacyLineEndings` so unchecked mixed/legacy line endings are preserved verbatim on save while normalized endings persist accurately.
  - **Virtualized dialog UX & custom replacements (TD-08, TD-10c)**: Upgraded [character_compatibility_dialog.dart](../lib/src/features/chordpro_editor/presentation/widgets/character_compatibility_dialog.dart) to a virtualized `CustomScrollView` + `SliverList.builder` layout (overflow-free down to `320×568` and `640×360` landscape) with per-category tri-state checkboxes, jump-to-line navigation (`onJumpToLocation`), highlighted visible markers (`[ZWSP]`, `[NBSP]`, `[BOM]`, `[SHY]`, `[CR]`, `[U+0007]`), and inline custom replacement inputs for unrecoverable `U+FFFD` / unmapped CP1252 bytes.
  - **Context-aware scanning & column precision (TD-09)**: Added `isChordPro` awareness (checking `[Chord]` and `{key}`/`{define}`/`{chord}` accidentals while skipping `#` / `{comment}` lines and plain-text headings) and fixed leading-BOM and UTF-16 low-surrogate column counting.
  - **Dialog safety, banner clamp & integration tests (TD-10a/b/d)**: Captured `l10n` before every `showDialog` in [chordpro_editor_view.dart](../lib/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart) and [data_transfer_view.dart](../lib/src/features/data_transfer/presentation/views/data_transfer_view.dart), clamped `MainView` banner `issueCount >= 1` for malformed songs, and added end-to-end Windows desktop integration coverage in [chordpro_editor_test.dart](../integration_test/chordpro_editor_test.dart).

### Song Charts
- **Shared painter, left-handed mode, & generator quality**: Extracted shared [fretboard_diagram_painter.dart](../lib/src/core/widgets/fretboard_diagram_painter.dart) with left-handed mirroring across Charts, Editor preview, and Song view; added per-window neck scanning, bass inversion fallback, re-entrant ukulele slash bass, upper-finger barre detection, 64-entry LRU search caching, 120 ms debouncing, instrument-profile directive filtering (`-guitar`, `-bass`, `-ukulele`/`-uke`), integrated editor `{define}` picker, tap-to-inspect chord popovers, `All instruments` favorites, and desktop shortcuts (`Ctrl+F`, `Esc`, `Alt+1/2/3`).

### Metadata Lookup & Unified SQLite
- **Unified `bandmole.db` & `AppSettingsRepository`**: Consolidated split feature DBs (`bandmole_editor.db`, `bandmole_charts.db`, `bandmole_metadata_cache.db`) and native `SharedPreferences` keys into `bandmole.db` with automatic migration, transient open-failure recovery, and `flutter test` isolation.
- **Metadata review & HTTP resilience**: Extracted `MetadataReviewController` with generation/dispose guards, release-switch edit preservation, and directive previews; added `Retry-After` bounded retry, `>= 1000 ms` rate limiting, UTF-8 BOM + `{meta: key: value}` merge fidelity, LRU/TTL cache pruning, and Fetch-compliant `omitUserAgentHeader: kIsWeb` on Web.

### Backup & Restore (Data Transfer)
- **Archive integrity, conflict safety & atomic rollback**: Bumped backup archives to schema v2 (with `1 -> 2` migration and `data/editor_chords.json`), added ZIP size/entry safety bounds (`2000` entries / `100 MiB`), case-insensitive duplicate path rejection, gigs-only missing-song warnings, renamed-gig UUID collision protection, silent reuse of identical songs/directives/favorites, localized labels/errors, `PopScope`/busy `Esc` guards, dated default filenames, and automatic post-import UI refresh (`dataTransferImportRevisionProvider`).

### Multi-Platform, Web, Apple & Responsive Layouts
- **Web support & `dart:io` isolation**: Isolated all `dart:io` usage behind conditional `if (dart.library.io)` helpers/providers; removed unused `unsupported_*.dart` dead classes; implemented pure `dart:js_interop` Web support (`WebSongLibraryStore` via `webSongLibraryStoreProvider`, File System Access API + IndexedDB handle persistence/reconnect, `<input webkitdirectory>` with `window.focus` cancel guard and session-only indicator, DOM-attached Blob `.zip` downloads, and `SharedPreferencesGigRepository` quota cache-pruning retry).
- **Production identifiers & build config**: Migrated Android, iOS, macOS, and Linux from `com.example.bandmole` to `com.bandmole.app`; configured Android release signing via gitignored `android/key.properties` or `BANDMOLE_KEYSTORE_*` env vars; removed global `kotlin.incremental=false` from `android/gradle.properties` in favor of machine-local `android/local.properties` on cross-drive Windows hosts.
- **Apple security-scoped bookmarks**: Implemented [apple_bookmark_library.dart](../lib/src/features/song_loader/data/apple_bookmark_library.dart) (`bandmole/apple_bookmarks`) and native Swift bookmark stores in [MainFlutterWindow.swift](../macos/Runner/MainFlutterWindow.swift) and [AppDelegate.swift](../ios/Runner/AppDelegate.swift), plus `ios-build` and `macos-build` CI jobs.
- **Responsive layouts & test hardening**: Fixed narrow-phone/landscape/tablet overflows, synchronized `MainView`'s `960 px` breakpoint, added `SafeArea` and touch-friendly delayed drags on mobile, upgraded `tool/check_coverage.dart` to enforce **≥ 90% branch coverage** across all 10 areas, hardened Windows integration file/teardown retries, and reorganized `integration_test/` by functionality.
