# Multi-Platform Support & Responsive Design

> Last updated: 2026-12-28  
> Application / Bundle ID: `com.bandmole.app` · License: `AGPL-3.0-or-later` · Flutter `3.47.1` · Dart `^3.13.1`

BandMole targets **Windows 10+** and **Android 10+** for first release, **Linux** and **Web** next, and maintains **macOS** and **iOS** runner configurations, security-scoped bookmarks, and CI build jobs.

---

## 1. Platform Support Matrix

| Platform | Tier | Persistence | Song Library & File Access | Build / CI Verification |
| --- | --- | --- | --- | --- |
| **Windows 10+** | First Release | Unified SQLite (`bandmole.db` via `sqflite_common_ffi`) | `file_picker` v13 + `SongLibraryDirectoryPickerHelper` (`initialDirectory` validation & null retry) | `windows-integration` CI job (all 7 functional integration suites) |
| **Android 10+** | First Release | Unified SQLite (`bandmole.db` via `sqflite`) | Storage Access Framework (`AndroidSafLibrary` / `MainActivity.kt` background `ExecutorService`) | `android-build` CI job; locally verified on Android 11 phone & Android 15 tablet emulators |
| **Linux** | Next | Unified SQLite (`bandmole.db` via `sqflite_common_ffi` + bundled `sqlite3`) | `file_picker` (XDG Desktop Portal) with automatic `zenity` → `kdialog` fallback | `linux-build` CI job; locally built & tested on Ubuntu 24.04 + WSLg |
| **Web** | Next | `SharedPreferences` (`localStorage`, including `SharedPreferencesGigRepository` with quota cache-pruning retry) | `WebSongLibraryStore` (`dart:js_interop` File System Access API `showDirectoryPicker` + IndexedDB handle reconnect, with `<input webkitdirectory>` session-only fallback) | `web-build` CI job (`flutter build web --no-pub`, JS + Wasm dry run clean) |
| **macOS** | Aspirational | Unified SQLite (`bandmole.db` via `sqflite`) | `file_picker` + `AppleBookmarkLibrary` (`MainFlutterWindow.swift` `.withSecurityScope` bookmarks) | `macos-build` CI job (`macos-latest`) |
| **iOS / iPadOS** | Aspirational | Unified SQLite (`bandmole.db` via `sqflite`) | `file_picker` + `AppleBookmarkLibrary` (`AppDelegate.swift` `.minimalBookmark` bookmarks) | `ios-build` CI job (`macos-latest`) + `TargetPlatform.iOS` iPad layout matrix tests |

---

## 2. Platform-Specific Implementation Details

### Cross-Platform `dart:io` Isolation
All `dart:io` imports in `lib/` live behind conditional `if (dart.library.io)` helpers and providers so Web JS and Wasm builds compile cleanly with zero FFI dependencies:
- `lib/src/core/data/legacy_db_path_helper*.dart`, `lib/src/core/data/pdf_file_saver*.dart`, `lib/src/core/audio/offline_audio_player*.dart`, `lib/src/core/platform/external_url_launcher*.dart`, & `lib/src/core/providers/bandmole_database_provider*.dart`
- `lib/src/features/song_groups/data/platform_file_exists*.dart`
- `lib/src/features/lyrics_scroller/data/song_asset_loader*.dart`
- `lib/src/features/song_loader/data/song_file_deleter*.dart`, `lib/src/features/song_loader/presentation/providers/song_library_directory_picker_provider*.dart`, `song_library_scanner_provider*.dart`, `song_repository_provider*.dart`
- `lib/src/features/chordpro_editor/presentation/providers/chordpro_song_store_provider*.dart`
- `lib/src/features/song_charts/presentation/providers/chord_chart_favorites_provider*.dart`, `instrument_tuning_repository_provider*.dart`, `guitar_lick_repository_provider*.dart`
- `lib/src/features/data_transfer/presentation/providers/data_transfer_file_gateway*.dart`
- `lib/src/features/song_discovery/presentation/providers/discovery_cache_provider*.dart`

### Windows
- Runner branding: `BandMole` window title ([main.cpp](../windows/runner/main.cpp)), version/copyright metadata ([Runner.rc](../windows/runner/Runner.rc)), and `360×480` DIP minimum window size via `WM_GETMINMAXINFO` ([win32_window.cpp](../windows/runner/win32_window.cpp)).
- File/folder picking is consolidated on `file_picker` v13 (`CrossPlatformSongFilePicker` and `SongLibraryDirectoryPickerHelper.pickWindowsDirectory`).
- Root `ExcludeSemantics` guard in [app.dart](../lib/src/app.dart) remains active on Windows to prevent Flutter `3.47.1` `accessibility_bridge.cc` `ui::AXTree` errors during interactive desktop sessions (see **TD-01** in [tech_debt.md](tech_debt.md)).

