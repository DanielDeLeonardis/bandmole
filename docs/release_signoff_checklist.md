# BandMole Multi-Platform Release Sign-Off Checklist

> Companion verification runbook for §3 of [platform_review_tech_debt.md](platform_review_tech_debt.md).  
> Target identifiers: `com.bandmole.app` · Flutter `3.47.1` · Branch: `platform_review`

---

## 1. Remote GitHub Actions CI Sign-Off (All 7 Jobs)

Push the `platform_review` branch from a shell with GitHub SSH/HTTPS credentials configured:

```bash
git push -u origin platform_review
```

Verify that all 7 jobs in [.github/workflows/quality.yml](../.github/workflows/quality.yml) pass on the pushed commit / PR:

- [ ] `flutter` (`ubuntu-latest`): `dart analyze`, `flutter test --coverage --branch-coverage`, `dart run tool/check_coverage.dart` (≥ 90% across all 10 areas)
- [ ] `windows-integration` (`windows-latest`): `integration_test/release_1..6_workflow_test.dart -d windows`
- [ ] `android-build` (`ubuntu-latest`): `flutter build apk --debug`
- [ ] `linux-build` (`ubuntu-latest`): GTK3/SQLite dependencies + `flutter build linux --debug`
- [ ] `web-build` (`ubuntu-latest`): `flutter build web --no-pub`
- [ ] `ios-build` (`macos-latest`): `flutter build ios --debug --no-codesign` (verifies `ios/Runner/AppDelegate.swift` bookmarks & `com.bandmole.app`)
- [ ] `macos-build` (`macos-latest`): `flutter build macos --debug` (verifies `macos/Runner/MainFlutterWindow.swift` bookmarks & `com.bandmole.app`)

---

## 2. Android 10+ SAF Device Sign-Off

### Already Verified on Android 11 Emulator (`BandMole_Phone_API_30`, API 30)
- [x] `flutter build apk --debug --no-pub --target-platform android-x64` builds `com.bandmole.app` cleanly
- [x] APK installs, launches (`com.bandmole.app/.MainActivity`), force-stops (`am force-stop com.bandmole.app`), and cold-relaunches with zero `AndroidRuntime` or Flutter errors
- [x] `flutter test integration_test/release_1_workflow_test.dart -d emulator-5554` passes **2/2** (recursive scan, song playback/scroll, Light/Dark persistence, unified `BandMoleDatabase`, unavailable-root recovery)

### Physical Android 10+ Device Manual Steps
1. Install the debug or signed release APK (`flutter install` or `adb install -r build/app/outputs/flutter-apk/app-debug.apk`).
2. Tap **Choose song library folder** and select a shared-storage folder (e.g., `Documents/BandMoleSongs`) containing nested `.chopro` and `.txt` files.
   - [ ] Recursive scan lists all songs and subfolders; opening a song plays/scrolls cleanly.
3. Force-stop BandMole from Android App Info, then **reboot the physical device**, and reopen BandMole.
   - [ ] Persisted SAF tree grant reopens the library automatically without re-picking.
4. Create a new `.chopro` song and save it into the SAF folder; reopen and overwrite it with **shorter** content.
   - [ ] File size shrinks cleanly with **zero trailing stale bytes** from the previous longer save (verifies `"wt"` / `truncate(0)` on API 29+).
5. Open a `.txt` song, confirm it is read-only, click **Convert to ChordPro**, and save as `.chopro`.
   - [ ] Original `.txt` file remains untouched and the new `.chopro` file appears in the library.
6. Open **Preferences → Backup & Restore**: export a full `.zip` backup, delete/edit a local song & gig, then import the `.zip` (testing **Overwrite** and **Cancel** rollback).
   - [ ] Atomic restore and cancel rollback leave SQLite and SAF files consistent.
7. Open **Metadata Lookup** for a known song over Wi-Fi/cellular.
   - [ ] Live MusicBrainz HTTPS lookup returns candidates and writes reviewed directives cleanly; airplane mode degrades cleanly to cached/manual editing.

---

## 3. Web Multi-Browser Sign-Off (Chrome, Edge, Firefox, Safari)

Build and serve the production Web bundle locally:

```bash
flutter build web --no-pub
python -m http.server 8765 --bind 127.0.0.1 --directory build/web
```

Open `http://127.0.0.1:8765/` in each target browser and verify:

| Check | Chrome / Edge | Firefox | Safari (macOS/iOS) |
| --- | --- | --- | --- |
| App boots cleanly; empty state displays `"Choose a folder containing your ChordPro or text music files."` | [ ] | [ ] | [ ] |
| Folder selection loads nested songs (`showDirectoryPicker` on Chrome/Edge; `<input webkitdirectory>` on Firefox/Safari) | [ ] | [ ] | [ ] |
| Cancelling the folder picker resolves cleanly without hanging (`cancel` + `window.focus` fallback) | [ ] | [ ] | [ ] |
| Reloading the page persists Light/Dark theme & Gigs in `localStorage`; Chrome/Edge reconnects via IndexedDB handle (`PTD-02`) | [ ] | [ ] | [ ] |
| Firefox/Safari session-only mode shows the `web_session_only_library_indicator` info icon (`PTD-04`) | N/A (read-write) | [ ] | [ ] |
| **Backup & Restore → Export to ZIP** triggers a `.zip` file download (`document.body` attached `<a>`, `PTD-04`) | [ ] | [ ] | [ ] |
| **Metadata Lookup** omits `User-Agent` (`PTD-01`); verify live MusicBrainz CORS response or clean offline/manual fallback | [ ] | [ ] | [ ] |

---

## 4. Interactive macOS & iPadOS Sign-Off (Requires Mac + Xcode)

Run on a macOS machine with Xcode installed:

```bash
flutter pub get
flutter run -d macos
flutter run -d <ipad-simulator-id>
```

- [ ] **macOS Desktop**: Window opens with minimum `360×480`, `BandMole` title/menu bar, and working `Cmd+F` / `Cmd+S` shortcuts.
- [ ] **macOS Security-Scoped Bookmarks (`PTD-08`)**: Pick a sandboxed folder outside the container (e.g. `~/Documents/BandMoleSongs`), quit the app completely (`Cmd+Q`), relaunch, and verify the folder scans and saves edits without re-picking.
- [ ] **iPadOS Simulator / Device**: Verify portrait (`768×1024`) and landscape (`1024×768`) layouts, delayed touch drag-to-reorder in Gigs/Editor, and `AppleBookmarkLibrary` bookmark persistence across app restart.
