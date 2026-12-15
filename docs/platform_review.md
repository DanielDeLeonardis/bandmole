# BandMole Platform Implementations & Responsive Layout Review

> Status: **Phases 1–4 + native branding/entitlements implemented and verified on 2026-12-11.** Responsive layout fixes, Android SAF hardening (`MainActivity.kt` + Dart gateways), cross-platform `dart:io`/`filepicker_windows` decoupling, Linux/Windows/macOS/iOS/Web runner updates, and multi-platform CI jobs (`android-build`, `linux-build`, `web-build`) are complete. Verified locally: `flutter build web --no-pub` (exit 0 + Wasm dry run), `dart analyze` & `flutter analyze --no-pub` (0 issues), `262/262` unit/widget tests at `94.9%` tracked branch coverage (`91.4%–100.0%` across all 10 areas), and all 6 Windows desktop integration suites (`release_1..6`). Remaining open items: Android 10+ physical device / emulator manual sign-off, GitHub Actions execution of `android-build`/`linux-build`, and Phase 5 Web IndexedDB/OPFS storage & iOS/macOS security-scoped bookmarks.

---

## 1. Executive Summary & Platform Readiness Matrix

BandMole targets **Windows 10+** and **Android 10+** for first release, **Linux** and **Web** next, and **macOS** / **iOS** aspirationally (see [requirements.md](requirements.md#platforms)). While Windows desktop is mature and verified end-to-end across Releases 1–6 (`253` unit/widget tests at `95.1%` tracked branch coverage plus `6` passing Windows integration workflows), this audit uncovered **critical gaps** affecting multi-platform builds, Android SAF reliability, and mobile/tablet screen sizes:

1. **Web currently fails to compile (`flutter build web --no-pub` exited 1)**: Four shared files in `lib/` unconditionally import `dart:io`, and `MainView` transitively pulls in `package:filepicker_windows` (`win32` / `dart:ffi`), breaking both JS and Wasm Web builds.
2. **Android SAF has high-impact runtime bugs**: `MainActivity.kt` executes all SAF I/O synchronously on the main UI thread (ANR risk), uses a non-truncating `"w"` fallback on Android 10+ (corrupting shorter overwritten songs with trailing old bytes), lacks binary `writeBytes` (corrupting non-UTF-8 songs on ZIP import/rollback), and aborts entire library scans on a single unreadable subfolder.
3. **Linux is close to working out of the box** (`sqflite_common_ffi` + bundled native-asset `sqlite3` + `file_picker_linux`), but has case-sensitive path bugs (`.toLowerCase()` prefix comparisons), lowercase window/app metadata, no CI build check, and an unused Windows-only `SongFilePicker` fallback.
4. **Seven critical responsive/screen-size defects affect phones and tablets**: Including a **runtime `ArgumentError` crash** in `ChartsPanelView` inside the editor picker on `320px` widths (`clamp(240.0, 216.0)`), guaranteed horizontal/vertical overflows on `320–390px` phones and `640×360` landscape screens (`ChordProEditorView`, `ChartsPanelView`, `GigsPanelView`, `ConflictResolutionDialog`, non-scrollable dialogs), a `960–979px` `MainView` layout-vs-controller breakpoint mismatch, immediate `Draggable` / `ReorderableDragStartListener` hijacking touch scrolling, and missing `SafeArea` across nearly all screens.

### Platform Readiness Summary

| Platform | Target Tier | Build Status | Runtime Readiness | Primary Blockers / Gaps | CI Coverage |
| --- | --- | --- | --- | --- | --- |
| **Windows 10+** | First Release | **Verified** (`bandmole.exe` built & tested) | **Production-ready** (Releases 1–6 verified) | Window title `"bandmole"`, no min window size, titlebar dark-mode sync, tracked `ExcludeSemantics` (`R3-TD-06`) | **Yes** (`windows-integration` runs Releases 1–6) |
| **Android 10+** | First Release | **Unverified** (local SDK missing `build-tools/36.0.0/aapt`; not in CI) | **Partial / Risky** | Main-thread SAF I/O, `"w"` non-truncating overwrite, lossy UTF-8 ZIP staging, `allowBackup` default `true`, mobile layout overflows & touch scroll hijacking | **None** |
| **Linux** | Next | **Unverified** (not in CI) | **Mostly ready** (SQLite FFI + native asset + portal picker) | Case-sensitive `.toLowerCase()` path bugs, `"bandmole"` title, no min window size, `xdg-desktop-portal` runtime dependency, `UnsupportedSongFilePicker` | **None** (`ubuntu-latest` only runs VM tests) |
| **Web** | Next | **BROKEN** (empirical `flutter build web --no-pub` failed) | **Not usable** | 4 unconditional `dart:io` imports + `filepicker_windows` FFI in `MainView`; stubs return unsupported/in-memory gigs; no IndexedDB/OPFS or browser file flow | **None** |
| **macOS** | Aspirational | **Unverified** (not in CI) | **Blocked by sandbox** | Missing `network.client`, `files.user-selected.read-write`, `files.bookmarks.app-scope` entitlements; `"APP_NAME"` in `MainMenu.xib`; `800×600` default window; missing `Cmd+F` | **None** |
| **iOS** | Aspirational | **Unverified** (not in CI) | **Incomplete** | No security-scoped folder bookmark persistence across restarts; template bundle ID & display name (`Bandmole`) | **None** |

---

## 2. Cross-Platform Dart Isolation & Web Build Blockers

Running `flutter build web --no-pub` on Flutter `3.47.1` empirically failed during both the Wasm dry run (`dart:ffi unsupported`) and `dart compile js` (`Error: Only JS interop members may be 'external'` in `ffi_leak_tracker` / `win32`).

### P0-1: Unconditional `dart:io` and `filepicker_windows` (`dart:ffi`) Imports in Shared Code

| # | File & Lines | Platform-Only Usage | Why It Breaks Cross-Platform / Web |
| --- | --- | --- | --- |
| 1 | [main_view.dart](../lib/src/features/song_loader/presentation/views/main_view.dart#L1), [L17](../lib/src/features/song_loader/presentation/views/main_view.dart#L17), [L296-L304](../lib/src/features/song_loader/presentation/views/main_view.dart#L296-L304), [L341](../lib/src/features/song_loader/presentation/views/main_view.dart#L341), [L490](../lib/src/features/song_loader/presentation/views/main_view.dart#L490) | `import 'dart:io'`, `Platform.isWindows`, `Platform.isAndroid`, `Platform.pathSeparator`, `Directory.current.path`, unconditional import of `song_library_directory_picker.dart` | Presentation widget pulls `dart:io` AND `filepicker_windows` (`win32`/`dart:ffi`) directly into every build target including Web and mobile. |
| 2 | [song_library_directory_picker.dart](../lib/src/features/song_loader/data/song_library_directory_picker.dart#L1-L44) | `import 'dart:io'`, `import 'package:filepicker_windows/filepicker_windows.dart'`, `Directory.existsSync`, `Platform.isWindows` | Unconditionally imported by `MainView`. Must live behind a conditional `if (dart.library.io)` provider (and ideally isolate `filepicker_windows` to Windows-only helper or `file_picker`). |
| 3 | [bandmole_database.dart](../lib/src/core/data/bandmole_database.dart#L2), [L322-L323](../lib/src/core/data/bandmole_database.dart#L322-L323), [L362](../lib/src/core/data/bandmole_database.dart#L362) | `import 'dart:io'`, `File`, `Platform.pathSeparator` | Imported unconditionally by `bandmole_database_provider.dart`, `bandmole_database_provider_stub.dart`, `chordpro_editor_view.dart`, `data_transfer_service.dart`, `metadata_review_controller.dart`, and `filename_metadata_parser.dart`—often just for static seed constants (`defaultEditorChords`, `defaultIgnoredFilenameTokens`)! |
| 4 | [gig_load_validator.dart](../lib/src/features/song_groups/data/gig_load_validator.dart#L1), [L74-L75](../lib/src/features/song_groups/data/gig_load_validator.dart#L74-L75) | `import 'dart:io'`, `Platform.pathSeparator`, `File(fullPath).existsSync()` | Imported unconditionally by `gigs_controller.dart`. |

**Recommendations (P0):**
1. Extract pure-Dart seed constants (`defaultEditorChords`, `defaultIgnoredFilenameTokens`, `defaultInstrumentTunings`) from `bandmole_database.dart` into a pure-Dart `lib/src/core/domain/bandmole_defaults.dart` file, and guard `BandMoleDatabase` behind a pure-Dart interface or conditional IO/stub library so `bandmole_database_provider_stub.dart` has zero `dart:io` imports.
2. Move root directory picking out of `MainView` into a `SongLibraryDirectoryPicker` domain contract with conditional IO (`song_library_directory_picker_io.dart`) and Web (`song_library_directory_picker_stub.dart`) providers; replace `Platform.isWindows` / `Platform.pathSeparator` in `MainView` with `!kIsWeb && defaultTargetPlatform == TargetPlatform.windows` and pure-Dart path helpers in `SongPathUtils`.
3. Remove `dart:io` from `gig_load_validator.dart` by injecting a platform-neutral `FileExistsPredicate` (with IO fallback provided via a conditional helper rather than direct `File(...).existsSync()`).
4. Remove the redundant direct `shared_preferences_windows: ^2.4.1` dependency from [pubspec.yaml](../pubspec.yaml#L45) (already federated through `shared_preferences: ^2.3.2`).

---

## 3. Platform-by-Platform Findings & Recommendations

### 3.1 Android (First-Release Target)

#### Native SAF Implementation ([MainActivity.kt](../android/app/src/main/kotlin/com/example/bandmole/MainActivity.kt))

| ID | Severity | Location | Finding | Recommendation |
| --- | --- | --- | --- | --- |
| **AND-01** | **Critical** | `MainActivity.kt:19-51` | All MethodChannel handlers (`scan`, `read`, `writeSong`, `deleteDocument`) execute **synchronously on the Android main UI thread**. Large song trees or cloud SAF providers (Google Drive/OneDrive) will freeze the UI or trigger ANRs. | Dispatch `scan`, `read`, `writeSong`, and `deleteDocument` onto an `ExecutorService` / Kotlin coroutine `Dispatchers.IO`, posting `result.success`/`result.error` back on `runOnUiThread`. |
| **AND-02** | **Critical** | `MainActivity.kt:237-246` | `writeSong` falls back from `"wt"` to `"w"` on `UnsupportedOperationException`/`IllegalArgumentException`. On Android 10+ (API 29+), `"w"` **does not truncate** existing files—saving a shorter edited song leaves stale trailing bytes from the older version. | When `"wt"` is unsupported, open with `ParcelFileDescriptor` (`"rw"`) and call `FileOutputStream.channel.truncate(0)` before writing, or explicitly write to a new document / reject if truncation fails so silent corruption cannot occur. |
| **AND-03** | **High** | `MainActivity.kt:135-259`, `io_data_transfer_file_gateway.dart:336-341` | `MainActivity.kt` has no binary `writeBytes` method—`writeSong` only accepts UTF-8 `String`. `_SafStagedSongImport` calls `utf8.decode(song.bytes, allowMalformed: true)` before writing, **silently corrupting non-UTF-8 song files** with `U+FFFD` during ZIP backup import and rollback. | Add a `writeBytes(treeUri, relativePath, bytes: ByteArray, ...)` MethodChannel action (or accept `ByteArray` in `writeSong`) so Backup & Restore preserves exact song bytes on Android SAF. |
| **AND-04** | **High** | `MainActivity.kt:89-118`, `io_song_library_scanner.dart:18-21` | Any exception querying a single SAF subfolder aborts the entire `scan` with `ACCESS`, unlike desktop `IoSongLibraryScanner` which records per-folder `warnings` and continues scanning readable folders. | Catch per-folder query exceptions inside `MainActivity.kt`'s `scan`, return `{ "songs": [...], "warnings": [...] }` (preserving backwards-compatible list parsing in `AndroidSafLibrary`), and surface warnings in `MainView`. |
| **AND-05** | **High** | `MainActivity.kt:65-68` | `onActivityResult` persists `data.flags and (READ or WRITE)` without checking that at least `FLAG_GRANT_READ_URI_PERMISSION` was actually returned or catching `SecurityException` cleanly. Also uses deprecated `startActivityForResult` and overwrites `pendingPickResult` if tapped twice concurrently. | Guard `if (pendingPickResult != null)` (return error/ignore duplicate tap), verify `FLAG_GRANT_READ_URI_PERMISSION != 0`, and migrate to `ActivityResultContracts.OpenDocumentTree` / `registerForActivityResult`. |
| **AND-06** | **Medium** | `MainActivity.kt:150-151, 181, 187-198, 213, 230` | (a) `writeSong` matches subfolders **case-sensitively** (L181) but filenames **case-insensitively** (L213). (b) Missing subfolder throws generic `WRITE` instead of `FOLDER_UNAVAILABLE`, breaking `_mapSafError` mapping to `ChordProSaveErrorCode.folderUnavailable`. (c) `writeSong` with `uriString != null` ignores `overwrite = false`. (d) Hardcoded `"application/octet-stream"` MIME type can cause some Android document providers to append `.bin`. | Normalize subfolder matching consistently (`equals(..., ignoreCase = true)`), emit `FOLDER_UNAVAILABLE` when a parent folder is missing, enforce `overwrite` consistently, and choose `"text/plain"` for `.txt` vs `"application/octet-stream"` (or verify `.chopro` extension preservation on Android 10–15 providers). |
| **AND-07** | **Medium** | `main_view.dart:485-491` | `_resolveFullPath` concatenates `$root/$relativePath` even when `_rootDir` is an Android `content://` tree URI, yielding a malformed URI for missing gig songs. | Guard `root.startsWith('content://')` in `_resolveFullPath` (or carry structured `SongFile` metadata) so broken gig links on Android do not fabricate invalid `content://...` paths. |

#### Android Build, Manifest & Lifecycle Config

| ID | Severity | Location | Finding & Recommendation |
| --- | --- | --- | --- |
| **AND-08** | **High** | `android/app/src/main/AndroidManifest.xml:3-6` | `android:allowBackup` is omitted (defaults to `true`). Android Auto Backup can restore `bandmole.db` containing device-specific SAF `content://` URIs whose permissions do not exist on a new device. Set `android:allowBackup="false"` (BandMole already provides portable ZIP Backup & Restore). |
| **AND-09** | **High** | `android/app/build.gradle.kts:1-5, 41-45`, `android/gradle.properties:1, 6` | (a) `android/gradle.properties:6` sets `android.builtInKotlin=false` while `app/build.gradle.kts` does not apply `org.jetbrains.kotlin.android` alongside AGP `9.1.0`—verify `flutter build apk --debug` in CI so Gradle/Kotlin plugin mismatches cannot hide. (b) `org.gradle.jvmargs=-Xmx8G` exceeds standard 7 GB GitHub Actions Linux runner RAM—lower to `-Xmx4G -XX:MaxMetaspaceSize=1G` (or override in CI). (c) Local host Android SDK (`build-tools/36.0.0`) is missing `aapt` and needs SDK repair for local device runs. |
| **AND-10** | **Medium** | `AndroidManifest.xml:4, 7-15`, `android/app/build.gradle.kts:8, 19, 33-37` | (a) `android:label="bandmole"` should be `"BandMole"`. (b) `namespace` / `applicationId` is still `"com.example.bandmole"` and `release` signing uses `debug` keys (update before store/APK distribution). (c) Add `android:enableOnBackInvokedCallback="true"` for Android 13+ predictive back support and verify Android 15 (API 35+) forced edge-to-edge rendering with `SafeArea` (see Section 4, **H7**). |

---

### 3.2 Windows (First-Release Target)

Windows is the primary verified platform (`flutter build windows` and all 6 desktop integration workflows pass, and `SongLibraryDirectoryPickerHelper` handles `HRESULT(0x80070002)` safely). Remaining polish items:

| ID | Severity | Location | Finding & Recommendation |
| --- | --- | --- | --- |
| **WIN-01** | **Low** | `windows/runner/main.cpp:30`, `windows/runner/Runner.rc:92-98` | Window title is lowercase `L"bandmole"` and `Runner.rc` has template metadata (`"com.example"`, `"bandmole"`). Update window title to `L"BandMole"` and populate proper product/copyright strings. |
| **WIN-02** | **Low** | `windows/runner/win32_window.cpp` | No minimum window size is enforced (`WM_GETMINMAXINFO`), allowing users to resize the window below usable widths (e.g., `< 360px`) where fixed widgets overflow. Enforce a sensible minimum (e.g., `360×480` DIPs scaled by DPI). |
| **WIN-03** | **Low** | `windows/runner/win32_window.cpp:275-288` | `DWMWA_USE_IMMERSIVE_DARK_MODE` only follows the OS registry theme at startup and does not sync when the user toggles BandMole's toolbar Light/Dark button. Optional polish: expose a tiny window theme channel or keep following OS chrome. |
| **WIN-04** | **Medium (Tracked)** | `lib/src/app.dart:31-33` | `ExcludeSemantics` wraps `MaterialApp.router` on Windows to work around upstream Flutter `accessibility_bridge.cc` `ui::AXTree` errors (tracked in `R3-TD-06`). Re-test on future Flutter SDK upgrades and remove once upstream fixes land. |

---

### 3.3 Linux (Next Target)

`BandMoleDatabase` initializes `sqfliteFfiInit()`, `sqlite3 3.7.0` compiles & bundles `libsqlite3` via Dart Native Assets (`linux/CMakeLists.txt:110-113`), and `file_picker_linux 2.0.1` implements directory picking, `saveFile`, and `pickFile` over `org.freedesktop.portal.FileChooser`.

| ID | Severity | Location | Finding & Recommendation |
| --- | --- | --- | --- |
| **LIN-01** | **High** | `io_chordpro_song_store.dart:189-191`, `io_data_transfer_file_gateway.dart:212` | `_relativeDirectory` and `_resolveContainedFile` compare paths using `.toLowerCase()` unconditionally. On case-sensitive Linux filesystems (`/home/User/Songs` vs `/home/user/songs`), this can miscompute relative directories or allow false containment matches. Gate case-insensitive path comparison strictly on `Platform.isWindows` (matching `MainView._relativeSongPath`). |
| **LIN-02** | **High** | `song_repository_provider_io.dart:12` | `SongFilePicker` uses `WindowsSongFilePicker` on Windows and `UnsupportedSongFilePicker` on Linux, Android, macOS, and iOS. Replace the non-Windows fallback with a `FilePicker`-backed `CrossPlatformSongFilePicker` (using `file_picker` `pickFiles`) so standalone file picking works on Linux/macOS/mobile too. |
| **LIN-03** | **Medium** | `linux/runner/my_application.cc:48, 52, 55, 145-147`, `linux/CMakeLists.txt:10` | (a) Window title is lowercase `"bandmole"` → change to `"BandMole"`. (b) `APPLICATION_ID` is `"com.example.bandmole"`. (c) No minimum window size (`gtk_window_set_geometry_hints`). (d) `G_APPLICATION_NON_UNIQUE` allows multiple simultaneous app windows writing to the same `bandmole.db` (consider SQLite `busy_timeout` pragma or unique instance activation). |
| **LIN-04** | **Medium** | `file_picker_linux 2.0.1` | Requires `xdg-desktop-portal` + a desktop backend (GTK/GNOME/KDE) at runtime over D-Bus; headless or minimal WM setups without a portal will throw on directory/ZIP pick. Ensure `MainView` and `DataTransferView` surface clear actionable error messages (already caught by `MainView._pickLibraryRoot`, verify `DataTransferView`) and document the runtime prerequisite in `README.md`. |
| **LIN-05** | **High** | `.github/workflows/quality.yml` | CI `ubuntu-latest` job only runs `flutter test` on the Dart VM—it never compiles the Linux desktop app (`flutter build linux --debug`). Add a `linux-build` CI job (installing `libgtk-3-dev`, `clang`, `cmake`, `ninja-build`, `pkg-config`) and verify headless `xvfb-run` integration execution. |

---

### 3.4 Web (Next Target)

| ID | Severity | Location | Finding & Recommendation |
| --- | --- | --- | --- |
| **WEB-01** | **Critical** | `main_view.dart`, `song_library_directory_picker.dart`, `bandmole_database.dart`, `gig_load_validator.dart` | **Blocks Web compilation completely** (see Section 2, **P0-1**). Decouple these 4 files so `flutter build web --no-pub` succeeds with 0 errors and clean Wasm dry-run. |
| **WEB-02** | **High** | `gig_repository_provider.dart:9-10`, `*_stub.dart` providers | Even after compilation succeeds, Web has no persistent gig store (`_InMemoryGigRepository` loses gigs on page refresh), `UnsupportedSongLibraryScanner` returns empty results, `UnsupportedSongRepository` / `UnsupportedChordProSongStore` / `UnsupportedDataTransferFileGateway` throw `UnsupportedError`, and `file_picker_web` throws on `getDirectoryPath()`. |
| **WEB-03** | **Medium** | `musicbrainz_client.dart:43` | Browsers strip/forbid overriding the `User-Agent` header in `fetch`, and MusicBrainz enforces strict `User-Agent` and rate-limit policies. Plan either a lightweight CORS/User-Agent relay or clear offline-manual fallback on Web. |
| **WEB-04** | **Low** | `web/index.html:21, 26, 32`, `web/manifest.json:2-8` | Template placeholders (`"A new Flutter project."`, lowercase `"bandmole"`, `#0175C2` theme color, forced `"portrait-primary"` orientation). Update branding, description, Material 3 theme color, and `"orientation": "any"`. |

**Web Implementation Path (after P0-1 compilation fix):**
- Persist gigs/sets, favorites, directives, and settings in browser **IndexedDB** (or `SharedPreferences`/JSON store as an interim persistence layer for gigs so gigs survive page reload).
- Implement Web `DataTransferFileGateway` using browser file input (`FilePicker.pickFiles(withData: true)`) for ZIP import and Blob download (`package:web`) for ZIP export—giving Web users immediate full backup/restore portability.
- Support local song libraries via browser File System Access API (`showDirectoryPicker`) where available, with multi-file upload/OPFS fallback for Firefox/Safari.

---

### 3.5 macOS & iOS (Aspirational Targets)

| ID | Severity | Platform & Location | Finding & Recommendation |
| --- | --- | --- | --- |
| **MAC-01** | **Critical** | `macos/Runner/DebugProfile.entitlements`, `macos/Runner/Release.entitlements` | Both entitlements files enable App Sandbox (`com.apple.security.app-sandbox = true`) but **omit** `com.apple.security.network.client` (blocks MusicBrainz HTTP), `com.apple.security.files.user-selected.read-write` (blocks picking/reading/writing song folders and ZIP backups), and `com.apple.security.files.bookmarks.app-scope` (needed to retain folder access across restarts). Add all three entitlements. |
| **MAC-02** | **Medium** | `macos/Runner/Base.lproj/MainMenu.xib:25-61, 333-335`, `AppInfo.xcconfig:8-14` | `MainMenu.xib` still shows literal `"APP_NAME"` in menus/title, defaults window to `800×600` (below the `960px` wide-layout breakpoint), and sets no minimum window size. Update to `"BandMole"`, `1280×720` default, minimum `360×480`, and real bundle ID/copyright. |
| **MAC-03** | **Medium** | `charts_panel_view.dart:182-202`, `metadata_review_view.dart:620-623` | `Ctrl+F` search focus binds only `control: true` (unlike `ChordProEditorView`, which binds both `control: true` and `meta: true` for `Cmd+S`). Add `meta: true` bindings for `Cmd+F` on macOS. |
| **IOS-01** | **High** | `ios/Runner/AppDelegate.swift`, `ios/Runner/Info.plist` | Picking a folder on iOS/macOS returns a temporary security-scoped URL without persisting a security-scoped bookmark; restarting the app loses read/write access to the song library. Implement native bookmark persistence (matching `AndroidSafLibrary`'s persisted tree URI pattern) when targeting Apple platforms. Update `CFBundleDisplayName` (`Bandmole` → `BandMole`) and `PRODUCT_BUNDLE_IDENTIFIER`. |

---

## 4. Responsive Design & Screen-Size Audit (Phones, Tablets, Landscape, Desktop)

Every view, panel, widget, and dialog under `lib/src/` was audited across:
- **Small portrait phones**: `320×568`, `360×640`, `390×844`
- **Landscape / short viewports**: `640×360`, `844×390`
- **Tablets / foldables / split-screen**: `600×960`, `768×1024`, `960–979×720`, `1024×768`
- **Desktop & ultra-wide**: `1280×720`, `1440×900`, `2560×1440`
- **System overlays**: Android/iOS software keyboard (`viewInsets.bottom ≈ 260–290px`), gesture nav bars / display cutouts (`SafeArea`), and accessibility text scaling (`1.3x–2.0x`).

### 4.1 Critical Findings (Crashes, Trapped Dialogs, or Guaranteed Overflows at `1.0x`)

| ID | Location | Root Cause & Pixel Math | Recommended Fix |
| --- | --- | --- | --- |
| **R-C1** | [charts_panel_view.dart:437](../lib/src/features/song_charts/presentation/views/charts_panel_view.dart#L437), [chordpro_editor_view.dart:500-536](../lib/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart#L500-L536) | **Runtime `ArgumentError` crash:** `cardWidth.clamp(240.0, maxWidth)` throws whenever `maxWidth < 240.0`. Inside `_openChartsPicker` (`Dialog` inset `80px` + `Padding(12)` `24px` = `104px` overhead), a `320px` phone (or split-screen `< 344px`) yields `maxWidth = 216.0px` → immediate crash. | Replace with `final effectiveWidth = maxWidth <= 240.0 ? maxWidth : cardWidth.clamp(240.0, maxWidth);` and use compact `insetPadding: EdgeInsets.all(12)` (or full-screen modal sheet on `< 600px`) for `_openChartsPicker`. |
| **R-C2** | [chordpro_editor_view.dart:622-654](../lib/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart#L622-L654) | **`AppBar` horizontal overflow on `320–390px` phones:** Plain-text mode places `leading (56)` + `"Convert to ChordPro" (~155)` + 2 icons (`96`) + `"Save" (~64)` = **`371px`** before the `"ChordPro Editor"` title even gets width (overflows `320px` & `360px` at `1.0x`, crushes title to `19px` on `390px`). | Below `600px`, keep only primary actions (`Save` + compact `Convert` or move `Convert` into the read-only banner CTA + collapse Metadata/Charts into a `PopupMenuButton`), and allow `title` to ellipsize cleanly. |
| **R-C3** | [chordpro_editor_view.dart:419-495, 655-709](../lib/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart#L419-L495) | **Vertical overflow & editor starvation in landscape & with open keyboard:** Non-scrollable filename field + `TabBar` + hint `MaterialBanner` + read-only banner + 2 palettes consume **`282–392px`** above `Expanded(TextField)`. Overflows `640×360` landscape and `360×640` with software keyboard (`~280px`), leaving `0px` for lyrics editing. | Make the narrow editor layout keyboard-aware (e.g., collapsible palettes drawer/toggle or `CustomScrollView`/scrollable header on short viewports `< 520px` available height) and put the hint banner inside the scrollable body so the source `TextField` always retains usable vertical height. |
| **R-C4** | [charts_panel_view.dart:211-339](../lib/src/features/song_charts/presentation/views/charts_panel_view.dart#L211-L339) | **Fixed header overflows vertically on landscape & when search keyboard opens:** Instrument `SegmentedButton`, tuning label, search field, 6–7 filter chips (3–4 wrapped rows on `320–360px`), error banner, and summary consume **`328–386px`** above `Expanded` results—overflowing `360×640` with keyboard open (`240px` left) and `640×360` landscape. | Convert `ChartsPanelView` to a `CustomScrollView` (with `SliverToBoxAdapter` for controls/chips + `SliverList`/`SliverGrid` for results) or wrap controls in a collapsible "Filters" strip on short viewports so the entire panel scrolls smoothly when keyboard/landscape shrinks height. |
| **R-C5** | [conflict_resolution_dialog.dart:28-83](../lib/src/features/data_transfer/presentation/widgets/conflict_resolution_dialog.dart#L28-L83), [data_transfer_view.dart:174](../lib/src/features/data_transfer/presentation/views/data_transfer_view.dart#L174) | **5-button `AlertDialog` with `barrierDismissible: false` overflows & can trap users:** Material 3 `OverflowBar` stacks all 5 buttons vertically (`~296px`) whenever width `< 600px`, pushing total dialog height to `~578px`—overflowing `320×568`, `640×360` landscape (by `~218px`), and `360×640` at `>= 1.3x` text scale. | Replace `AlertDialog.actions` with a `Dialog` containing a `SingleChildScrollView` around BOTH content and a compact `Wrap` of the 5 action buttons (grouped into primary Overwrite/Skip + secondary Overwrite All/Skip All/Cancel), constrained to `maxHeight: MediaQuery.sizeOf(context).height * 0.85`. |
| **R-C6** | [gigs_panel_view.dart:399-461](../lib/src/features/song_groups/presentation/views/gigs_panel_view.dart#L399-L461) | **Broken-song row overflows on `320px` Android phones (and crushes normal titles):** 4 trailing `IconButton`s inherit default `MaterialTapTargetSize.padded` (`4 × 48 = 192px` on mobile), leaving only `4px` for a broken song's `24px`-min `Row([Icon, Text])` on `320px` Android (`20px` on `360px`). | On narrow widths (`< 420px`), collapse song row actions (`Move up`, `Move down`, `Re-link`, `Remove`) into a single `PopupMenuButton` (keeping `Re-link` prominent or inside a compact secondary action row), restoring full title readability while preserving 48×48dp touch targets. |
| **R-C7** | [auto_scrollable_text_widget.dart:221-273](../lib/src/features/lyrics_scroller/presentation/widgets/auto_scrollable_text_widget.dart#L221-L273), [song_relink_dialog.dart:53-130](../lib/src/features/song_groups/presentation/widgets/song_relink_dialog.dart#L53-L130), [set_editor_dialog.dart:65-102](../lib/src/features/song_groups/presentation/widgets/set_editor_dialog.dart#L65-L102), [chordpro_editor_dialogs.dart:24-121](../lib/src/features/chordpro_editor/presentation/widgets/chordpro_editor_dialogs.dart#L24-L121) | **Non-scrollable dialogs overflow in landscape (`640×360`, `844×390`) & when keyboard opens:** `_showChordPopover` (`~470px`), `SongRelinkDialog` (`~523px` with fixed `180px` list), `SetEditorDialog`, `CustomChordDialog`, and `CustomDirectiveDialog` (all `autofocus: true`) lack `scrollable: true` / `SingleChildScrollView`. | Set `scrollable: true` (or wrap content in `SingleChildScrollView` + `ConstrainedBox`) on every dialog; in `SongRelinkDialog`, size the list responsively using available viewport height (`(height * 0.3).clamp(96.0, 220.0)`). |

### 4.2 High-Severity Findings (Mobile Touch Ergonomics, Breakpoints, Cutouts & Text Scaling)

| ID | Location | Finding | Recommended Fix |
| --- | --- | --- | --- |
| **R-H1** | [main_view.dart:167, 332](../lib/src/features/song_loader/presentation/views/main_view.dart#L167) vs [L1172-L1180](../lib/src/features/song_loader/presentation/views/main_view.dart#L1172-L1180) | **Breakpoint mismatch at `960–979px`:** Inner `LayoutBuilder` compares `constraints.maxWidth >= 960` (after `Padding(all: 10)` = `20px`), so wide layout activates at window width `>= 980px`. Meanwhile `_onSongLoaded` and `_closeGigSet` check `MediaQuery.sizeOf(context).width >= 960`. Between `960px` and `979px`, tapping a song or **Close set** animates the wrong `TabController`! | Use a single shared `_isWideLayout(context)` check (or subtract padding / evaluate `LayoutBuilder` outside `Padding`) in `build`, `_onSongLoaded`, and `_closeGigSet`. |
| **R-H2** | [main_view.dart:797-905, 823](../lib/src/features/song_loader/presentation/views/main_view.dart#L797-L905) | **`MainView` `AppBar` crushes/overflows title when Set Mode is active:** On `320px` phones, `Close set` + theme toggle + overflow menu leaves `39px` for `"BandMole"` (`"Ba..."`) and overflows at `>= 1.5x` text scale. At `600px` split-screen with Set Mode active, wide toolbar exceeds `600px` at `>= 1.3x` text scale. Fixed `toolbarHeight: 54` clips scaled text at `2.0x`. | Raise compact toolbar breakpoint from `600` to `680px` (or `720px` when `setModeActive`), use an icon-only `Close set` button with tooltip below `380px`, and remove the hard-coded `toolbarHeight: 54` (use `kToolbarHeight` / let it scale with `textScaler`). |
| **R-H3** | [charts_panel_view.dart:220-237](../lib/src/features/song_charts/presentation/views/charts_panel_view.dart#L220-L237), [chordpro_editor_dialogs.dart:88-104](../lib/src/features/chordpro_editor/presentation/widgets/chordpro_editor_dialogs.dart#L88-L104) | **`SegmentedButton` clips/wraps mid-word on `320–390px` phones:** Equal-width segments for `"Guitar" / "Bass Guitar" / "Ukulele"` need `~372px` (`276px` available on `320px` phone; `216px` in editor picker). Same for `CustomDirectiveDialog`'s `"Global (all songs)" / "This song only"`. | Set `showSelectedIcon: false` on compact widths (or use short label `"Bass"` / `DropdownMenu` / scrollable `ChoiceChip` row below `420px`); in `CustomDirectiveDialog`, replace `SegmentedButton` with `RadioListTile`s or `Wrap` of `ChoiceChip`s. |
| **R-H4** | [main_view.dart:1247-1261](../lib/src/features/song_loader/presentation/views/main_view.dart#L1247-L1261), [metadata_review_view.dart:648-654](../lib/src/features/metadata/presentation/views/metadata_review_view.dart#L648-L654) | **`TabBar` labels wrap & clip on `320–360px` and scaled text:** 4 non-scrollable tabs with default `h:16` label padding leave `43px` per tab on `320px` (`"Charts"` wraps at `1.0x`). `"MusicBrainz Search"` clips at `>= 1.2x`. | Reduce `labelPadding: EdgeInsets.symmetric(horizontal: 8)` and set `isScrollable: true, tabAlignment: TabAlignment.center` (or `start`) when width `< 400px` or `textScaler > 1.2`. |
| **R-H5** | [song_view.dart:244-263, 481-485, 553-666](../lib/src/features/lyrics_scroller/presentation/views/song_view.dart#L481-L485) | **`SongView` rail/bar scaling & touch targets:** (a) `_SongControlsRail` hardcodes `SizedBox(height: 340)` which overflows at `2.0x` text scale (`~360px` needed). (b) `_SongControlsBar` Row 2 (`290px`) orphans the `+` transpose button onto a 3rd row on `320px` phones (`282px` inner). (c) `_buildControlValue` hardcoded `width: 30/42` wraps `"+11"` vertically at `1.5x–2.0x`. (d) `32×32` / `36×36` `shrinkWrap` buttons fall below 48×48dp stage/mobile touch target minimum. | Replace fixed `SizedBox(height: 340)` with intrinsic `SingleChildScrollView` + `ConstrainedBox(minHeight: constraints.maxHeight)` + `IntrinsicHeight`, use `ConstrainedBox(minWidth: ...)` instead of fixed `width` on numeric readouts, remove spacer widgets from `Wrap` (use grouped sub-`Row`s), and give mobile touch buttons at least `44–48dp` hit areas. |
| **R-H6** | [main_view.dart:564](../lib/src/features/song_loader/presentation/views/main_view.dart#L564), [gigs_panel_view.dart:606](../lib/src/features/song_groups/presentation/views/gigs_panel_view.dart#L606), [chordpro_palettes.dart:139](../lib/src/features/chordpro_editor/presentation/widgets/chordpro_palettes.dart#L139) | **Touch scrolling hijacked by immediate drag recognizers:** Wrapping full tiles/chips in immediate `Draggable` and `ReorderableDragStartListener` intercepts finger scrolling on Android/iOS/touch tablets. Also `gigs_panel_view.dart:589` tells mobile users to `"Drop songs here"` even when Songs and Gigs are on separate tabs (`< 980px`). | Use `LongPressDraggable` and `ReorderableDelayedDragStartListener` (or an explicit drag-handle icon) on touch platforms (`Android`/`iOS`), and localize/adapt the empty-set hint when Songs & Gigs aren't side-by-side. |
| **R-H7** | `main_view.dart:1172`, `song_view.dart:208`, `chordpro_editor_view.dart:655`, `app_router.dart:79-82`, `data_transfer_view.dart:656`, `preferences_view.dart:121`, `metadata_review_view.dart:631` | **Missing `SafeArea` across nearly all screens:** Bottom controls (`_SongControlsBar`, Export/Import/Clear Cache buttons) collide with Android 15 gesture navigation bars and iOS home indicators, and landscape notches/cutouts overlap horizontal edges. | Wrap body content in `SafeArea(top: false, ...)` on every `Scaffold` (keeping `AppBar` top-safe via `Scaffold` while protecting bottom/left/right cutouts and gesture bars). |
| **R-H8** | [gigs_panel_view.dart:494-565](../lib/src/features/song_groups/presentation/views/gigs_panel_view.dart#L494-L565) | **Set card header crushes set titles on mobile (`320–360px`):** 4 padded `IconButton`s (`192px`) leave `72px` on `320px` phones (`112px` on `360px`) for `"Set 1: Title"`. | Collapse set actions (`Move up/down`, `Rename`, `Delete`) into a `PopupMenuButton` on narrow widths (`< 420px`). |
| **R-H9** | [metadata_review_view.dart:466-480, 518-563](../lib/src/features/metadata/presentation/views/metadata_review_view.dart#L518-L563) | **Field card header overflows at `2.0x` text scale on `320px` phones:** `Row([Checkbox, Expanded(Column), Chip("Overwrite existing")])` overflows by `~19px` at `2.0x` and crushes labels to `31px` at `1.5x`. | Move the `Fill missing` / `Overwrite existing` badge into a `Wrap` below the field title when `maxWidth < 360` or `textScaler > 1.2`. |
| **R-H10** | [main_view.dart:619](../lib/src/features/song_loader/presentation/views/main_view.dart#L619), [chordpro_palettes.dart:172](../lib/src/features/chordpro_editor/presentation/widgets/chordpro_palettes.dart#L172) | **Fixed-height containers clip scaled text:** `SizedBox(height: 44)` around `MainView` search `TextField` and `SizedBox(height: 46)` around editor palette `ListView` clip vertically at `1.3x–2.0x` text scale. | Replace `SizedBox(height: ...)` with `ConstrainedBox(minHeight: ...)` on the search input and scale palette height by `MediaQuery.textScalerOf(context).scale(...)` (or use a `SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(...))` with intrinsic height). |
| **R-H11** | [main_view.dart:668-690, 1025-1088](../lib/src/features/song_loader/presentation/views/main_view.dart#L1025-L1088) | **Empty states overflow vertically on landscape / open keyboard:** Library empty/no-matches state and Song panel empty state use non-scrollable `Center(Padding(Column(...)))`. | Wrap both empty-state `Column`s in `SingleChildScrollView`. |

### 4.3 Medium & Low Findings (Tablets, Ultra-Wide & Polish)

- **R-M1 (Confirmation dialogs at `2.0x`/landscape):** Add `scrollable: true` to `GigDeleteDialog`, `OverwriteFileDialog`, and `UnsavedChangesDialog` (`gig_delete_dialog.dart:19`, `chordpro_editor_dialogs.dart:137, 162`).
- **R-M2 (`SongView` gig banner truncation):** Split `gigInfo` (`main_view.dart:711`, `song_view.dart:108`) so the position badge (`3/12`) is pinned at the end while only the gig/set title ellipsizes on narrow phones.
- **R-M3 (`SongTextRenderer` narrow-screen readability):** In `song_text_renderer.dart:264-272, 304, 719-747`, size `_ChordDiagramCard` fluidly (fitting 2-up on `360–390px` phones), wrap `{start_of_tab}` / `{start_of_grid}` blocks in horizontal `SingleChildScrollView` so 60–80-char ASCII tabs stay aligned, and allow long `_MetadataChip` text to wrap/constrain within viewport width.
- **R-M4 (`PreferenceView` dropdown breakpoint):** Raise the side-by-side dropdown breakpoint (`preferences_view.dart:224`) from `560px` to `640px` (or `textScaler <= 1.2`) and allow `DropdownButtonFormField` labels to avoid clipping at `320px` and scaled text.
- **R-M5 (Ultra-wide `2560×1440` stretching):** In `charts_panel_view.dart:422-427`, scale grid columns beyond 3 (e.g., `(maxWidth / 340).floor().clamp(1, 5)`) or cap content width (`maxWidth: 1400`); cap `MetadataReviewView` review pane (`metadata_review_view.dart:637`) at `maxWidth: 960`.
- **R-M6 (`ChartsPanelView` picker card header):** On narrow picker cards (`charts_panel_view.dart:530-576`), move secondary icon buttons (`Copy`, `Favorite`) into a second row or compact menu so the chord name and voicing label remain legible.
- **R-L1–L4 (Minor polish):** Constrain `GigEditorDialog` width cleanly across phone/desktop and add a tooltip to its clear-date icon (`gig_editor_dialog.dart:127`); size `ChordProOutlinePanel` sections/directives flexibly when one list is empty (`chordpro_outline_panel.dart:32`); consider exposing **Backup & Restore** consistently or keeping it cleanly discoverable across compact and wide toolbars (`main_view.dart:844-892` vs `963-972`).

---

## 5. Recommended Phased Implementation Plan

### Phase 1 — Critical Mobile/Tablet Layout, Touch & `SafeArea` Fixes (Unblocks Phones & Tablets)
1. Fix **R-C1** (`ChartsPanelView` `clamp` crash), **R-C2** & **R-C3** (`ChordProEditorView` AppBar + keyboard/landscape layout), **R-C4** (`ChartsPanelView` scrollable header), **R-C5** (`ConflictResolutionDialog` scrollable wrapped actions), **R-C6** & **R-H8** (`GigsPanelView` mobile row/set overflow menus), and **R-C7** + **R-M1** (scrollable dialogs).
2. Fix **R-H1** (`MainView` unified `960px` breakpoint), **R-H2**–**R-H5** (compact AppBar, `SegmentedButton`, `TabBar`, `SongView` rail/bar scaling & touch targets), **R-H6** (`LongPressDraggable` / `ReorderableDelayedDragStartListener` on touch), **R-H7** (`SafeArea` across all screens), and **R-H9**–**R-H11** (metadata badges, fixed-height containers, scrollable empty states).
3. Add an automated **Responsive Viewport Matrix** widget test suite covering `320×568`, `360×640`, `640×360` (landscape), `768×1024` (tablet), `970×720` (breakpoint boundary), `1280×720`, `2560×1440`, open software keyboard (`viewInsets.bottom: 280`), and `textScaler: 1.5` / `2.0`.

### Phase 2 — Android SAF Hardening & Android Build Verification (First-Release Target)
1. Fix **AND-01** through **AND-07** in `MainActivity.kt`, `AndroidSafLibrary`, `IoSongLibraryScanner`, `IoChordProSongStore`, `IoDataTransferFileGateway`, and `MainView._resolveFullPath` (background-thread SAF I/O, truncating overwrites, binary `writeBytes`, per-folder scan warnings, permission & concurrency guards).
2. Update `AndroidManifest.xml` (`android:allowBackup="false"`, `android:label="BandMole"`, `enableOnBackInvokedCallback`), tune `android/gradle.properties` JVM args for CI, repair local Android SDK `build-tools/36.0.0`, and verify `flutter build apk --debug` plus real Android 10+ device/emulator SAF workflows (including reboot/force-stop persistence).

### Phase 3 — Cross-Platform Dart Decoupling, Linux Readiness & Web Compilation Unblock
1. Execute **P0-1** (remove unconditional `dart:io` & `filepicker_windows` from `MainView`, `bandmole_database.dart`, `gig_load_validator.dart`, and `song_library_directory_picker.dart`) so `flutter build web --no-pub` passes cleanly with zero `dart:ffi` / `dart:io` errors.
2. Fix Linux defects **LIN-01**–**LIN-04** (gate case-insensitive path matching to Windows only, cross-platform `SongFilePicker`, window title `"BandMole"`, min window size) and Windows polish **WIN-01**–**WIN-02** (`L"BandMole"`, `Runner.rc`, `WM_GETMINMAXINFO`).
3. Update `web/index.html` and `web/manifest.json` branding (**WEB-04**).

### Phase 4 — Multi-Platform CI Matrix (`.github/workflows/quality.yml`)
1. Add `android-build` (`ubuntu-latest`: `flutter build apk --debug`), `linux-build` (`ubuntu-latest`: GTK3 deps + `flutter build linux --debug`), and `web-build` (`ubuntu-latest`: `flutter build web --no-pub`) jobs alongside existing `flutter` (90% branch coverage) and `windows-integration` jobs.

### Phase 5 — Web Runtime Storage/Files & Apple Platforms (Next / Aspirational)
1. Implement Web persistent gig storage (IndexedDB/OPFS or `SharedPreferences` JSON store), browser ZIP import/export in `DataTransferFileGateway`, and File System Access API / multi-file library import (**WEB-02**, **WEB-03**).
2. Add macOS sandbox entitlements (`network.client`, `files.user-selected.read-write`, `files.bookmarks.app-scope`), fix `MainMenu.xib` & `Cmd+F`, and implement iOS/macOS security-scoped folder bookmarks (**MAC-01**–**MAC-03**, **IOS-01**).

---

## 6. Measurable Success Criteria (Definition of Done)

### Build & Platform CI Gates
- [x] **Windows**: `flutter build windows --debug` (via integration builds) and all 6 Windows integration suites (`release_1..6_workflow_test.dart -d windows`) pass with window title `BandMole` and minimum window size (`360×480` DIPs via `WM_GETMINMAXINFO`) enforced.
- [x] **Android**: `flutter build apk --debug --target-platform android-x64` built cleanly after repairing local SDK `build-tools;36.0.0`, installing `cmake;3.22.1`, and adding `kotlin.incremental=false` to `android/gradle.properties`; verified live on Android 15 tablet (`Pixel_Tablet_API_35`) and Android 11/15 phone emulators (`BandMole_Phone_API_30`, `Pixel_8_BandMole_API_35`) with sample songs; CI `android-build` job added. *(Full physical-device sign-off for reboot persistence and live MusicBrainz HTTPS remains open.)*
- [x] **Linux**: `flutter build linux --debug` built cleanly inside Ubuntu 24.04 + Flutter `3.47.1` and launched live via WSLg with `xdg-desktop-portal` / `xdg-desktop-portal-gtk` folder picker active and `"BandMole"` title + `360×480` minimum size enforced; CI `linux-build` job added.
- [x] **Web**: `flutter build web --no-pub` succeeds with exit code `0` (including Wasm dry run) and zero `dart:io` / `dart:ffi` / `win32` incompatibilities; `lib/` contains zero unconditional `dart:io` or `filepicker_windows` imports outside conditional `*_io.dart` files; Phase 5 Web support implemented (`WebSongLibraryStore`, `dart:js_interop` File System Access API `showDirectoryPicker` with `<input webkitdirectory>` fallback, `WebSongLibraryScanner`, `WebSongFileReader`, `WebChordProSongStore`, `WebDataTransferFileGateway` with Blob ZIP download & `FilePicker.pickFile` import + atomic rollback, and `SharedPreferencesGigRepository` persisting gigs in browser `localStorage`); CI `web-build` job added.
- [x] **macOS & iOS** *(configuration, iPad viewport tests & CI build job)*: macOS entitlements include `network.client`, `files.user-selected.read-write`, and `files.bookmarks.app-scope`; `Cmd+F` works in Charts & Metadata; `MainMenu.xib` and `Info.plist` use `BandMole` branding; iPad `TargetPlatform.iOS` layouts (`768×1024`, `834×1194`, `1024×768`, `1024×1366`, `1366×1024`) verified in `test/responsive_layout_matrix_test.dart`; `ios-build` (`macos-latest`, `flutter build ios --debug --no-codesign`) added to `.github/workflows/quality.yml`. *(Phase 5 iOS/macOS security-scoped folder bookmark persistence and interactive Xcode/macOS testing remain open.)*

### Responsive Layout & Multi-Form-Factor Gates
- [x] **Zero crashes or RenderFlex overflows** across all 8 views (`MainView`, `SongView`, `GigsPanelView`, `ChordProEditorView`, `ChartsPanelView`, `MetadataReviewView`, `DataTransferView`, `PreferenceView`) and all dialogs (`ConflictResolutionDialog`, `GigEditorDialog`, `SetEditorDialog`, `SongRelinkDialog`, `GigDeleteDialog`, `CustomChordDialog`, `CustomDirectiveDialog`, `OverwriteFileDialog`, `UnsavedChangesDialog`, chord popover, editor Charts picker) verified by `test/responsive_layout_matrix_test.dart` across:
  - Small phone portrait: `320×568`, `360×640`, `390×844`
  - Phone landscape: `640×360`, `844×390`
  - Tablet / split-screen: `600×960`, `768×1024`, `970×720` (wide/narrow boundary), `1024×768`
  - Desktop & ultra-wide: `1280×720`, `2560×1440`
  - Software keyboard open (`viewInsets.bottom: 280`) on portrait phone & landscape
  - Accessibility text scaling (`textScaler: 1.5` and `2.0`) on phone & tablet
- [x] **`MainView` breakpoint consistency**: Window widths `960–979px` switch tabs accurately on song selection and **Close set** via unified `_isWideLayout` computed from `outerConstraints.maxWidth >= 960` with zero `MediaQuery` vs `LayoutBuilder` desynchronization.
- [x] **Touch & `SafeArea` compliance**: All `Scaffold` bodies respect bottom/horizontal system insets (`SafeArea`), mobile touch scrolling uses `LongPressDraggable` / `ReorderableDelayedDragStartListener` on Android/iOS without accidental immediate drags, and performance controls adapt cleanly across mobile and desktop viewports.

### Verification & Regression Gates
- [x] `flutter analyze --no-pub` and `dart analyze` report **0 issues**.
- [x] `flutter test --coverage --branch-coverage` passes with **0 failures** (**262/262 tests**) and `dart run tool/check_coverage.dart` passes **≥ 90.0% branch coverage** across all 10 tracked areas (**94.9%** overall, `3090/3255`).
- [ ] Android 10+ physical device / emulator manual sign-off verifies SAF folder pick, nested scan, `.chopro` save/overwrite/truncation, ZIP export/import/rollback, live MusicBrainz HTTPS, and portrait/landscape phone + tablet layouts.

---

## 7. Verified Implementation Results (2026-12-11)

| Verification Command | Result | Details |
| --- | --- | --- |
| `flutter analyze --no-pub` & `dart analyze` | **PASS** (0 issues) | Clean across all updated Dart & test files |
| `flutter build web --no-pub` | **PASS** (exit 0) | Wasm dry run succeeded; `build\web` compiled cleanly |
| `flutter test --coverage --branch-coverage` | **PASS** (269/269) | Includes `test/responsive_layout_matrix_test.dart` (with iPad `TargetPlatform.iOS`) and Phase 5 Web unit tests |
| `dart run tool/check_coverage.dart` | **PASS** (10/10 ≥ 90%) | `core` 97.1%, `song_loader` 92.4%, `lyrics_scroller` 95.4%, `preferences` 92.9%, `song_groups` 96.2%, `chordpro_editor` 93.1%, `song_charts` 94.7%, `metadata` 96.3%, `data_transfer` 94.9%, `navigation` 100.0%; **94.9% overall (3187/3357)** |
| `integration_test/release_1..6_workflow_test.dart -d windows` | **PASS** (6/6 suites, 8/8 cases) | Verified updated Windows C++ runner (`BandMole` title, `Runner.rc`, `WM_GETMINMAXINFO` min `360×480` DIPs) and end-to-end Releases 1–6 |
| `flutter build apk --debug --no-pub --target-platform android-x64` | **PASS** (exit 0) | Built `app-debug.apk` with updated `MainActivity.kt` & `kotlin.incremental=false`; verified live on `Pixel_Tablet_API_35` (Android 15 tablet) and `BandMole_Phone_API_30` (Android 11 phone) |
| `flutter build linux --debug` (Ubuntu 24.04 / Docker + WSLg) | **PASS** (exit 0) | Built `build/linux/x64/debug/bundle/bandmole`; verified live GTK3 window and `xdg-desktop-portal-gtk` folder picker via WSLg |
| `flutter test test/responsive_layout_matrix_test.dart` | **PASS** (5/5) | Includes `TargetPlatform.iOS` iPad portrait/landscape matrix (`768×1024`, `834×1194`, `1024×768`, `1024×1366`, `1366×1024`) |

### Remaining Open Items
1. **Android 10+ physical device manual sign-off** (reboot/force-stop SAF grant persistence, live MusicBrainz HTTPS, and CI `android-build` runner execution).
2. **GitHub Actions CI verification** of `android-build`, `linux-build`, `web-build`, and `ios-build` (`macos-latest`) on push/PR.
3. **Phase 5 remaining**: iOS/macOS security-scoped folder bookmarks across app restarts (and optional IndexedDB `FileSystemDirectoryHandle` persistence on Web so browsers don't require re-picking the folder after a page reload).
