# BandMole Platform Review — Technical Debt & Outstanding Items

> Date: 2026-12-14  
> Scope: Post-implementation audit & complete resolution pass following [platform_review.md](platform_review.md) (Phases 1–4, Phase 5 Web support, Android/Linux live testing, iPad `TargetPlatform.iOS` layout tests, transposed chord-definition fixes, and `PTD-01`–`PTD-10` implementation).  
> Verified Results: `dart analyze` **0 issues**, `flutter test --coverage --branch-coverage` **276/276 passed**, `dart run tool/check_coverage.dart` **94.9% overall tracked branch coverage (`3249/3424`, all 10 areas 92.5%–100.0%)**, `flutter build web --no-pub` **PASS** (JS + Wasm dry run), `flutter build apk --debug --no-pub --target-platform android-x64` **PASS** (`com.bandmole.app`), `flutter build linux --debug` **PASS**, Windows integration suites `release_1..6 -d windows` **6/6 PASS**.

---

## 1. Executive Summary

BandMole now builds and runs across **Windows**, **Android** (tablet & phone emulators), **Linux** (Ubuntu 24.04 + GTK3 + `xdg-desktop-portal-gtk`), and **Web** (Chrome/Edge File System Access API + `webkitdirectory` fallback, Wasm dry-run clean), with `ios-build` added on `macos-latest` in CI and responsive layouts verified across phone, tablet/iPad, landscape, desktop, ultra-wide, keyboard-open, and `2.0x` text-scale viewports.

This post-implementation audit identified **10 technical debt items and outstanding gaps**—grouped by priority—that should be resolved before a public multi-platform release.

| ID | Platform / Area | Severity | Summary | Status |
| --- | --- | --- | --- | --- |
| **PTD-01** | Web / Metadata | **High** | `MusicBrainzClient` sends browser-forbidden `User-Agent` header on Web (CORS/Fetch failure risk) | **Fixed** (live Web CORS check remains in §3) |
| **PTD-02** | Web / Song Loader | **High** | `FileSystemDirectoryHandle` lives only in memory; users must re-pick their song folder after every browser refresh | **Fixed** (IndexedDB handle persistence + reconnect) |
| **PTD-03** | Linux / Song Loader | **High** | `file_picker_linux` v2.0.1 requires `xdg-desktop-portal` over D-Bus with no `zenity`/`kdialog` fallback or actionable error | **Fixed** (`zenity` → `kdialog` → actionable `StateError`) |
| **PTD-04** | Web / Browser Compat | **Medium** | Detached `<a>.click()` download in Firefox/Safari, `webkitdirectory` cancel edge case, and no read-only session indicator | **Fixed** (Firefox/Safari manual check in §3) |
| **PTD-05** | Web / Storage & DI | **Medium** | Browser `localStorage` ~5 MB quota risk across gigs/caches + global `WebSongLibraryStore.instance` singleton | **Fixed** (`webSongLibraryStoreProvider` + quota cache-prune retry) |
| **PTD-06** | Cross-Platform / Lyrics | **Medium** | Transposed enharmonic `{define}` chords can collide on `ValueKey`, and resolved transposed diagrams omit barre arcs | **Fixed** (barre rendering/rebasing + deduplicated sibling keys) |
| **PTD-07** | Android / Release Config | **Medium** | Global `kotlin.incremental=false` slows non-Windows builds; placeholder `com.example.bandmole` IDs & debug signing across platforms | **Fixed** (`com.bandmole.app`, `key.properties`/env release signing, machine-local `local.properties`) |
| **PTD-08** | macOS & iOS | **Medium** | Missing native security-scoped folder bookmarks (`MAC-02`/`IOS-01`) across restarts; no `macos-build` CI job yet | **Fixed** (`AppleBookmarkLibrary` + macOS/iOS Swift handlers + `macos-build` CI job; Apple hardware verification in §3) |
| **PTD-09** | Windows | **Low–Medium** | Upstream `ExcludeSemantics` workaround (`R3-TD-06`) defers screen readers; redundant `filepicker_windows` / `shared_preferences_windows` direct deps | **Partially Fixed** (pruned `filepicker_windows` & `shared_preferences_windows`; `ExcludeSemantics` retained after confirming `ui::AXTree` still reproduces interactively on Flutter 3.47.1) |
| **PTD-10** | Code Hygiene & Release Gates | **Low / Gate** | Three `unsupported_*.dart` classes now unused in `lib/`; remote CI jobs and physical Android/Apple hardware sign-off remain open | **Code Fixed** (3 dead files removed; external CI/hardware gates remain in §3) |

