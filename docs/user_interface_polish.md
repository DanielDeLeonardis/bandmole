# BandMole User Interface Polish & Simplification Proposal

> Status: Implemented and verified on Windows desktop (2026-12-09). Declutters chrome, elevates global actions into a dedicated top application toolbar, simplifies theming to a cohesive Material 3 Light/Dark mode with a one-tap toolbar toggle, and makes Set Mode controls strictly contextual.

---

## 1. Goals & Design Principles

1. **Stage-ready clarity:** Maximize lyric and setlist readability on both desktop monitors and mobile screens by eliminating dead chrome and visual clutter.
2. **Clear hierarchy of actions:** Separate **app-level actions** (library folder, song creation/editing, metadata import, Light/Dark mode, backup, preferences, and active set dismissal) into a single top toolbar rather than burying them inside the Songs panel.
3. **Strictly contextual controls:** Show controls only when they apply—most notably, display **Close set** only while actively working inside a gig set.
4. **Cohesive Material 3 theming:** Replace legacy `primaryColor`-only themes (which leave Material 3 controls in default purple) with a crisp, unified **Light** and **Dark** color system designed for bright rehearsal rooms and low-light stages.
5. **Zero regression to core invariants:** Preserve Release 2 set-mode locking, Release 3–6 workflows, offline-first behavior, desktop keyboard-only navigation, English localization, and backwards compatibility with existing `bandmole.db` settings and `.zip` backups.

---

## 2. Current UI Audit Findings

Inspecting the current presentation layer identified six concrete friction points:

| Area | Current Implementation | Pain Point |
| --- | --- | --- |
| **Top chrome & Songs panel header** | [main_view.dart](../lib/src/features/song_loader/presentation/views/main_view.dart#L730-L794) places 5 icon buttons (`Choose folder`, `New song`, `Edit/Convert`, `Import metadata`, `Preferences`) inside the Songs `Card` header alongside `Root: <path>`. | The root path truncates to a few characters inside the 300–380 px side panel. On narrow screens, switching to **Song**, **Gigs**, or **Charts** tabs hides Preferences and song actions completely. In set mode, locking the Songs panel also locks out Preferences and theme switching. |
| **Permanent disabled `Close set` row** | [main_view.dart](../lib/src/features/song_loader/presentation/views/main_view.dart#L814-L823) renders an always-present full-width row with a disabled `Close set` button and `SizedBox(height: 10)` at the top of the app. | Wastes ~50 px of vertical space across the entire app whenever no set is active and displays a permanently greyed-out button that confuses new users. |
| **Theme system (`ColorScheme` clash)** | [app_themes.dart](../lib/src/features/preferences/domain/app_themes.dart#L10-L27) builds `ThemeData(brightness: ..., primaryColor: Colors.blue[700])` without `ColorScheme.fromSeed`. | In Material 3, omitting `colorScheme` leaves tabs, switches, checkboxes, chips, and filled buttons in Flutter's default purple while `SongView` and `PreferenceView` manually paint raw blue/green—creating a discordant mixed palette. |
| **Cluttered Preferences screen** | [preferences_view.dart](../lib/src/features/preferences/presentation/views/preferences_view.dart#L51-L194) stacks 4 large bright full-width cards (`Green Light`, `Green Dark`, `Blue Light`, `Blue Dark`) with no selected-state indicator, unconstrained desktop width, and buries **Backup & Restore** off-screen below metadata dropdowns. | Requires scrolling past 4 redundant theme banners and 5 metadata controls just to reach Backup & Restore, offers no fast way to toggle Light/Dark mode during rehearsal/performance, and stretches edge-to-edge on wide displays. |
| **Song performance controls (`SongView`)** | [song_view.dart](../lib/src/features/lyrics_scroller/presentation/views/song_view.dart#L87-L168) reserves a fixed `176 px` right gutter on all screen widths and styles buttons with `ElevatedButton(backgroundColor: Theme.of(context).primaryColor)` without explicit foreground contrast or grouping. | On phones (< 480 px), the fixed `176 px` right rail consumes over 40% of screen width, forcing heavy chord/lyric wrapping. Buttons float without grouping or section labels, and contrast can degrade across themes. |
| **Visual inconsistency & unused legacy widgets** | [gigs_panel_view.dart](../lib/src/features/song_groups/presentation/views/gigs_panel_view.dart#L255-L271) uses an unbordered raw `DropdownButton`; `MainView`'s `aA` case-sensitive button has minimal visual feedback; empty states are bare centered text; `ToolTipRaisedButton` and `ToolTipRoundedText` in `lib/src/core/widgets/` are completely unused. | Minor visual inconsistencies make panels feel stitched together across releases rather than a single polished application. |

---

## 3. Proposed Solution

### 3.1 Dedicated Top Application Toolbar (`MainView`)

Introduce a clean, single-row `AppBar` (height `52–56 px`, subtle bottom divider) as the dedicated top line of `MainView`, completely separate from the Songs panel.

**Wide layout (`>= 600 px`):**
```text
+-------------------------------------------------------------------------------------------------+
| [icon] BandMole  | [Folder] [+ New] [Edit] [Metadata]       [x Close set]* | [Sun/Moon] [Gear] |
+-------------------------------------------------------------------------------------------------+
|  Songs Panel (300-360px)     |  [ Song ]   [ Gigs ]   [ Charts ]                                |
|  FolderName (42 songs)       |  --------------------------------------------------------------- |
|  [ Search songs...     ][aA] |  Active panel content                                            |
|  > Acoustic/                 |                                                                  |
|    song_one.chopro           |                                                                  |
+------------------------------+------------------------------------------------------------------+
  * "Close set" button is ONLY rendered when working on an active set (setModeActive == true).
```

**Narrow layout (`< 600 px`):**
```text
+---------------------------------------------------+
| BandMole        [x Close set]*  [Sun/Moon] [More] |
+---------------------------------------------------+
|   [ Songs ]   [ Song ]   [ Gigs ]   [ Charts ]    |
+---------------------------------------------------+
| Active tab content                                |
+---------------------------------------------------+
  [More] overflow menu contains: Choose Folder, New Song, Edit/Convert Song,
  Import Metadata, Backup & Restore, and Preferences (keeping the top bar uncrowded).
```

**Toolbar Action Rules:**
- **Library & Song Actions** (`Choose folder`, `New song`, `Edit / Convert song`, `Import metadata`):
  - Keep existing stable keys (`new_chordpro_button`, `edit_chordpro_button`, `main_open_metadata`) and tooltips so desktop keyboard navigation and shortcuts remain intuitive.
  - Automatically disabled while `setModeActive == true` so performers cannot accidentally leave or mutate songs mid-set.
  - On narrow widths (`< 600 px`), collapse cleanly into a `PopupMenuButton` (`main_toolbar_overflow_menu`) so the top bar never wraps or overflows.
- **Contextual `Close set` Button** (`close_gig_set_button`):
  - **Only shown when `setModeActive == true`.** Completely absent from the widget tree when browsing normally (zero reserved empty space).
  - Styled as a clear, high-contrast tonal button (`FilledButton.tonalIcon` using `colorScheme.errorContainer` / `onErrorContainer` or `secondaryContainer`) so it is unmistakable on stage without cluttering non-gig usage.
- **Global Utility Actions** (right-aligned):
  - **Light / Dark Mode Toggle** (`toolbar_theme_toggle_button`): Single icon button showing `Icons.light_mode_outlined` in Dark Mode (tooltip: *"Switch to light mode"*) and `Icons.dark_mode_outlined` in Light Mode (tooltip: *"Switch to dark mode"*). Remains enabled even in Set Mode so a musician can immediately adjust screen glare on stage.
  - **Preferences** (`toolbar_preferences_button`): Gear icon (`Icons.settings_outlined`) opening `/preferences`. Disabled in Set Mode (preserving stage lock) or available on all tabs when not in Set Mode.

### 3.2 Cleaner Songs Panel Header

With all 5 action buttons moved to the dedicated top application toolbar, simplify the Songs panel card header to:
- **Compact Library Bar:** Folder icon + current folder basename (with full path in a `Tooltip` on hover/long-press) + subtle song count chip (e.g., `24`). If no folder is selected, display a friendly *"No library selected"* prompt with a single **Choose folder** button right inside the empty state.
- **Polished Search Row:** Dense rounded search field (`borderRadius: 10`) paired with a visually distinct `aA` case-sensitivity toggle (`IconButton.filledTonal` when active, `IconButton` when inactive) so its active state is immediately legible.
- **Selection Contrast:** Use `colorScheme.secondaryContainer` for the selected song tile background and bold title weight so the currently open song stands out clearly in both Light and Dark modes.

### 3.3 Simplified Light & Dark Mode (Material 3 Cohesive Theme)

Replace the 4-theme matrix (`Green Light`, `Green Dark`, `Blue Light`, `Blue Dark`) with a single, refined **Light / Dark** theme pair built with proper Material 3 `ColorScheme.fromSeed`:

- **Seed Palette:** Calm, stage-friendly slate/indigo-blue seed (e.g., `Color(0xFF2563EB)` or `Color(0xFF3B82F6)`) with:
  - **Dark Mode (Default):** Deep low-glare charcoal surface (`#111418`), elevated cards (`#1A1F26`), crisp high-contrast lyrics text, and muted tonal accents suitable for dark stages.
  - **Light Mode:** Clean warm-neutral surface (`#F7F9FC`), pure white cards with subtle `outlineVariant` borders (`1 px`), and strong text contrast for daylight/rehearsal rooms.
- **Unified Component Styling:** Configure `ThemeData` cleanly (`useMaterial3: true`, `colorScheme`, `appBarTheme`, `cardTheme`, `tabBarTheme`, `inputDecorationTheme`, `filledButtonTheme`, `snackBarTheme`) so every screen—Main, Song, Gigs, Charts, Editor, Metadata, Backup & Restore, and Preferences—shares one coherent visual language instead of mixing Material 3 default purple with raw primary colors.
- **Persistence & Backwards Compatibility:**
  - Simplify `AppTheme` to `AppTheme.light` and `AppTheme.dark` (default: `AppTheme.dark`), and add `toggleLightDark()` on `AppThemeNotifier` (`appThemeProvider`).
  - In [preference_service.dart](../lib/src/features/preferences/data/preference_service.dart) and [data_transfer_l10n.dart](../lib/src/features/data_transfer/presentation/data_transfer_l10n.dart), transparently map legacy saved/imported strings (`'blueDark'`, `'greenDark'` → `AppTheme.dark`; `'blueLight'`, `'greenLight'` → `AppTheme.light`) so existing `bandmole.db` databases and older Release 6 `.zip` backups migrate with zero errors or lost preferences.

### 3.4 Simplified Preferences Screen (`PreferenceView`)

Redesign [preferences_view.dart](../lib/src/features/preferences/presentation/views/preferences_view.dart) to be scannable on a single screen without excessive scrolling:

1. **Centered Responsive Container:** Wrap content in `Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: 720)))` (matching `DataTransferView`'s visual framing).
2. **Three Clear Grouped Cards:**
   - **Appearance Card:**
     - Single clean `SwitchListTile` (`pref_dark_mode_switch`, *"Dark mode"*, subtitle *"Low-glare dark appearance for stage use"*)—or a compact `SegmentedButton` (`Light` | `Dark`)—kept 100% in sync with the top toolbar toggle button. Replaces the 4 giant stacked theme cards (~240 px saved!).
   - **Backup & Restore Card (Promoted Near Top):**
     - Immediately visible without scrolling on desktop and tablet: single clean tile (`pref_open_data_transfer`) opening `/data-transfer`.
   - **Metadata Lookup (MusicBrainz) Card:**
     - Groups the two switches (`Filename matching`, `Automatic lookup`), the two dropdowns (arranged side-by-side in a `Row` when width `>= 560 px`, stacked when narrow), and a compact **Clear cached lookups** button inside one neat card.

### 3.5 Song Performance View (`SongView`) & Empty-State Polish

1. **Cohesive Material 3 Control Rail (`_SongControlsRail`):**
   - Replace `ElevatedButton(backgroundColor: Theme.of(context).primaryColor)` with `FilledButton.tonal` (using `colorScheme.secondaryContainer` / `onSecondaryContainer`) and primary `FilledButton` (`colorScheme.primary` / `onPrimary`) for the central **Play / Stop** button so Play/Stop stands out immediately as the primary stage action.
   - House the controls inside a subtle rounded surface container (`colorScheme.surfaceContainerLow` + `1 px` `outlineVariant` border) with tiny, quiet uppercase section labels (`TEXT`, `KEY`, `SCROLL`, `SPEED`) so each row's purpose is immediately obvious without needing to hover tooltips.
2. **Responsive Performance Controls (Narrow Screens):**
   - On wide/tablet viewports (`>= 600 px` inside `SongView`), keep the right-side control rail (`156 px`) so vertical space for lyrics stays maximized.
   - On narrow viewports (`< 600 px`), dock a compact two-row bottom control bar (Row 1: Jump Start / **Play-Stop** / Jump End + Speed `-/+`; Row 2: Text Size `-/+` + Transpose `-/0/+`) so lyrics use **100% of the screen width** instead of losing `176 px` to a side rail.
3. **Polished Active-Set Banner:**
   - Give the gig-navigation banner (`Previous` | `Gig • Set • 1/8` | `Next`) rounded corners, subtle tonal background (`colorScheme.surfaceContainerHigh`), and clean spacing from the lyrics below.
4. **Helpful Empty States:**
   - Songs Panel (no folder chosen): folder icon + *"Choose a folder containing your ChordPro or text music files."* + `FilledButton.tonal` (**Choose song folder**).
   - Song Panel (no song selected): music note icon + concise guidance (*"Select a song from your library or open a gig setlist to begin."*).

### 3.6 Cross-Panel Polish & Cleanup

- **Uniform Panel Framing:** Apply consistent `12 px` outer spacing and subtle `Card` / rounded `surfaceContainerLow` containers across Songs, Song, Gigs, and Charts panels.
- **Gigs Selector Consistency:** Wrap the gig selector dropdown in [gigs_panel_view.dart](../lib/src/features/song_groups/presentation/views/gigs_panel_view.dart) with an outlined input container matching the app's `InputDecorationTheme`.
- **Remove Unused Legacy Widgets:** Deleted dead widgets `lib/src/core/widgets/tool_tip_raised_button_widget.dart` and `lib/src/core/widgets/tool_tip_rounded_text_widget.dart` (verified zero references across `lib/`, `test/`, and `integration_test/`).

---

## 4. Architecture, Localization & Compatibility Impact

- **Theme API & Persistence:**
  - `AppTheme`: simplified to `light` and `dark` (default `dark`).
  - `preference_service.dart`: maps legacy persisted strings (`blueLight`, `greenLight` → `light`; `blueDark`, `greenDark` → `dark`) on load; saves `'light'` or `'dark'` on write.
  - `AppThemeNotifier`: adds `toggleTheme()` and `isDarkMode` helper (or `appThemeModeProvider` exposing current `AppTheme`) so the toolbar button and `PreferenceView` stay reactively synchronized.
  - `DataTransferL10n`: formats `'light'`/`'dark'` and legacy `'blueLight'`/`'greenLight'`/`'blueDark'`/`'greenDark'` cleanly as localized *"Light"* / *"Dark"*.
- **Localization (`lib/l10n/app_en.arb` + fallback):**
  - Add keys for: `switchToLightMode`, `switchToDarkMode`, `themeLight`, `themeDark`, `prefDarkModeTitle`, `prefDarkModeSubtitle`, `moreActions`, `songCount`, `songControlsText`, `songControlsKey`, `songControlsScroll`, `songControlsSpeed`.
  - Keep song lyrics/content completely untouched by localization.
- **Keyboard & Accessibility:**
  - Preserve full keyboard tab traversal across the top toolbar, panels, and preferences, plus `Esc` dismissal in sub-views (`PreferenceView`, `DataTransferView`, `ChordProEditorView`, `MetadataReviewView`).
  - Retain the Windows root `ExcludeSemantics` guard in [app.dart](../lib/src/app.dart) (`R3-TD-06`).
- **Existing Tests to Update:**
  - `test/app_themes_provider_test.dart`, `test/widget_test.dart`, `test/src/features/song_loader/presentation/views/main_view_test.dart`, `test/src/features/song_groups/presentation/views/gigs_panel_view_test.dart`, `test/src/features/data_transfer/...`, and `integration_test/release_6_workflow_test.dart` (updating assertions that previously expected 4 theme cards or a permanently visible disabled `close_gig_set_button`).

---

## 5. Recommended Implementation Phases

1. **Phase 1 — Material 3 Light/Dark Theme & Simplified Preferences**
   - Upgrade `app_themes.dart` to `ColorScheme.fromSeed` Light/Dark themes with legacy persistence mapping (`blueDark`/`greenDark` → `dark`, `blueLight`/`greenLight` → `light`).
   - Add `toggleTheme()` to `AppThemeNotifier`.
   - Simplify `PreferenceView` into centered grouped cards (Appearance toggle, promoted Backup & Restore card, compact Metadata Lookup card).
2. **Phase 2 — Dedicated Top App Toolbar, Contextual `Close set`, & Clean Songs Panel**
   - Add the top `AppBar` toolbar in `MainView` with responsive overflow (`< 600 px`), Light/Dark toggle button, Preferences button, and Set-Mode-gated song/library actions.
   - Move `close_gig_set_button` into the top toolbar and render it **only when `setModeActive == true`**.
   - Simplify the Songs panel header (folder basename + tooltip + count badge + tonal `aA` search toggle + helpful empty state).
3. **Phase 3 — Song Performance View Polish, Cross-Panel Consistency & Cleanup**
   - Upgrade `_SongControlsRail` to Material 3 `ColorScheme` buttons with section labels and responsive bottom controls on narrow screens (`< 600 px`).
   - Polish active-set banner, empty states, and `GigsPanelView` dropdown styling.
   - Remove unused `tool_tip_raised_button_widget.dart` and `tool_tip_rounded_text_widget.dart`.
4. **Phase 4 — Verification & Documentation Sync**
   - Update affected unit/widget/integration tests, verify ≥ 80% branch coverage across all 10 areas, run Windows integration workflows, and update `README.md`, `CHANGELOG.md`, and `docs/architecture.md`.

---

## 6. Success Criteria

### User-Facing Acceptance Criteria

1. **Dedicated Top Toolbar:**
   - Given the user opens BandMole on desktop (`>= 600 px`), when viewing any tab (**Song**, **Gigs**, or **Charts**), then a dedicated top application toolbar sits above the workspace containing the app title, song/library actions, Light/Dark mode toggle, and Preferences—and those action icons no longer appear inside the Songs panel header.
   - Given the user opens BandMole on a narrow screen (`< 600 px`), when switching between **Songs**, **Song**, **Gigs**, and **Charts** tabs, then the top toolbar remains visible with the Light/Dark toggle and an overflow menu (`More`) providing access to folder selection, song authoring, metadata import, backup, and preferences without layout overflow.
2. **Contextual `Close set` Button:**
   - Given no gig set is currently open, when viewing the main screen on any viewport width, then the **Close set** button is **not** rendered anywhere on screen and no empty top strip is reserved for it.
   - Given the user opens a song from a gig (entering set mode), then the **Close set** button appears prominently in the top toolbar while the Songs library, panel tabs, and song-mutating toolbar buttons remain locked; tapping **Close set** immediately exits set mode, unlocks navigation, and hides the **Close set** button again.
3. **Simplified Light / Dark Mode & Toolbar Toggle:**
   - Given the user taps the Light/Dark mode button on the top toolbar (whether browsing normally or performing in set mode), then the entire application immediately switches between Light Mode and Dark Mode with cohesive Material 3 surfaces/controls (no default-purple color clash), and the choice persists across app restarts.
   - Given an existing user database or Release 6 `.zip` backup containing legacy theme values (`blueDark`, `greenDark`, `blueLight`, `greenLight`), when BandMole loads or imports it, then dark values map cleanly to Dark Mode and light values map cleanly to Light Mode without errors.
4. **Simplified Preferences Screen:**
   - Given the user opens Preferences, then the screen displays a single Light/Dark appearance toggle (synchronized with the toolbar button), **Backup & Restore** reachable without scrolling past a wall of theme cards, and cleanly grouped **Metadata Lookup** settings inside a width-constrained desktop layout (`maxWidth: 720`).
5. **Song Performance View & Responsive Polish:**
   - Given a song is open on a narrow screen (`< 600 px`), then lyrics span the full available width above a compact bottom control bar without clipping or RenderFlex overflow; on wide screens (`>= 600 px`), controls appear in a clearly grouped, high-contrast Material 3 side rail.
   - Given no song folder or no song is selected, then helpful, uncluttered empty states guide the user to their next action.

### Technical & Verification Gates

- [x] `dart analyze` / `flutter analyze --no-pub` passes with **0 issues**.
- [x] `flutter test --coverage --branch-coverage` passes with 0 failures (**209 / 209** tests, including updated unit & widget tests for Light/Dark toggle, legacy theme migration, contextual `Close set` visibility, responsive top toolbar, simplified `PreferenceView`, and narrow/wide `SongView` layouts).
- [x] `dart run tool/check_coverage.dart` passes with **≥ 80% branch coverage** across all 10 areas (`core` 85.5%, `song_loader` 80.1%, `lyrics_scroller` 87.9%, `preferences` 89.3%, `song_groups` 81.8%, `chordpro_editor` 86.3%, `song_charts` 87.7%, `metadata` 84.4%, `data_transfer` 87.9%, `navigation` 100.0%).
- [x] Windows desktop integration workflows verified with zero RenderFlex overflow warnings.
- [x] Keyboard-only navigation works across the new top toolbar, tabs, Preferences, and dialogs (`Tab` / `Enter` / `Space` / `Esc`), and Release 2 set-mode focus/pointer locking remains intact.
- [x] Dead widgets (`tool_tip_raised_button_widget.dart`, `tool_tip_rounded_text_widget.dart`) are removed and documentation (`README.md`, `CHANGELOG.md`, `docs/index.md`, `docs/architecture.md`) is updated to match the polished UI.
