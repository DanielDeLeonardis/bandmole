# Testing Strategy, Coverage Policy & Release Sign-Off

> Last updated: 2026-12-28  
> Quality gate: `dart analyze` **0 issues** · **≥ 90.0%** per-area branch coverage across all 11 tracked areas · 7 functional integration suites · 7 GitHub Actions CI jobs.  
> For feature-by-feature manual QA test cases, see the [Functional Test Plan](functional_test_plan.md).

---

## 1. Automated Test Suite

### Unit & Widget Tests (`test/`)
- **Current baseline**: **449 / 449** unit and widget tests passing.
- **Test isolation**: `bandMoleDatabaseProvider` returns `null` under `flutter test`, so unit/widget tests use in-memory `SharedPreferences` or temporary SQLite databases and never touch the developer's AppData `bandmole.db`.
- **Shared helpers**:
  - [test_app.dart](../test/helpers/test_app.dart) — localized `MaterialApp` wrapper exercising generated `AppLocalizationsEn`.
  - [async_test_helpers.dart](../test/helpers/async_test_helpers.dart) — deterministic async polling without arbitrary sleeps.
  - [responsive_layout_matrix_test.dart](../test/responsive_layout_matrix_test.dart) — multi-viewport responsive layout regression matrix (phones, landscape, tablets/iPads, desktop, ultra-wide, keyboard-open, `1.5x`/`2.0x` text scale).

### Branch Coverage Gate (`tool/check_coverage.dart`)
Run locally via `powershell -ExecutionPolicy Bypass -File tool/coverage.ps1` (or `flutter test --coverage --branch-coverage` followed by `dart run tool/check_coverage.dart`). The gate requires LCOV `BRDA` records and enforces **≥ 90.0%** branch coverage across all 11 tracked areas:

| Tracked Area | Verified Branch Coverage |
| --- | --- |
| `core` (`lib/src/core/`) | 90.9% (`321/353`) |
| `song_loader` | 90.3% (`381/422`) |
| `lyrics_scroller` | 91.3% (`789/864`) |
| `preferences` | 91.9% (`79/86`) |
| `song_groups` | 92.6% (`479/517`) |
| `chordpro_editor` | 91.7% (`1178/1285`) |
| `song_charts` | 91.1% (`1693/1859`) |
| `metadata` | 94.3% (`549/582`) |
| `data_transfer` | 91.5% (`853/932`) |
| `song_discovery` | 90.2% (`472/523`) |
| `navigation` | 100.0% (`15/15`) |
| **Overall Tracked** | **91.5% (`6809/7438`)** |

### Functional Integration Suites (`integration_test/`)
All integration suites run against isolated temporary unified `BandMoleDatabase` instances ([integration_test_helpers.dart](../integration_test/helpers/integration_test_helpers.dart)) with Windows-safe file-read and teardown retries:

| Suite | Functionality Verified | Command |
| --- | --- | --- |
| [song_library_and_playback_test.dart](../integration_test/song_library_and_playback_test.dart) | Recursive library scan, search, song playback/scroll/font controls, Light/Dark persistence, keyboard focus traversal, unavailable root recovery | `flutter test integration_test/song_library_and_playback_test.dart -d windows` *(also verified on Android 11 emulator)* |
| [gigs_and_sets_test.dart](../integration_test/gigs_and_sets_test.dart) | Gig/set CRUD, ordering, Set Mode locking, cross-set Next/Prev navigation, contextual Close set, broken-link manual relinking, unified SQLite restore, keyboard-only creation | `flutter test integration_test/gigs_and_sets_test.dart -d windows` |
| [chordpro_editor_test.dart](../integration_test/chordpro_editor_test.dart) | Read-only `.txt` conversion, keyboard section reordering, SQLite custom directives, `Ctrl+S`/`Esc`, gig broken-link refresh, `scroll_speed` reload, overwrite confirmation, Phase 1/8 character hygiene (`Inspect & Fix Characters` banner, trailing whitespace spaces/tabs cleanup, Discard safety, direct `.txt` repair save, repair-then-convert), and Phase 8 **Change key** (missing `{key}` prompt + insert helper, `Bb` → `G` transposition & save) | `flutter test integration_test/chordpro_editor_test.dart -d windows` |
| [song_charts_test.dart](../integration_test/song_charts_test.dart) | Performance chord popovers (with full musical names), renamed **Music Theory Studio** tab, built-in & generated search across grouped 12-instrument picker (Guitar, Ukulele, Bass, Piano keyboard), alternate tunings (Drop D) & SQLite custom tuning creation/persistence, Phase 5 polychords (`D\|C`), forgiving aliases (`F6ad9` → `F6add9`), inversion filtering (`G7` → 3rd), Shorthand Help **Try** (`Bm7b5`), Phase 6/8 Scales & Modes + `?` help dialog, Circle of Fifths + `?` help dialog & **Sync with Open Song** (`D Major`), and Guitar Licks custom lick creation & SQLite v4 reopen persistence, aspect filtering, `Alt+1/3`/`Esc` shortcuts, All-Instruments favorites, Left-handed persistence | `flutter test integration_test/song_charts_test.dart -d windows` |
| [metadata_import_test.dart](../integration_test/metadata_import_test.dart) | MusicBrainz review workflow, original studio album ranking over compilations/reissues, attribution, fill-missing-first defaults, repeated composer/lyricist directives, unified SQLite offline cache fallback, cancel safety | `flutter test integration_test/metadata_import_test.dart -d windows` |
| [data_transfer_test.dart](../integration_test/data_transfer_test.dart) | Full `.zip` backup export, local edits, selective restore with conflict resolution (`Overwrite All`), silent identical-song reuse, atomic SQLite + file persistence | `flutter test integration_test/data_transfer_test.dart -d windows` |
| [song_discovery_test.dart](../integration_test/song_discovery_test.dart) | Mocked-HTTP online ChordPro discovery (`/discover`), OzBCoz & GitHub source search, Formatted/Raw preview, Phase 1 portability cleanup, safe new-subfolder import into library via `ChordProSongStore`, and opening imported song in `MainView` | `flutter test integration_test/song_discovery_test.dart -d windows` |