---

## 2. Detailed Issues & Recommended Solutions

### High Priority

#### PTD-01 — Web MusicBrainz Lookup Sends Forbidden `User-Agent` Header
- **Location**: [musicbrainz_client.dart:42-45](../lib/src/features/metadata/data/musicbrainz_client.dart#L42-L45)
- **Issue**: `_headers` unconditionally includes `'User-Agent': userAgent`. Under the Fetch specification in Web browsers, `User-Agent` is a forbidden request header—`package:http`'s `BrowserClient` cannot reliably send a custom `User-Agent` cross-origin, and setting non-safelisted headers triggers CORS preflight requests that can fail or be rejected by remote servers.
- **Recommended Solution**:
  1. Guard the `'User-Agent'` header with `if (!kIsWeb)` (retaining `'Accept': 'application/json'`).
  2. In `MetadataReviewController` / `MetadataReviewView`, verify MusicBrainz WS/2 CORS behavior from Chrome/Edge and surface a clear offline/CORS fallback message on Web if browser CORS policies block live queries (while keeping local cached results and manual metadata editing fully usable).
  3. If BandMole Web is later hosted publicly, optionally support a configurable MusicBrainz proxy base URL that injects the required `User-Agent` server-side.

#### PTD-02 — Web Song Folder Handle Not Persisted Across Page Reloads
- **Location**: [web_directory_bridge_web.dart:28-81](../lib/src/features/song_loader/data/web_directory_bridge_web.dart#L28-L81), [web_song_library_scanner.dart:11-23](../lib/src/features/song_loader/data/web_song_library_scanner.dart#L11-L23)
- **Issue**: When a user selects a folder via Chrome/Edge `showDirectoryPicker()`, the live `FileSystemDirectoryHandle` is kept only in memory inside `WebSongLibraryStore`. Refreshing the browser tab clears memory; `MainView` restores the saved `web://<folder>` path from `localStorage`, receives `rootUnavailable: true`, and requires the user to navigate the full OS folder picker again.
- **Recommended Solution**:
  1. Persist the structured-cloneable `FileSystemDirectoryHandle` in browser **IndexedDB** (e.g., object store `directory_handles` keyed by `rootId`).
  2. On startup or when the user taps **Reconnect folder**, load the handle from IndexedDB, call `handle.queryPermission({ mode: 'readwrite' })` (and `handle.requestPermission(...)` on user gesture), and remount the folder in one click without re-browsing the filesystem.

#### PTD-03 — Linux Folder & File Pickers Fail Without `xdg-desktop-portal`
- **Location**: [song_library_directory_picker_provider_io.dart:26-32](../lib/src/features/song_loader/presentation/providers/song_library_directory_picker_provider_io.dart#L26-L32), [io_data_transfer_file_gateway.dart:56-84](../lib/src/features/data_transfer/data/io_data_transfer_file_gateway.dart#L56-L84), [cross_platform_song_file_picker.dart:14-26](../lib/src/features/song_loader/data/cross_platform_song_file_picker.dart#L14-L26)
- **Issue**: Confirmed during live Ubuntu 24.04 / WSLg testing: `file_picker_linux` v2.0.1 exclusively calls `org.freedesktop.portal.Desktop` over D-Bus. On minimal Linux environments (tiling WMs like i3/Sway, containers, or WSL2 without a running portal backend), clicking **Choose song library folder** throws a D-Bus error, which `MainView` catches and displays as the generic *"The song library is unavailable. Choose it again."* message.
- **Recommended Solution**:
  1. On `Platform.isLinux`, catch `FilePicker.getDirectoryPath` errors and attempt a clean CLI fallback via `Process.run('zenity', ['--file-selection', '--directory', '--title=$title'])` or `kdialog --getexistingdirectory` if either binary is available on `PATH`.
  2. If neither `xdg-desktop-portal` nor `zenity`/`kdialog` is available, surface a distinct localized message advising the user to install/start `xdg-desktop-portal` (e.g. `xdg-desktop-portal-gtk`).
  3. Add unit tests covering the Linux fallback path using injectable process runners.

---

### Medium Priority

#### PTD-04 — Web Browser Compatibility Edge Cases (Firefox/Safari Downloads, Cancel & Read-Only UX)
- **Location**: [web_directory_bridge_web.dart:209-307](../lib/src/features/song_loader/data/web_directory_bridge_web.dart#L209-L307)
- **Issue**:
  1. `downloadWebArchiveBytes` creates an `<a>` element and invokes `.click()` without attaching it to `document.body`; Firefox and older Safari versions can silently ignore clicks on detached anchors.
  2. `_pickWithWebkitDirectoryInput` relies solely on the `<input>` `cancel` event; older Safari builds do not dispatch `cancel`, which can leave the returned `Future` pending indefinitely if the user cancels.
  3. When a browser opens a folder in read-only mode (or via `<input webkitdirectory>`, where `store.canWriteThrough == false`), edits and ZIP restores stay in memory for the current tab session without informing the user that changes are not written back to disk.
- **Recommended Solution**:
  1. Append the temporary `<a>` element to `document.body` (`style.display = 'none'`), trigger `.click()`, and remove it right after.
  2. Add a `window` `focus` listener fallback (with a short delay checking `input.files.length == 0`) alongside `cancel` so cancelled `webkitdirectory` dialogs always resolve to `null`.
  3. Surface a concise non-blocking notice (or badge in `ChordProEditorView` / `DataTransferView`) when `kIsWeb && !store.canWriteThrough` explaining that saves are session-only and can be exported via **Backup & Restore**.

#### PTD-05 — Web `localStorage` Quota Limits & `WebSongLibraryStore.instance` Singleton
- **Location**: [web_song_library_store.dart:18](../lib/src/features/song_loader/data/web_song_library_store.dart#L18), [shared_preferences_gig_repository.dart:10-50](../lib/src/features/song_groups/data/shared_preferences_gig_repository.dart#L10-L50)
- **Issue**:
  1. On Web, `SharedPreferences` stores all data in `window.localStorage`, which browsers cap at ~5 MB per origin. Large MusicBrainz lookup caches combined with many gigs/favorites can trigger `QuotaExceededError`.
  2. Stub providers directly reference the global `WebSongLibraryStore.instance` singleton rather than reading a Riverpod provider, making widget tests that swap Web stores require manual `.clear()` cleanup.
- **Recommended Solution**:
  1. Expose `final webSongLibraryStoreProvider = Provider<WebSongLibraryStore>((_) => WebSongLibraryStore.instance);` and read it in all Web stub providers (`songLibraryDirectoryPickerProvider`, `songLibraryScannerProvider`, `songRepositoryProvider`, `chordProSongStoreProvider`, `dataTransferFileGatewayProvider`).
  2. Catch storage quota errors on Web writes and automatically prune `SharedPreferencesMetadataCacheRepository` entries before retrying; consider IndexedDB storage for Web gigs/caches if users report large-library limits.

#### PTD-06 — Transposed Chord Diagrams: Enharmonic Duplicate Keys & Missing Barre Arcs
- **Location**: [song_text_renderer.dart:303, 327-339](../lib/src/features/lyrics_scroller/presentation/widgets/song_text_renderer.dart#L303), [song_formatting.dart:126-152](../lib/src/features/lyrics_scroller/domain/song_formatting.dart#L126-L152), [transposed_chord_definition_resolver.dart:41-52](../lib/src/features/lyrics_scroller/presentation/widgets/transposed_chord_definition_resolver.dart#L41-L52)
- **Issue**:
  1. `_ChordDiagramCard` uses `ValueKey<String>('chord-diagram-${definition.name}')`. If a song defines enharmonic chords (e.g., `{define: C# ...}` and `{define: Db ...}`) and transposes `+1`, both become `'D'`, causing duplicate sibling `ValueKey` assertions in `_ChordDiagramWrap`.
  2. `SongChordDefinition` carries `baseFret`, `frets`, and `fingers`, but not `barres`. When `buildTransposedChordDefinitionResolver` resolves a barred `ChordChart` (such as `F`, `Bm`, or `F#m`), `SongTextRenderer` draws finger dots without the barre bar that `ChordDiagramWidget` displays in Charts and the tap-to-inspect popover.
- **Recommended Solution**:
  1. Deduplicate transposed `chordDefinitions` by normalized name when identical or include the index in a non-colliding key while preserving `chord-diagram-${definition.name}` for the first occurrence.
  2. Add optional `List<FretboardBarre> barres` to `SongChordDefinition` (populated from `ChordChart.barres` in `buildTransposedChordDefinitionResolver`) and forward it into `FretboardDiagramSpec` inside `_ChordDiagramCard`.

#### PTD-07 — Android Build Config (`kotlin.incremental=false`) & Placeholder Application Identifiers
- **Location**: [android/gradle.properties:8](../android/gradle.properties#L8), [android/app/build.gradle.kts:8, 19, 32-38](../android/app/build.gradle.kts#L8), [MainActivity.kt:1](../android/app/src/main/kotlin/com/example/bandmole/MainActivity.kt#L1), [linux/CMakeLists.txt:10](../linux/CMakeLists.txt#L10), `ios/Runner.xcodeproj/project.pbxproj`, `macos/Runner.xcodeproj/project.pbxproj`
- **Issue**:
  1. `kotlin.incremental=false` was added globally in `android/gradle.properties` to avoid Kotlin's cross-drive Windows bug (`C:\` Pub Cache vs `F:\` repo root), which disables incremental Kotlin compilation even on macOS/Linux/CI and single-drive Windows setups.
  2. All native targets still use the Flutter template identifier `com.example.bandmole`, and Android release builds still sign with the debug keystore.
- **Recommended Solution**:
  1. Before distributing release builds (Google Play, App Store, Flathub/Snap, Windows installer), migrate `com.example.bandmole` to a dedicated production reverse-DNS ID across all platform runners and configure Android release signing via `key.properties` / CI secrets.
  2. Replace global `kotlin.incremental=false` with a documented local `gradle.properties` / CLI flag (`-Pkotlin.incremental=false`) or relocate `PUB_CACHE` onto the same drive on Windows dev machines once verified in CI.

#### PTD-08 — Apple Platforms: Security-Scoped Bookmarks & Missing `macos-build` CI Job
- **Location**: [macos/Runner/DebugProfile.entitlements](../macos/Runner/DebugProfile.entitlements), [macos/Runner/Release.entitlements](../macos/Runner/Release.entitlements), [ios/Runner/Info.plist](../ios/Runner/Info.plist), [.github/workflows/quality.yml](../.github/workflows/quality.yml)
- **Issue**:
  1. While macOS sandbox entitlements (`files.user-selected.read-write`, `files.bookmarks.app-scope`, `network.client`), `MainMenu.xib`, `Cmd+F` shortcuts, iPad `TargetPlatform.iOS` layout tests, and the `ios-build` CI job are in place, neither macOS nor iOS/iPadOS persists native security-scoped folder bookmarks (`NSURL.bookmarkData`) across app restarts yet (`MAC-02`, `IOS-01`).
  2. `.github/workflows/quality.yml` builds Windows, Android, Linux, Web, and iOS, but does not yet include a `macos-build` job (`flutter build macos --debug`).
- **Recommended Solution**:
  1. Add a Swift `MethodChannel` plugin/handler in `macos/Runner/` and `ios/Runner/` to save and resolve security-scoped bookmarks when Apple platforms move from aspirational to active release targets.
  2. Add a `macos-build` job (`runs-on: macos-latest`, `flutter build macos --debug`) to `.github/workflows/quality.yml` when ready to enforce macOS compilation continuously.

---

### Low Priority & Cleanup

#### PTD-09 — Windows `ExcludeSemantics` Workaround & Direct Picker/Preferences Dependencies
- **Location**: [lib/src/app.dart](../lib/src/app.dart), [pubspec.yaml:39-45](../pubspec.yaml#L39-L45), [song_library_directory_picker.dart](../lib/src/features/song_loader/data/song_library_directory_picker.dart)
- **Issue**:
  1. `lib/src/app.dart` wraps `MaterialApp.router` in `ExcludeSemantics` on Windows (`R3-TD-06`) to suppress upstream Flutter `3.47.1` `accessibility_bridge.cc` `ui::AXTree` errors; this keeps Windows keyboard navigation working cleanly but blocks screen readers until Flutter fixes the upstream engine bug.
  2. `pubspec.yaml` depends directly on `filepicker_windows` alongside `file_picker` v13 (which already ships `windows_file_picker` 2.0.0) and lists `shared_preferences_windows` directly even though `shared_preferences` already includes it transitively.
- **Recommended Solution**:
  1. Re-evaluate removing `ExcludeSemantics` whenever upgrading Flutter past `3.47.1` by running all 6 Windows integration workflows and checking stderr for `accessibility_bridge.cc` errors.
  2. Evaluate consolidating Windows folder/file picking onto `file_picker` v13 (retaining `SongLibraryDirectoryPickerHelper.resolveInitialDirectory` validation) so `filepicker_windows` and redundant `shared_preferences_windows` direct entries can be removed.

#### PTD-10 — Unused `unsupported_*.dart` Production Classes
- **Location**:
  - [unsupported_song_library_scanner.dart](../lib/src/features/song_loader/data/unsupported_song_library_scanner.dart)
  - [unsupported_chordpro_song_store.dart](../lib/src/features/chordpro_editor/data/unsupported_chordpro_song_store.dart)
  - [unsupported_data_transfer_file_gateway.dart](../lib/src/features/data_transfer/data/unsupported_data_transfer_file_gateway.dart)
  - [unsupported_song_file_picker.dart](../lib/src/features/song_loader/data/unsupported_song_file_picker.dart) (only referenced in `song_repository_provider_stub.dart`, where `MainView` never invokes single-file picking)
- **Issue**: Following Phase 5 Web implementation, three `Unsupported*` classes are no longer wired in any production provider and exist only as test-covered dead code.
- **Recommended Solution**: Remove `UnsupportedSongLibraryScanner`, `UnsupportedChordProSongStore`, and `UnsupportedDataTransferFileGateway` (replacing the one test override in `main_view_test.dart:1372` with a local test double), or keep them intentionally documented only if another non-IO/non-Web embedder target is planned.

---

## 3. Outstanding Verification & Release Sign-Off Items

These items are **not code defects**, but remain **open external verification gates** before tagging a multi-platform release. Step-by-step execution instructions and sign-off tables are maintained in [release_signoff_checklist.md](release_signoff_checklist.md):

1. **Remote GitHub Actions CI Run**: Push `platform_review` (`git push -u origin platform_review` from an SSH/HTTPS-authenticated shell; commit `f584105` is ready locally) so GitHub Actions executes and passes all 7 jobs in [.github/workflows/quality.yml](../.github/workflows/quality.yml):
   - `flutter` (`ubuntu-latest`: `dart analyze`, `flutter test --coverage --branch-coverage`, 90% branch gate)
   - `windows-integration` (`windows-latest`: `release_1..6_workflow_test.dart -d windows`)
   - `android-build` (`ubuntu-latest`: `flutter build apk --debug`)
   - `linux-build` (`ubuntu-latest`: GTK3/SQLite deps + `flutter build linux --debug`)
   - `web-build` (`ubuntu-latest`: `flutter build web --no-pub`)
   - `ios-build` (`macos-latest`: `flutter build ios --debug --no-codesign`)
   - `macos-build` (`macos-latest`: `flutter build macos --debug`)
2. **Android 10+ Physical Device Manual Sign-Off** *(emulator baseline passed)*:
   - **Verified on Android 11 emulator (`BandMole_Phone_API_30`, API 30)**: `com.bandmole.app` APK install, launch, `am force-stop`, cold relaunch (0 runtime errors), and `flutter test integration_test/release_1_workflow_test.dart -d emulator-5554` (**2/2 PASS**).
   - **Still open on a physical Android 10+ device**: Select a shared-storage folder via SAF, verify recursive scan and song playback, force-stop & reboot the physical device, confirm persisted SAF grant reopens the library, and verify `.chopro` creation, in-place shorter overwrite (zero trailing stale bytes on API 29+), `.txt` → `.chopro` conversion, ZIP backup export/import/rollback, and live MusicBrainz HTTPS lookup.
3. **Web Multi-Browser Verification**:
   - Verify Chrome/Edge (`showDirectoryPicker`, IndexedDB reconnect, `.zip` Blob download, live MusicBrainz CORS under **PTD-01**) and Firefox/Safari (`<input webkitdirectory>` fallback, cancel behavior, session-only indicator, and `.zip` Blob download under **PTD-04**).
4. **Interactive macOS / iPadOS Verification**:
   - Build and run on a Mac with Xcode (iPad Simulator & macOS desktop) to interactively verify **PTD-08** security-scoped bookmarks across app restarts and iPadOS touch layouts.

---

## 4. Measurable Success Criteria (Definition of Done)

- [x] **PTD-01**: `MusicBrainzClient` omits `User-Agent` when `kIsWeb` is true (`omitUserAgentHeader: kIsWeb`) while retaining `Accept: application/json`; unit-tested in `test/src/features/metadata/data/metadata_data_test.dart`. *(Live Web browser CORS check remains in §3.)*
- [x] **PTD-02**: Web `FileSystemDirectoryHandle` persists in IndexedDB (`bandmole_web_handles` / `directory_handles`) with one-click reconnect (`reconnectWebSongDirectory` using `queryPermission`/`requestPermission`) before falling back to `showDirectoryPicker()`.
- [x] **PTD-03**: Linux folder picker (`SongLibraryDirectoryPickerHelper.pickLinuxDirectory`) falls back cleanly to `zenity` → `kdialog` when `xdg-desktop-portal` throws, and throws an actionable `StateError` if none are installed; unit-tested in `test/src/features/song_loader/data/song_library_directory_picker_test.dart`.
- [x] **PTD-04**: Web Blob downloads attach/detach `<a>` via `document.body`; `<input webkitdirectory>` attaches/detaches via `document.body` and resolves cancels reliably via `cancel` + `window.focus` fallback; `MainView` displays a localized session-only info tooltip (`web_session_only_library_indicator`) when `kIsWeb && !store.canWriteThrough`.
- [x] **PTD-05**: `WebSongLibraryStore` is scoped via Riverpod `webSongLibraryStoreProvider` across all 5 Web stub providers; `SharedPreferencesGigRepository` catches storage quota errors, prunes `metadataCacheRepositoryProvider.clear()`, and retries once; unit-tested in `shared_preferences_gig_repository_test.dart` and `web_song_library_test.dart`.
- [x] **PTD-06**: `_ChordDiagramWrap` deduplicates sibling diagram keys (`chord-diagram-<name>`, `chord-diagram-<name>-2`, ...) when enharmonic chords transpose to the same name; `SongChordDefinition.barres` / `SongChordBarre` rebases on chromatic shift, populates from `ChordChart.barres`, and renders barre arcs in `SongTextRenderer`; unit & widget-tested in `transposed_chord_definition_test.dart`.
- [x] **PTD-07**: Migrated all native targets (`android`, `ios`, `macos`, `linux`) from `com.example.bandmole` to `com.bandmole.app` (including `MainActivity.kt` package move); configured Android release signing via gitignored `android/key.properties` (with `android/key.properties.example`) or `BANDMOLE_KEYSTORE_*` CI env vars; removed global `kotlin.incremental=false` from `android/gradle.properties` and documented machine-local `android/local.properties` for cross-drive Windows builds (`flutter build apk --debug --no-pub --target-platform android-x64` verified PASS).
- [x] **PTD-08**: Added `AppleBookmarkLibrary` (`MethodChannel('bandmole/apple_bookmarks')`), wired into `IoSongLibraryScanner` and `songLibraryDirectoryPickerProvider` on macOS/iOS, implemented native Swift security-scoped bookmark stores in `macos/Runner/MainFlutterWindow.swift` (`.withSecurityScope`) and `ios/Runner/AppDelegate.swift` (`.minimalBookmark` via `FlutterImplicitEngineDelegate`), added unit tests in `apple_bookmark_library_test.dart`, and added the `macos-build` CI job in `.github/workflows/quality.yml`. *(Xcode/Apple hardware runtime verification remains in §3.)*
- [ ] **PTD-09 & PTD-10**: Removed the three unused `unsupported_*.dart` files (**done**); consolidated Windows file & folder picking onto `file_picker` v13, removing `WindowsSongFilePicker`, `filepicker_windows`, and `shared_preferences_windows` from `pubspec.yaml` (**done**). Interactive Windows testing on Flutter `3.47.1` confirmed `accessibility_bridge.cc(114) Failed to update ui::AXTree` still reproduces when Windows UI Automation attaches (even though headless `flutter test -d windows` suites pass), so the root `ExcludeSemantics` workaround in `lib/src/app.dart` remains in place until a future Flutter SDK resolves the upstream Windows AXTree bug.
- [x] **Local Regression Gates**: `dart analyze` reports **0 issues**, `flutter test --coverage --branch-coverage` passes **276/276**, `dart run tool/check_coverage.dart` reports **94.9%** (`3249/3424`, all 10 areas **92.5%–100.0%** ≥ 90.0%), `flutter build apk --debug --no-pub --target-platform android-x64` exits `0`, `flutter build web --no-pub` exits `0` (JS + Wasm dry run), and Windows integration workflows `release_1..6 -d windows` pass **6/6**. *(Remote GitHub Actions execution across all 7 CI jobs and external hardware checks remain in §3.)*