### Android (API 29+ / Android 10+)
- Native SAF channel `bandmole/android_library` in [MainActivity.kt](../android/app/src/main/kotlin/com/bandmole/app/MainActivity.kt):
  - Executes `scan`, `read`, `writeSong`, `writeBytes`, and `deleteDocument` on a background `ExecutorService` (preventing UI-thread ANRs), and exposes `openUrl` (`Intent.ACTION_VIEW`) for validated `http`/`https` ChordPro links.
  - Truncates overwrites safely via `"wt"` with a `ParcelFileDescriptor` `truncate(0)` fallback so shorter edits never leave trailing stale bytes.
  - Supports binary `writeBytes` and `createSubfolders` for byte-exact ZIP backup restore and rollback, plus per-subfolder partial-scan warning reporting.
  - Guards concurrent `pickRoot` calls and maps missing parent folders to `FOLDER_UNAVAILABLE`.
- Manifest & Gradle ([AndroidManifest.xml](../android/app/src/main/AndroidManifest.xml), [build.gradle.kts](../android/app/build.gradle.kts)):
  - `applicationId` / `namespace` = `com.bandmole.app`, `android:label="BandMole"`, `android:allowBackup="false"`, `android:enableOnBackInvokedCallback="true"`.
  - Release signing reads gitignored `android/key.properties` (see [key.properties.example](../android/key.properties.example)) or `BANDMOLE_KEYSTORE_*` CI env vars, falling back to debug signing when unconfigured.
  - On Windows development hosts where `PUB_CACHE` and the repository live on different drive letters, add `kotlin.incremental=false` to gitignored `android/local.properties`.

### Linux
- Window title `"BandMole"`, `APPLICATION_ID` `"com.bandmole.app"`, and `360×480` minimum window size ([my_application.cc](../linux/runner/my_application.cc), [CMakeLists.txt](../linux/CMakeLists.txt)).
- Case-sensitive path matching is preserved in `IoChordProSongStore` and `IoDataTransferFileGateway`.
- Folder picking tries XDG Desktop Portal first (`file_picker`), then falls back to `zenity` → `kdialog` → an actionable `StateError` ([song_library_directory_picker.dart](../lib/src/features/song_loader/data/song_library_directory_picker.dart)).

### Web
- Uses pure `dart:js_interop` ([web_directory_bridge_web.dart](../lib/src/features/song_loader/data/web_directory_bridge_web.dart)) so both JS and Wasm dry runs pass cleanly.
- Chrome/Edge: opens folders via `showDirectoryPicker()` with direct read/write support and persists `FileSystemDirectoryHandle` in IndexedDB (`bandmole_web_handles` / `directory_handles`) for one-click permission reconnect after reload.
- Firefox/Safari fallback: uses `<input webkitdirectory>` (with DOM attachment and `window.focus` cancel fallback) and surfaces a localized session-only indicator (`web_session_only_library_indicator`) when `!store.canWriteThrough`.
- Backup exports download `.zip` Blobs via a DOM-attached `<a>` element; `MusicBrainzClient` and `DiscoveryHttpClient` omit the Fetch-forbidden `User-Agent` header when `kIsWeb` is true (with CORS-blocked discovery requests surfaced via actionable fallback guidance); `SharedPreferencesGigRepository` prunes the metadata cache and retries once on `localStorage` quota errors.

### macOS & iOS
- Sandbox entitlements include `network.client`, `files.user-selected.read-write`, and `files.bookmarks.app-scope` ([DebugProfile.entitlements](../macos/Runner/DebugProfile.entitlements), [Release.entitlements](../macos/Runner/Release.entitlements)); `MainMenu.xib` and `Info.plist` use `BandMole` / `com.bandmole.app`; `Cmd+F` works in Charts and Metadata views.
- Security-scoped folder bookmark persistence across app restarts is implemented via [apple_bookmark_library.dart](../lib/src/features/song_loader/data/apple_bookmark_library.dart) (`bandmole/apple_bookmarks`), [MainFlutterWindow.swift](../macos/Runner/MainFlutterWindow.swift) (`.withSecurityScope`), and [AppDelegate.swift](../ios/Runner/AppDelegate.swift) (`.minimalBookmark` via `FlutterImplicitEngineDelegate`).

---

## 3. Responsive Layout Rules

Layouts adapt strictly to **available viewport width** rather than device labels:
- **Wide layout (`>= 960 px`)**: Side-by-side Songs panel and active tab pane (`Song`, `Gigs`, `Music Theory Studio`) synchronized from a single `_isWideLayout` calculation in `MainView`.
- **Compact toolbar (`< 600 px`)**: Secondary toolbar actions collapse into a `More actions` overflow menu; `SongView` switches from a right-hand labelled control rail to a compact full-width bottom control bar so lyrics span the full screen width.
- **Touch & inset ergonomics**: All `Scaffold` bodies respect `SafeArea` system insets; mobile drag-to-reorder uses `LongPressDraggable` / `ReorderableDelayedDragStartListener` on Android/iOS so scrolling is never hijacked by accidental drags; dialogs constrain height and scroll cleanly under software keyboards (`viewInsets.bottom: 280`) and `2.0x` accessibility text scaling.
- **Automated viewport coverage**: [responsive_layout_matrix_test.dart](../test/responsive_layout_matrix_test.dart) verifies zero overflows or crashes across phone portrait (`320×568`, `360×640`, `390×844`), phone landscape (`640×360`, `844×390`), tablet/iPad (`600×960`, `768×1024`, `834×1194`, `970×720`, `1024×768`, `1024×1366`, `1366×1024`), desktop (`1280×720`), ultra-wide (`2560×1440`), keyboard-open, and `1.5x`/`2.0x` text scales.