---

## 2. Multi-Platform Release Sign-Off Checklist

### A. Remote GitHub Actions CI ([quality.yml](../.github/workflows/quality.yml) — All 7 Jobs)
- [ ] `flutter` (`ubuntu-latest`): `dart analyze`, `flutter test --coverage --branch-coverage`, `dart run tool/check_coverage.dart` (≥ 90% across all 11 areas)
- [ ] `windows-integration` (`windows-latest`): all 7 functional integration suites above (`-d windows`)
- [ ] `android-build` (`ubuntu-latest`): `flutter build apk --debug`
- [ ] `linux-build` (`ubuntu-latest`): GTK3/SQLite dependencies + `flutter build linux --debug`
- [ ] `web-build` (`ubuntu-latest`): `flutter build web --no-pub`
- [ ] `ios-build` (`macos-latest`): `flutter build ios --debug --no-codesign`
- [ ] `macos-build` (`macos-latest`): `flutter build macos --debug`

### B. Android 10+ SAF Device Sign-Off
**Emulator baseline verified (`BandMole_Phone_API_30`, API 30):**
- [x] `flutter build apk --debug --no-pub --target-platform android-x64` builds `com.bandmole.app` cleanly
- [x] APK installs, launches, force-stops (`am force-stop com.bandmole.app`), and cold-relaunches with zero `AndroidRuntime` or Flutter errors
- [x] `integration_test/song_library_and_playback_test.dart -d emulator-5554` passes **2/2**

**Physical Android 10+ device checks:**
- [ ] Pick a shared-storage folder via SAF; confirm recursive scan and song playback work cleanly.
- [ ] Force-stop BandMole and **reboot the device**; confirm persisted SAF tree grant reopens the library without re-picking.
- [ ] Save a new `.chopro` song into the SAF folder, then overwrite it with **shorter** content; confirm zero trailing stale bytes (API 29+ truncation).
- [ ] Open a `.txt` song (read-only), click **Convert to ChordPro**, save as `.chopro`, and confirm original `.txt` is untouched.
- [ ] Run **Backup & Restore** `.zip` export, selective import with conflict overwrite, and cancel rollback.
- [ ] Run **Metadata Lookup** over Wi-Fi/cellular (live MusicBrainz HTTPS) and confirm airplane mode degrades to cached/manual editing.

### C. Web Multi-Browser Sign-Off (Chrome, Edge, Firefox, Safari)
Serve locally with `flutter build web --no-pub` and `python -m http.server 8765 --bind 127.0.0.1 --directory build/web`:

| Check | Chrome / Edge | Firefox | Safari (macOS/iOS) |
| --- | --- | --- | --- |
| App boots cleanly; empty state displays `"Choose a folder containing your ChordPro or text music files."` | [ ] | [ ] | [ ] |
| Folder pick loads nested songs (`showDirectoryPicker` / `<input webkitdirectory>`) and cancel resolves cleanly | [ ] | [ ] | [ ] |
| Page reload persists theme & gigs (`localStorage`); Chrome/Edge reconnects via IndexedDB handle | [ ] | [ ] | [ ] |
| Firefox/Safari session-only mode shows `web_session_only_library_indicator` info icon | N/A | [ ] | [ ] |
| **Backup & Restore → Export to ZIP** downloads `.zip` cleanly | [ ] | [ ] | [ ] |
| **Metadata Lookup** omits `User-Agent`; verify live MusicBrainz CORS response or clean offline/manual fallback | [ ] | [ ] | [ ] |

### D. Interactive macOS & iPadOS Sign-Off (Requires Mac + Xcode)
- [ ] **macOS (`flutter run -d macos`)**: `360×480` min window, `BandMole` menu/title, `Cmd+F`/`Cmd+S`, and `AppleBookmarkLibrary` folder persistence across `Cmd+Q` restart.
- [ ] **iPadOS (`flutter run -d <ipad-simulator-id>`)**: portrait/landscape layouts, delayed touch drag-to-reorder, and `AppleBookmarkLibrary` persistence across restart.
