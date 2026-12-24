# BandMole User Guide

> Complete illustrated guide to using BandMole on desktop, mobile, tablet, and Web.  
> For step-by-step QA test cases and release verification checklists, see the [Functional Test Plan](functional_test_plan.md).

---

## Table of Contents

1. [Getting Started & Interface Overview](#1-getting-started--interface-overview)
2. [Song Library & Folder Management](#2-song-library--folder-management)
3. [Song Performance View & Auto-Scrolling](#3-song-performance-view--auto-scrolling)
4. [Gigs, Sets & Stage Set Mode](#4-gigs-sets--stage-set-mode)
5. [ChordPro Editor & Plain-Text Conversion](#5-chordpro-editor--plain-text-conversion)
6. [Chord Charts (12 Instruments, Alternate Tunings, Extended Harmony & Polychords)](#6-chord-charts-12-instruments-alternate-tunings-extended-harmony--polychords)
7. [Metadata Import (MusicBrainz)](#7-metadata-import-musicbrainz)
8. [Find & Import ChordPro Files Online](#8-find--import-chordpro-files-online)
9. [Preferences & Appearance](#9-preferences--appearance)
10. [Backup & Restore (ZIP Import / Export)](#10-backup--restore-zip-import--export)
11. [Responsive Layouts & Platform Notes](#11-responsive-layouts--platform-notes)
12. [Keyboard Shortcuts Quick Reference](#12-keyboard-shortcuts-quick-reference)

---

## 1. Getting Started & Interface Overview

BandMole is an **offline-first** application—your song library, lyrics playback, gig setlists, ChordPro editor, chord charts, music theory studio, and ZIP backups all work with zero internet connection. Optional **Metadata Lookup** (MusicBrainz) and **Find Songs Online** (ChordPro Discovery) use the network respectfully and cache previous results locally so you can keep working offline.

### First Launch (No Library Selected)

When you open BandMole for the first time, the **Songs** panel displays an empty state prompting you to choose a folder containing your ChordPro or text music files:

![First launch with no song library selected](screenshots/empty_library.png)

### Top Application Toolbar

Across the top of the window is a dedicated application toolbar that stays accessible from any tab:

| Icon / Control | Name | What It Does | Availability |
| --- | --- | --- | --- |
| Folder icon | **Choose song library folder** | Opens your platform's folder picker to select or switch your song library root. | Disabled during active Set Mode |
| Document + plus | **New ChordPro song** | Opens the ChordPro Editor to author a brand-new `.chopro` song. | Requires an available library folder; disabled in Set Mode |
| Document + pencil | **Edit song / Convert text** | Opens the currently selected song in the ChordPro Editor (read-only until converted for `.txt`). | Requires an open song; disabled in Set Mode |
| Globe + magnifier | **Find songs online** | Opens `/discover` to search, preview, clean, and import free online ChordPro files into your song library. | Disabled during active Set Mode |
| Magnifier + lines | **Import metadata** | Opens MusicBrainz Metadata Import & Review for the currently selected ChordPro song. | Requires an open ChordPro song; disabled in Set Mode |
| **Close set** pill | **Close set** | Exits active gig Set Mode and unlocks library/tab browsing. | **Shown only while performing a gig set** |
| Sun / Moon icon | **Light / Dark mode toggle** | Switches instantly between crisp Light mode and low-glare Dark mode (persists across restarts). | Always enabled (including during Set Mode) |
| Gear icon | **Preferences** | Opens Appearance, Backup & Restore, and Metadata Lookup settings. | Disabled during active Set Mode |

> **Narrow screens (`< 600 px`):** Secondary toolbar actions (Choose folder, New song, Edit song, Import metadata, Backup & Restore, Preferences) collapse cleanly into the **`⋮` More actions** overflow menu, while the Light/Dark toggle and contextual **Close set** button remain directly accessible.

### Wide vs. Narrow Screen Layouts

- **Wide screens (`>= 960 px`, desktops & landscape tablets):** Your **Songs** panel stays docked on the left while the right pane switches between **Song**, **Gigs**, and **Charts**.
- **Narrow screens (`< 960 px`, phones & portrait tablets):** The app switches to four full-width tabs: **Songs**, **Song**, **Gigs**, and **Charts**.

![BandMole on a narrow 390x844 mobile viewport with 4 tabs and compact bottom song controls](screenshots/narrow_mobile_layout.png)

---

## 2. Song Library & Folder Management

### Supported File Types
BandMole scans your selected folder and all nested subfolders recursively for:
- **ChordPro files:** `.cho`, `.crd`, `.chopro`, `.chordpro`, `.pro`
- **Plain-text music/lyric files:** `.txt`

Extension matching is case-insensitive. Other files (such as PDFs or images) are ignored safely.

### Selecting, Browsing & Searching Songs

1. Click **Choose song library folder** (top toolbar folder icon or the button in the empty Songs panel).
2. Select the root directory containing your songs.
3. The panel header displays your folder's name (hover to view the full path) and a song-count badge (e.g., `5 songs`).
4. Click any subfolder row to expand or collapse it—BandMole remembers expanded folders and your last selected song across restarts.
5. Type in **Search songs and folders** to filter by file or folder name. Toggle the **`aA`** button beside the search bar for case-sensitive matching, or tap the clear (`×`) icon to reset.

![Wide desktop view showing Songs panel with subfolders, search, and open Song Performance View in Dark Mode](screenshots/song_performance_dark.png)

### Handling Missing or Disconnected Folders

If a previously chosen folder is moved, deleted, or on a disconnected USB/network drive when you reopen BandMole:
- BandMole **keeps your remembered path** instead of discarding it, marks the folder icon in red, displays *"The song library is unavailable. Choose it again."*, and provides an inline **Choose song library folder** button to recover immediately.
- If the original drive/folder comes back online later, reopening BandMole restores access automatically.

![Unavailable song library state with red folder indicator and inline folder recovery button](screenshots/unavailable_library.png)

---

## 3. Song Performance View & Auto-Scrolling

Clicking any song opens it in the **Song** tab with formatted lyrics, metadata badges (`Key`, `Capo`, `Artist`, `Tempo`, etc.), chord symbols aligned above lyrics, section headings (`Verse`, `Chorus`, `Bridge`), and any embedded `{define}` / `{chord}` fretboard diagrams.

### Control Rail (Wide) & Bottom Control Bar (Narrow)

- **TEXT (`T−` / `T+`):** Decreases or increases lyric font size (minimum `8`). Your chosen font size is saved as your default across sessions.
- **KEY (`−` / `Reset` / `+`):** Transposes ChordPro songs up or down by semitones.
  - Plain-text `.txt` songs keep transpose controls disabled and automatically reset transposition to `0`.
  - **Transposed Chord Diagrams:** Both `{define}` and inline `{chord}` diagrams transpose automatically alongside the lyrics and `{key}` badge—resolving musically playable shapes (preferring your saved favorites, including barre capsules) for the active instrument!
- **SCROLL (`|<` / `▶` or `■` / `>|`):**
  - **Go to start (`|<`):** Jumps smoothly to the top of the song (and stops active scrolling).
  - **Play / Stop (`▶` / `■`):** Toggles smooth, constant-speed vertical auto-scrolling. Touching or manually dragging the lyrics pauses auto-scrolling immediately so you never fight the screen.
  - **Go to end (`>|`):** Jumps to the bottom of the song.
- **SPEED (`«` / `»`):** Adjusts scroll speed from **`1`** (very slow) to **`99`** (very fast). If a song declares `{scroll_speed: N}`, BandMole applies it automatically when opened. Scroll speed controls automatically disable when the entire song already fits on one screen (and re-enable if you enlarge the text or shrink the window).

### Transposing & Tap-to-Inspect Chord Popovers

While scrolling is paused, **tap any chord symbol** above the lyrics (e.g., `F`, `C7`, `A#`) to inspect its fretboard diagram in a quick popover (preferring your saved favorite shape for your active instrument) and star/unstar it without leaving the song. Tap-to-inspect is disabled during active auto-scrolling to prevent accidental popups on stage.

![Transposed ChordPro song (+1 semitone: E to F) showing updated Key badge and transposed chord diagrams with barre capsules](screenshots/song_transposed_and_popover.png)

---

## 4. Gigs, Sets & Stage Set Mode

Open the **Gigs** tab to plan performances by grouping songs into gigs and ordered sets.

![Gigs and Sets planner showing gig metadata, multiple sets, reorder buttons, and add-to-set controls](screenshots/gigs_setlist.png)

### Managing Gigs & Sets

1. **Create a Gig (`+` button next to the gig dropdown):** Enter a unique **Gig Title** (uniqueness is case-insensitive with normalized whitespace), plus optional **Date**, **Start Time** (local wall-clock time), **Venue**, and **Notes**. Every new gig starts with at least one set.
2. **Edit or Delete a Gig:** Use the pencil icon to edit gig details, or the trash icon to delete (requires confirmation; deleting a gig **never** deletes song files from disk).
3. **Add & Manage Sets:** Click **+ Add Set** to add named sets (unique within the gig), rename sets, delete sets (a gig always retains at least one set), or reorder sets with the up/down arrows—set numbers update automatically.
4. **Add & Reorder Songs:**
   - Tap the **Add to Set** icon next to any song in the Songs panel, click **+ Add to Set: \<active song\>** inside a set card, or **drag and drop** a song from the Songs panel directly into a set (on Android/iOS, long-press before dragging so scrolling isn't interrupted).
   - A song can be assigned **at most once per gig** (duplicates are blocked with a clear message).
   - Reorder songs inside a set using the up/down arrows or drag-and-drop, or remove them with `×`.

### Broken Song Links & Manual Relinking

Gigs store songs by **relative path** inside your library root. If a song file is moved, renamed, or deleted outside BandMole:
- The gig remains fully editable and highlights the missing song in **red** with an explanatory warning icon (`!`) and its relative path.
- Click the **Relink** icon (chain-link button) to pick a replacement song from your library, or click `×` to remove the entry.
- Creating/saving a matching `.chopro` file in the ChordPro Editor automatically clears matching broken links!

![Gigs panel displaying a red broken song link with relink and remove buttons](screenshots/gig_broken_link.png)

### Stage Set Mode & Contextual Close Set

Tap any available song inside a gig set to enter **Set Mode**:
- A rounded **Set Navigation Banner** appears above the lyrics displaying the gig title, set number/title, and song position (e.g., `1 of 3`), along with **Previous** and **Next** buttons that step seamlessly across set boundaries (stopping cleanly at the first and last song without wrapping).
- **Stage Lock:** While Set Mode is active, the Songs library panel and panel tabs are locked (dimmed and non-interactive, including keyboard focus and swipes) to prevent accidental taps on stage.
- **Close set:** A highlighted **Close set** button appears in the top toolbar **only while Set Mode is active**. Click **Close set** to exit Set Mode and restore full library browsing. *(Note: The Light/Dark toggle stays usable even during Set Mode!)*

![Active Set Mode in Light Mode showing the gig banner, Previous/Next buttons, locked library panel, and contextual Close set toolbar button](screenshots/set_mode_light.png)

---

## 5. ChordPro Editor & Plain-Text Conversion

Open the **ChordPro Editor** from the top toolbar using **New ChordPro song** (create a new file) or **Edit song** (edit or convert the active song).

![ChordPro Editor showing the collapsible Chords/Directives Palette Dock, source editor, live formatted preview, and section outline](screenshots/chordpro_editor.png)

### Authoring, Live Preview & Outline

- **Chord & Directive Palettes:** Tap or drag any chord or ChordPro 6.101 directive chip into the source editor at your cursor position.
  - Tap **+ Custom chord** or **+ Custom directive** to add reusable global entries saved in BandMole's database (custom directives can be removed via their chip delete icon).
  - Dismiss the helper tip banner if desired; your dismissal is remembered across sessions.
- **Live Formatted Preview:** Updates as you type, honoring your active instrument's conditional ChordPro directives (`-guitar`, `-bass`, `-ukulele`/`-uke`, user-defined selectors such as `-vocal`/`-capo`, and negated `!` selectors), Left-handed diagram mode, isolated per-song `{new_song}` headers/choruses, `{titles}` alignment, explicit `{column_break}` wide columns, and safe local `{image}` assets inside your song library.
- **Organized Collapsible Palette Dock:** Toggle between the **Chords** tab (**In This Song**, cursor-aware enharmonic **Key Chords** for your active song's `{key}`, starred Song Charts **Favorites** for your active instrument, saved palette, `+ Custom`, and **Search chord...**) and the **Directives** tab (persisted **Recent** strip updated on tap or drag-and-drop, instant search by name/alias/description—e.g., typing `"box"` finds `comment_box`—preserved across tab switches, categorized ChordPro 6.101 tabs including *Metadata*, *Sections*, *Formatting*, *Chords & Diagrams*, *Styling & Layout*, *Delegated* ABC/LilyPond/SVG blocks, and *Custom*, plus syntax tooltips). Click the collapse chevron at the top-right of the dock to hide the palette completely (remembered across sessions and included in portable ZIP backups) while keeping keyboard shortcuts active.
- **Section & Multi-Song Outline:** Lists directives, structural sections (`Verse`, `Chorus`, `Bridge`, `Part`, `Tab`, `Grid`, `Textblock`, `ABC`, `LilyPond`, `SVG`), and jump chips for multi-song `{new_song}` files (skipping verbatim delegated notation interiors). Use the up/down arrows (keyboard-accessible, safely bounded within each song slice) or drag handles to reorder whole sections safely in the source text.
- **Integrated Chord Charts Picker:** Click the **grid icon** in the editor toolbar (or **Search chord...** in the Chords palette) to open Chord Charts in picker mode, search any chord for your active instrument, and click the **note icon** to insert an inline `[Chord]` or **`+`** to insert its `{define: ...}` directive directly into your song (preserving your file's line endings)!

![ChordPro Editor with integrated Chord Charts picker dialog searching F6add9 (F major sixth added ninth) with inline chord and define insert actions](screenshots/editor_charts_picker.png)

### Plain-Text `.txt` Read-Only Protection & Safe Conversion

When you open a plain-text `.txt` file in the editor:
- The source remains **read-only** with a clear banner: *"Plain-text source is read-only until you choose Convert to ChordPro."*
- Click **Convert to ChordPro** in the toolbar to open the interactive **Conversion Preview** dialog. BandMole conservatively detects:
  - **Metadata headers** at the top of the file (including Unicode first-line `Title - Artist` headings such as `I Feel The Earth Move - Carole King`, colon-less `Capo 2` / `Key of G`, plus `Title:`, `Artist:` / `By:`, `Key:`, `Capo:`, `Tempo:` / `BPM:`, `Time:`, `Tuning:`, etc.)
  - **Plain-text chord definitions** (such as `G: 320003`, `Am = x02210`, `Fmaj7 (xx3210)`, `C: 0003`, optional `Chords:` / `Chords Used:` headings, and high-fret shapes like `B: x24442` or `A: 577655` normalized automatically to `{define: ... base-fret N frets ...}`)
  - **Song sections** (`Intro`, `Verse`, `Pre-Chorus`, `Chorus` & smart `{chorus}` recall, `Bridge` / `Middle 8`, `Instrumental` / `Break` / `Solo` / `Interlude`, `Outro` / `Coda` / `Tag`—including inline chord progressions after `:` or spaced `-`)
  - **ASCII tablature blocks** (`e|---`…`E|---` or 4-string staves wrapped verbatim in `{start_of_tab}`…`{end_of_tab}`, while preserving tuning rows like `E A D G B E` above tabs)
  - **Structured chord grids** (`| G . D . | Em . C . |` wrapped in `{start_of_grid}`…`{end_of_grid}`), **bar-line and dash/slash progressions** (`| G | D | Em | C |`, `G - D - Em - C`), and **chords above lyrics** (flagging any ambiguous single-word lines like `A` or `Am` rather than guessing)
- Toggle any detected category chip on or off while inspecting the live diff-highlighted **Original** vs **Converted ChordPro** preview (inserted directives and converted chord lines are highlighted, and clickable ambiguous-line chips scroll straight to each flagged line), then click **Apply Conversion** (or **Cancel** to stay in read-only mode).
- Saving writes a **separate `.chopro` file** alongside your original `.txt` file, leaving the original `.txt` completely untouched!

![Plain-text song open in read-only mode inside ChordPro Editor with Convert to ChordPro action](screenshots/editor_plain_text_convert.png)

![Convert to ChordPro preview dialog showing toggleable metadata, chord definition, section, and tablature chips with diff-highlighted Original vs Converted ChordPro output](screenshots/conversion_preview_dialog.png)

### Saving, Overwrite Confirmation & Unsaved Changes

- Press **`Ctrl+S`** (or click **Save**) to save. If a `.chopro` file with the same name already exists when creating/converting, BandMole asks for explicit **Overwrite confirmation** before replacing it.
- Press **`Esc`** (or the Back arrow) to exit. If you have unsaved edits, BandMole prompts **Save**, **Discard**, or **Cancel** (returning focus to your edits).

### Checking & Repairing Cross-Platform Characters

Song files imported from older editors or word processors can contain UTF-16LE/UTF-16BE encodings, invalid Windows-1252 bytes, unrecoverable `U+FFFD` replacement symbols, invisible zero-width characters, full-width brackets/braces (`［］｛｝：`), smart quotes, typographic dashes, Unicode `♯`/`♭` inside ChordPro chords or `{key}`/`{define}`/`{chord}` directives, or mixed / classic-Mac (`\r`) line endings that break rendering across devices.

- **Automatic Notice in Performance View:** When an open song (outside Set Mode) has malformed encoding or blocking/syntax-breaking characters, BandMole shows an **Inspect & Fix Characters** banner above the song without altering your file. Clicking it opens the song in the editor with the inspection dialog ready.
- **On-Demand Check in the Editor:** Click the **Check characters** icon in the editor toolbar (or `More actions` → **Check characters** on narrow screens) to inspect the current buffer.
- **Guided Confirmation:** Issues are grouped by category (*Encoding & Corrupt Bytes*, *Syntax-Breaking & Invisible Characters*, *Typography & Font Portability*, *Line Endings*) with per-category toggle checkboxes, exact line/column locations, code points, highlighted visible markers (such as `[ZWSP]`, `[NBSP]`, `[CR]`, and `[U+0007]`), a **Jump to line** icon to focus that line in the editor, and inline custom replacement inputs for unrecoverable `U+FFFD` / unmapped bytes. Toggle individual checkboxes or categories, use **Select all safe fixes** or **Clear selection**, then click **Apply selected** (updating the editor buffer so you can review and save) or **Cancel** (leaving your text untouched). Unchecked mixed/legacy line endings stay preserved on save. For plain-text `.txt` files, applying character fixes lets you either **Save** the repaired `.txt` file directly without converting, or click **Convert to ChordPro** afterwards to save a separate `.chopro` file.

![Character Compatibility Check dialog highlighting full-width delimiters, zero-width space markers, Unicode sharp accidentals, and smart quotes with per-category toggles](screenshots/character_compatibility_dialog.png)

---

## 6. Chord Charts (12 Instruments, Alternate Tunings, Extended Harmony & Polychords)

Open the **Charts** tab (or press the grid icon inside the ChordPro Editor) to search diagrams, voicings, and fingerings across **12 instruments** and **33+ tunings**.

![Chord Charts showing Theory Studio tabs, Guitar Standard tuning, G7 (G dominant seventh) Built-in and Generated voicings, Inversion filters, and Shorthand Help](screenshots/chord_charts.png)

### Searching, Filtering & Mirroring

1. **Select Instrument & Tuning:** Tap the grouped, searchable **Instrument Selector** button to choose from **12 instruments** (**Guitar 6- & 7-string**, **Bass Guitar 4- & 5-string**, **Ukulele & Baritone Ukulele**, **Mandolin**, **Banjo 5-string & 4-string Tenor**, **Cavaquinho / Cavaco**, **Irish Bouzouki**, and **Piano / Keyboard**)—or press **`Alt+1`**, **`Alt+2`**, **`Alt+3`** on desktop for Guitar, Bass Guitar, or Ukulele. On fretted instruments, pick any of **33 built-in alternate tunings** (e.g., Drop D, DADGAD, Open G, Low-G, Cross-A, Sawmill) in the **Tuning** dropdown right beside it, or click the tune icon to create, edit, or delete your own **4–7 string Custom Tunings**. Songs containing `{meta: tuning ...}` also surface a one-tap **Switch Charts** suggestion banner in performance view. Your active instrument and per-instrument tunings are remembered across sessions.
2. **Searchable Chord Dropdown, Full Musical Names & Shorthand Help:**
   - Type into the search box—or click its dropdown arrow—to browse over **950 chord combinations** plus dynamic slash inversions and polychords. Match by **symbol** (`F6add9`, `G7b5`, `D9b5`, `Bm7b5`, `C/E`, `D|C`), **shorthand alias** (`C°`, `Co7`, `Bø`, `Bø7`, `F6ad9`, `G7-5`, `C7+5`), or **full English name** (`"diminished fifth"`, `"sixth added ninth"`, `"half-diminished"`), and navigate with **`ArrowDown`**, **`ArrowUp`**, **`Enter`**, and **`Esc`**.
   - Every chart card, dropdown row, and performance chord popover displays the chord's **full musical name** (for example, `F6add9` → *"F major sixth added ninth"*, `Cb5` → *"C major diminished fifth (flat five)"*, `C/E` → *"C major — 1st inversion (E bass)"*, `D|C` → *"D major over C major (polychord)"*).
   - Click the **`?`** (**Chord Notation Help**) button beside the search bar (or the **Chord notation help** chip in the ChordPro Editor) to open a searchable, 8-category shorthand reference table with one-tap **Copy** and **Try** (or **Insert** in the editor) actions.
3. **Inversion Filtering & Polychords:**
   - When searching a standard chord (like `C` or `G7`), an **Inversion** bar appears below the filters (`All`, `Root`, `1st`, `2nd`, and `3rd` for 7th/6th chords) so you can inspect voicings with a specific chord tone in the bass.
   - Enter pipe notation (`Upper|Lower`, e.g., `D|C`, `F#m|G`, `Eb|C7`) to generate stacked **Polychord** voicings on both Keyboard and Fretted instruments with explicit **Upper** and **Lower** chord tone labels.
4. **Filter Aspects:** View **All** details together or isolate **Diagrams**, **Voicings** (exact notes & intervals), or **Fingerings** (frets, fingers, barre frets, and fret span).
5. **Built-in & Generated Ranking:** Cards display whether each voicing is **Built-in** or dynamically **Generated**, plus **Difficulty** (`Easy`, `Intermediate`, `Advanced`) and a **Match %** confidence score.
6. **Left-Handed Mode:** Toggle **Left-handed** to mirror fretboard diagrams horizontally across **Charts**, **ChordPro Editor Preview**, and **Song Performance View** (persisted across restarts).
7. **Favorites & Copy `{define}`:**
   - Click the **Star** icon on any card to save it as a favorite (persisted per instrument, tuning, and chord name).
   - Toggle **Favorites** to browse your saved charts (non-standard tunings display a tuning badge on the card), switch on **All instruments** to browse favorites across all 12 instruments together, or tap **All voicings** on a favorite card to jump back to all search shapes for that chord.
   - Click the **Copy** icon on any card to copy a ready-to-paste ChordPro `{define: ...}` directive (using `frets` for fretted instruments or `keys` for Piano) to your clipboard.

![Ukulele Chord Charts in Left-handed mode showing mirrored A-E-C-G string order and G7 open and barre chord shapes](screenshots/charts_ukulele_lefthanded.png)

### Music Theory Studio: Scales & Modes, Circle of Fifths & Guitar Licks

Outside the ChordPro Editor's inline chord picker, the top of **Charts** includes a 4-mode switcher (**Chords** | **Scales & Modes** | **Circle of Fifths** | **Licks**):

1. **Scales & Modes:**
   - Pick any root (`C`..`B`, with a **Flats (♭)** enharmonic toggle) and browse **32 scales** across **Diatonic & Core**, **Modes** (all 7 Major modes plus Harmonic/Melodic Minor modes), and **Synthetic & World** families via family filter chips or search.
   - Toggle **Parallel vs. Relative** comparison to view the parent key signature, characteristic interval badges (such as `#4` for Lydian or `6` for Dorian), and mood/genre guidance.
   - Switch between **Notes** and **Degrees** (`1 b3 4 b5 5 b7`), filter fretted instruments by **Full Neck (`0–15`)** or **Box 1–5** (honoring your active instrument, alternate/custom tuning, 5-string banjo short drone capo, and **Left-handed** mirroring) or view the Piano keyboard scale strip, and tap any triad or **7th chord** in the **Diatonic Chords Bar** to jump straight to its diagram in **Chords**.

![Scales and Modes studio showing C Major (Ionian) with Parallel/Relative comparison, Notes/Degrees toggle, Position Box filters, and full-neck horizontal fretboard](screenshots/scales_modes.png)

2. **Circle of Fifths & Key Signatures:**
   - Tap any sector on the outer **Major** or inner **Relative Minor** wheel—or use the keyboard-accessible ring and sector chips—to inspect the pure vector treble key signature staff, exact sharps/flats, closely related modulation keys (Dominant, Subdominant, Relative, Parallel), common chord progressions, and all **7 clickable diatonic chords** (jumping directly to **Chords**).
   - On enharmonic sectors (**B/Cb**, **F#/Gb**, **Db/C#**), click the **Switch to …** chip to flip between sharp and flat key signatures (for example, `F# Major` 6 sharps ↔ `Gb Major` 6 flats).
   - When a song with `{key}` is open in performance view, click **Sync with Open Song** to jump straight to its active key and enharmonic spelling (including current transposition!).

![Interactive Circle of Fifths showing D Major with 2 sharps on the vector treble clef staff, diatonic chords, closely related keys, and common progressions](screenshots/circle_of_fifths.png)

3. **Guitar Licks Library:**
   - Browse **42 curated offline licks** across **Rock**, **Blues**, **Jazz**, **Country**, **Funk**, **Acoustic/Folk**, and **Metal/Hard Rock** with technique markers (`h`, `p`, `b`, `r`, `/`, `\`, `~`), filtering by style, difficulty, search keyword, or **Favorites**. Click **`?`** (**TAB symbols & technique help**, also inside **Add/Edit Custom Lick**) anytime for detailed explanations and examples of what characters after fret numbers mean (e.g., `15p`, `7/`, `8r`, `5h`, `7b`, `9\`, `5~`, open `0`, and `+` simultaneous double-stops).
   - Step key transposition **`-6` to `+6` semitones** to shift frets into playable neck positions, tap **View scale** to open the lick's underlying scale in **Scales & Modes**, click **Copy** to export a ready-to-paste ChordPro `{start_of_tab}` block, or click **Add custom lick** to create, edit, favorite, delete, and back up your own licks (persisted in `bandmole.db` v5 and portable `.zip` archive v5).

![Guitar Licks library showing style and difficulty filters, key transposition controls, TAB symbols help, ASCII tablature, and View scale link](screenshots/guitar_licks.png)

---

## 7. Metadata Import (MusicBrainz)

Open **Import Metadata** from the top toolbar (when a ChordPro song is open) or from inside the **ChordPro Editor** to look up `title`, `artist`, `album`, `year`, `duration`, `composer`, and `lyricist` from MusicBrainz.

![Metadata Import and Review view showing MusicBrainz search, 98% match card, release dropdown, attribution, and Fill missing field controls](screenshots/metadata_review.png)

### Reviewing & Applying Metadata Safely

1. **Search Query:** BandMole can pre-fill Song Title and Artist from the filename (controlled in Preferences, or on demand via **Fill from filename**). Edit the query fields if needed and click **Search MusicBrainz** (or **Refresh** to bypass the local cache).
2. **Select Match & Release:** Pick the matching recording from **Matches**, and if multiple releases exist, choose the desired album/year in the **Release** dropdown. Switching releases updates only `Album` and `Year`—your manual edits on other fields are preserved!
3. **Mandatory Review & Overwrite Protection:**
   - Nothing is ever written automatically.
   - By default (**Missing fields only**), only currently missing directives are checked (`Fill missing` badge). Existing directives in your song remain unchecked and protected unless you explicitly toggle **Allow overwriting existing fields** or check an individual field.
   - Multiple composers or lyricists can be edited as comma-separated lists and are written cleanly as repeated `{composer: ...}` / `{lyricist: ...}` directives while preserving comments, unknown directives, UTF-8 BOM, and line endings.
   - Scroll down the right pane to inspect the **ChordPro directives to write** live preview before applying.
4. **Offline Caching & Attribution:** MusicBrainz attribution is shown whenever MusicBrainz results are used. Previous lookups and work credits are cached locally in SQLite so searching offline returns cached results (marked with a **Cached** badge), and manual editing remains available even with no internet connection.
5. **Apply or Cancel:** Click **Apply Selected Metadata** to write changes and reload the song, or **Cancel** (or `Esc`) to leave your song completely untouched.

---

## 8. Find & Import ChordPro Files Online

Open **Find songs online** (globe-search icon in the top toolbar or `More actions` → **Find songs online** on narrow screens; disabled during Set Mode) to browse free ChordPro songbooks and import songs safely into your library.

![Find ChordPro Songs Online view showing OzBCoz search results for Abracadabra, live Formatted preview, portability cleanup toggle, and safe destination folder controls](screenshots/song_discovery.png)

### Searching Curated & Custom Sources

1. **Filters:** Enter a **Song title / keyword**, optional **Artist**, **Instrument** (`Any`, `Guitar`, `Ukulele`, `Baritone Ukulele`, `Bass`, etc.), and **Source** (`All Sources`, `OzBCoz`, `Public Domain / GitHub`, or custom sources added in Preferences), then click **Search** (or **Refresh** to bypass the 24-hour local cache).
2. **Import Direct URL:** Click **Import URL** in the toolbar to paste any direct `.pro`, `.cho`, `.chopro`, or `.chordpro` file link and preview it immediately.
3. **Offline Fallback:** Catalog indexes are cached locally in `bandmole.db` v5 (Web: `localStorage`) for 24 hours. If you are offline, cached catalogs remain browsable with a clear status notice without blocking any core app workflow. On Web, if a third-party server blocks browser CORS requests, BandMole surfaces an actionable message with the direct link.

### Previewing, Cleaning & Importing into a Subfolder

1. **Formatted vs. Raw Preview:** Select any candidate from the results list (side-by-side split pane on wide screens `>= 960 px`, or full-screen preview with **Back to results** on narrow screens `< 960 px`) and toggle between **Formatted** (`SongTextRenderer`) and **Raw Source** views, with source attribution, license info, and a **Copy URL** button.
2. **Automatic Portability Hygiene:** BandMole runs the Phase 1 character compatibility scanner automatically on downloaded files; if smart quotes, full-width delimiters, invisible characters, or mixed line endings are detected, leave **Clean portability issues on import** checked to fix them cleanly before writing.
3. **Safe Destination & Overwrite Guard:** Choose `(Library root)`, any existing subfolder, or **+ Create new subfolder...**, adjust the sanitized filename if desired, and click **Import to Library**. Path traversal and unsafe filenames are blocked automatically, existing targets open an **Overwrite / Rename / Cancel** dialog, and after importing you can click **Open Song** or **Open in Editor** while your Songs panel and gig broken links refresh automatically.

---

## 9. Preferences & Appearance

Open **Preferences** from the gear icon in the top toolbar (or `More actions` → **Preferences** on narrow screens).

![Preferences screen showing Appearance Dark mode switch, Backup & Restore card, Metadata Lookup preferences, and Online Song Discovery sources](screenshots/preferences.png)

### Available Settings

- **Appearance — Dark mode:** Switches between Light and Dark mode (stays synchronized with the top toolbar sun/moon toggle).
- **Backup & Restore (Import / Export):** Click **Import or Export Data** to launch the portable `.zip` Backup & Restore screen.
- **Online Song Discovery:** Add custom **GitHub (`owner/repo`)** or **JSON catalog manifest URL** sources, remove custom sources, or click **Clear discovery cache** to drop cached online song indexes.
- **Metadata Lookup (MusicBrainz):**
  - **Use filename to pre-fill search** — automatically parses `Artist - Title` filenames when opening Metadata Import.
  - **Look up automatically when opening** — runs a search immediately upon opening the review screen.
  - **Multiple releases** — choose **Ask me**, **Earliest release**, or **Best official match**.
  - **When no confident match is found** — choose **Allow manual editing** or **Show message only**.
  - **Clear cache** — removes all cached MusicBrainz search and work-credits entries from local storage.

---

## 10. Backup & Restore (ZIP Import / Export)

BandMole packages full or selective backups into portable `.zip` archives (schema v5, automatically migrating older v1–v4 archives) so you can back up your library or transfer gigs, favorites, custom tunings, custom guitar licks, custom directives, custom online discovery sources, custom editor chords, portable settings, and songs between devices. Machine-local folder paths are excluded automatically for cross-device safety.

### Exporting a Backup

1. Open **Preferences → Import or Export Data** (or `More actions → Backup & Restore` on narrow screens).
2. On the **Export** tab, use **Select all** / **Clear all**, or expand any category (**Gigs & Sets**, **Favorite Chord Charts**, **Custom Tunings**, **Custom Guitar Licks**, **Custom Directives**, **Online Discovery Sources**, **Settings & Preferences**, **Song Files**) to choose individual items.
3. Click **Export to ZIP** and pick a save destination (default filename is UTC-dated, e.g., `bandmole_backup_2026-12-16.zip`; on Web, the browser downloads the `.zip` directly).

![Backup & Restore Export tab showing all 8 category selection checkboxes and Export to ZIP button](screenshots/data_transfer.png)

### Importing a Backup & Conflict Resolution

1. Switch to the **Import** tab and click **Choose ZIP Archive**.
2. BandMole validates the ZIP integrity, `manifest.json` schema version (automatically migrating older v1–v4 archives), JSON structure (including custom tuning instrument/MIDI bounds, custom lick tempo/TAB event bounds, and custom discovery source URL/GitHub repo specs), and relative song paths (blocking unsafe traversal/absolute paths) before allowing import. Any missing song links referenced by imported gigs are surfaced in a non-fatal **Archive warnings** card.
3. Choose the categories or individual items to import and click **Import Selected**.
4. **Smart Conflict Protection:**
   - Byte-identical local songs, identical custom directives, identical custom tunings, identical custom guitar licks, and identical favorite charts are **reused silently** without unnecessary prompts.
   - Whenever an imported gig, directive, custom tuning, custom lick, favorite, setting, or song differs from local data, BandMole opens the **Overwrite existing item?** dialog with five choices: **Overwrite**, **Skip**, **Overwrite All**, **Skip All**, or **Cancel**.
5. **Atomic Commit & Rollback:** Database updates and staged song file writes commit together atomically. If you click **Cancel** (or any write fails), **all** database and file changes are rolled back cleanly so your library is never left half-imported.
6. After a successful import, the Songs library, Gigs, broken links, active song, custom licks, theme, and settings refresh automatically.

![Backup & Restore Import tab with Overwrite existing item conflict dialog showing Cancel, Skip All, Overwrite All, Skip, and Overwrite actions](screenshots/data_transfer_import_conflict.png)

---

## 11. Responsive Layouts & Platform Notes

| Platform | Folder Access & Persistence Notes |
| --- | --- |
| **Windows 10+** | Native folder & file pickers (`file_picker` v13) with automatic validation/recovery for moved or disconnected folders. Minimum window size `360×480`. |
| **Android 10+** | Uses a persisted **Storage Access Framework (SAF)** tree grant so your chosen shared-storage folder stays readable/writable across restarts. Long-press to drag-reorder songs and sets cleanly without interrupting scrolling. |
| **Linux** | Uses native **XDG Desktop Portal** dialogs (falling back cleanly to `zenity` or `kdialog` if no portal service is running). Preserves case-sensitive filenames. |
| **Web** | **Chrome / Edge:** Uses the File System Access API (`showDirectoryPicker`) with direct folder read/write and IndexedDB handle persistence for one-click reconnect after page reload. **Firefox / Safari:** Uses `<input webkitdirectory>` in session-only mode (indicated by an `i` info icon beside the song count badge—use **Backup & Restore → Export to ZIP** to save edits to disk). Gigs and settings persist in browser `localStorage`. |
| **macOS & iOS** | Uses native security-scoped folder bookmarks (`AppleBookmarkLibrary`) to restore sandboxed folder access across restarts; supports `Cmd+F` in Charts and Metadata views. |

---

## 12. Keyboard Shortcuts Quick Reference

| Context | Shortcut | Action |
| --- | --- | --- |
| **App-wide (Desktop / Web)** | `Tab` / `Shift+Tab`, `Enter` / `Space` | Full keyboard navigation across toolbar, tabs, lists, dialogs, and controls |
| **ChordPro Editor** | `Ctrl+S` (Windows/Linux) / `Cmd+S` (macOS) | Save current song |
| **ChordPro Editor** | `Esc` | Close editor (prompts if unsaved changes exist) |
| **Chord Charts & Theory Studio** | `Ctrl+F` / `Cmd+F` | Focus the active search box (Chords, Scales & Modes, or Guitar Licks) |
| **Chord Charts** | `ArrowDown` / `ArrowUp` / `Enter` | Navigate & select from the searchable chord dropdown (auto-scrolling highlighted items) |
| **Chord Charts** | `Esc` | Close open chord dropdown, or clear chord search |
| **Chord Charts** | `Alt+1` / `Alt+2` / `Alt+3` | Switch active instrument (Guitar / Bass Guitar / Ukulele) |
| **Metadata Review** | `Ctrl+F` / `Cmd+F` | Focus search query |
| **Metadata Review** | `Esc` | Cancel & close review (without saving) |
| **Preferences / Backup & Restore** | `Esc` | Close screen (blocked while an export/import is actively running) |

---

For end-to-end manual QA test cases corresponding to every section in this guide, see the [Functional Test Plan](functional_test_plan.md).
