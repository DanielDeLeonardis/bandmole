# BandMole Functional Test Plan

> Comprehensive manual QA test cases covering every user-facing feature, dialog, keyboard shortcut, responsive layout, and edge case in BandMole.  
> For visual walkthroughs and UI screenshots referenced by each section, see the [User Guide](user_guide.md). For automated test suites, coverage gates, and CI/hardware release sign-off, see [Testing & Release Sign-Off](testing_and_signoff.md).

---

## 1. Song Library & Folder Management

- [ ] **First launch:** Empty panel shows *"Choose a folder containing your ChordPro or text music files."* and the **Choose song library folder** button.
- [ ] **Recursive scan:** Choose a folder containing nested subfolders with `.chopro`, `.txt`, and non-song files (e.g., `.pdf`); confirm only supported music files (`.cho`, `.crd`, `.chopro`, `.chordpro`, `.pro`, `.txt`) appear, sorted cleanly, with accurate song count.
- [ ] **Cancel folder picker:** Open the folder picker and press **Cancel**; confirm the existing library and selected song remain unchanged.
- [ ] **Search & `aA` toggle:** Filter by partial filename/folder name, verify case-insensitive match by default, enable **`aA`** to verify case-sensitive filtering, then clear search with `×`.
- [ ] **Restart persistence:** Expand a subfolder, select a song, close and reopen BandMole; verify folder path, expanded state, and selected song restore.
- [ ] **Unavailable root recovery:** Rename or temporarily move the selected library folder, relaunch BandMole, verify the unavailable-root banner and red folder indicator appear (zero crashes) while keeping the remembered path, then choose a valid folder to recover.

---

## 2. Song Performance View & Auto-Scrolling

- [ ] **ChordPro vs. plain text:** Open a `.chopro` song (transpose buttons enabled, metadata chips and chords formatted) and then a `.txt` song (transpose resets to `0` and buttons disable; raw lyrics preserved).
- [ ] **Auto-scroll lifecycle:** Tap **Play**, verify smooth downward scrolling; drag the lyrics manually and confirm scrolling pauses immediately; tap **Play** again and let it reach the bottom (auto-stops); tap **Go to start** and **Go to end** and verify boundary buttons disable at top/bottom.
- [ ] **Short song guard:** Open a 3-line song that fits on one screen; confirm scroll speed controls disable automatically; increase font size until scrolling is needed and verify they re-enable.
- [ ] **Default font size & `{scroll_speed}`:** Adjust font size and restart BandMole to confirm it persists; open a `.chopro` song declaring `{scroll_speed: 8}` and confirm speed updates automatically.
- [ ] **Transposition & chord diagrams:** Transpose a song with `{key}` and `{define}` diagrams up `+1` / `+2` semitones; confirm lyric chords, `{key}` chip, and diagram cards all update (including barre capsules on chords like `F` or `A#`), then press **Reset** to return to the original key.
- [ ] **Tap-to-inspect chord popover:** With scrolling paused, tap a chord above a lyric line; verify the chord diagram popover opens and lets you toggle favorite; verify tapping chords during active auto-scrolling does not open popovers.

---

## 3. Gigs, Sets & Stage Set Mode

- [ ] **Unique titles:** Create gig `"Friday Live"`, then try creating `"  friday   live "` → confirm duplicate error rejects it. Perform the same check for duplicate set titles inside one gig.
- [ ] **Duplicate song guard:** Add Song A to Set 1, then attempt adding Song A to Set 1 or Set 2 of the same gig → confirm duplicate-song warning appears.
- [ ] **Reordering & numbering:** Add two sets and three songs; reorder sets and songs via arrows and drag-and-drop (long-press drag on mobile); verify set numbers auto-update and order persists after restart.
- [ ] **Broken-link handling:** Delete or move an assigned song on disk, reopen BandMole, verify the song is highlighted in red with its relative path, then click **Relink** to point it at another song (or remove it with `×`).
- [ ] **Set Mode lock & navigation:** Open the first song of Set 1 from a 2-set gig; verify Songs panel and panel tabs are locked (including keyboard focus and swipes) and **Close set** appears in the top toolbar; tap **Next** across the Set 1 → Set 2 boundary and **Previous** back; toggle Light/Dark mode while in Set Mode; click **Close set** and verify tabs/library unlock and **Close set** disappears.
- [ ] **Delete gig safety:** Delete a gig (test **Cancel** first, then **Confirm**); verify the gig disappears while all song files remain untouched on disk.

---

## 4. ChordPro Editor & Plain-Text Conversion

- [ ] **New song & save:** Create a new song, enter a filename, insert `{title}`, `{key}`, `{scroll_speed: 8}`, `{start_of_verse}`…`{end_of_verse}`, and chords; verify Live Preview and Outline update live; press `Ctrl+S` (`Cmd+S` on macOS) and verify the new `.chopro` appears in the Songs panel and opens with scroll speed `8`.
- [ ] **Custom chord & directive persistence:** Add a custom chord (e.g., `Cmaj9`) in the **Chords** tab and a global custom directive (e.g., `x_stage_cue`) in the **Directives** tab, verify it appears immediately in **Recent** and **Custom**, restart BandMole, reopen Editor, and verify both persist (and test deleting a global custom directive).
- [ ] **Phase 2 Palette Dock & ChordPro 6.101 directives:** Open a multi-song `{new_song}` file (e.g., Song 1 with `{key: G}` and Song 2 with `{key: F#}` or `{key: Gb}`); verify **In This Song**, cursor-aware enharmonic **Key Chords** (`F#` → `E#dim`, `Gb` → `Cb`), and starred Song Charts **Favorites** strips appear on the **Chords** tab; switch to **Directives**, filter by `"box"`, switch back to **Chords** and return to confirm the filter stays preserved; insert `{comment_box: }` by tap or drag-and-drop and verify **Recent** updates; collapse/expand the palette dock and confirm collapse persists across reopen while `Ctrl+S` stays active; verify outline jump chips and that section move controls stay scoped within each song; preview isolated per-song headers/choruses, `{titles: center}`, custom-labeled `{start_of_grid}` styling, explicit `{column_break}` wide columns, conditional `%{key|in %{.}|unknown}`, inline `<b>`/`<i>`/`<span color="red">` markup with `&amp;` entities, `{highlight}`, local `{image}` loading (rejecting `../` traversal), `{diagrams: right}`, generic conditional selectors (`-vocal`, `-vocal!`), and delegated `{start_of_abc}` / `{start_of_ly}` / `{start_of_svg}` blocks.
- [ ] **Outline reordering:** Reorder Verse 1 below Chorus using the outline move buttons; confirm both the source text and preview reflect Chorus before Verse 1.
- [ ] **Insert inline `[Chord]` or `{define}` from Charts picker:** Click the Charts grid icon (or **Search chord...**), search `Cm7` on Ukulele, test inserting inline **`[Cm7]`** (note icon) and **`{define: Cm7 ...}`** (`+` icon), and confirm both render in the preview while preserving CRLF/LF line endings.
- [ ] **Smart plain-text conversion & preview dialog (Phase 3):** Open a `.txt` song starting with a `Title - Artist` first line (e.g., `I Feel The Earth Move - Carole King`), colon-less preamble (`Capo 2nd fret`, `Key of F♯m`), a `Chords Used:` header above chord definitions (`G: 320003`, `B: x24442`, `A: 577655`), sections (`Intro: G - D - Em - C`, `Pre-Chorus:`, `[Chorus]`, `(Chorus)` recall, `Bridge - Am F C G`, `Solo: | G . D . |`, `Outro:`), an `E A D G B E` tuning row above an ASCII guitar tab block (`e|---`…`E|---`), and an ambiguous line (`A lonely road`); verify typing is blocked until **Convert to ChordPro** is clicked, test toggling category chips in `ConversionPreviewDialog` while watching the diff-highlighted Before/After preview update, tap an ambiguous-line jump chip to scroll straight to the flagged line, click **Cancel** (stays read-only), then re-open, click **Apply Conversion**, and save—confirming a separate `.chopro` file is created with `{title}`, `{artist}`, normalized `{define}` `base-fret`, `{start_of_tab}`, `{start_of_grid}`, `{start_of_part}`, `{chorus}`, preserved `E A D G B E`, and untouched original `.txt`. Re-convert and save again to confirm the **Overwrite** confirmation dialog appears.
- [ ] **Gig broken-link sync on save:** Save a `.chopro` file matching a missing gig song path and confirm the broken link clears automatically in the Gigs panel.
- [ ] **Cross-platform character compatibility check & guided repair:** Open songs containing UTF-16LE/BE BOM bytes, invalid Windows-1252 bytes (e.g., raw `0x92`), literal `U+FFFD`, full-width delimiters (`［G］`), invisible characters (`U+200B`), smart quotes, or mixed/`\r` line endings; verify the **Inspect & Fix Characters** banner appears in `MainView` (outside Set Mode) without modifying the file, click it to open `CharacterCompatibilityDialog`, test visible markers (`[ZWSP]`, `[CR]`), per-category toggles, **Jump to line**, custom `U+FFFD` replacement text, and **Cancel**/**Discard** (zero errors, file untouched); then re-open via **Check characters** (wide toolbar & narrow overflow menu) and verify on a `.txt` file that you can **Save** the repaired `.txt` directly (preserving unchecked mixed line endings if left unselected) OR click **Convert to ChordPro** afterwards to save a separate `.chopro`.
- [ ] **Unsaved-change guard:** Edit a song without saving, press `Esc`, click **Cancel** (stays in editor), press `Esc` again and click **Discard** (returns to MainView without modifying the file).

---

## 5. Chord Charts (12 Instruments, Alternate & Custom Tunings, Piano Keyboard)

- [ ] **Grouped 12-instrument picker & alternate tunings:** Open the **Instrument Selector** dialog, filter by name, and search `G`, `Cm7`, `D/F#`, `F#m7`, `Bm7b5`, `Cdim7` across Guitar (6- & 7-string), Bass (4- & 5-string), Ukulele (High-G / Low-G / D-Tuning), Baritone Ukulele, Mandolin, Banjo (5-string with 5th-string drone peg offset & 4-string Tenor), Cavaquinho, Irish Bouzouki, and **Piano / Keyboard**; switch Guitar tunings (Standard → Drop D → DADGAD → Open G) and verify tuning labels, string counts (`4`–`7`), Piano keyboard diagrams (`Keys:`), and chord voicings update accurately.
- [ ] **Custom tunings CRUD & persistence:** Click the **Manage custom tunings** button, verify empty-name validation, create a custom 6-string tuning (picking per-string note & octave with live preview), verify it becomes active immediately and persists across restart, edit its name/notes, delete it (falls back to Standard), and confirm custom tunings round-trip through **Backup & Restore** (schema v3).
- [ ] **Performance tuning quick-switch & conditional directives:** Open a ChordPro song containing `{meta: tuning Drop D}` and instrument-scoped directives (`{comment-mandolin: ...}`, `{comment-piano: ...}`, `{comment-piano!: ...}`); verify the **Switch Charts** banner switches Charts to Drop D on tap and conditional directives filter accurately for the active instrument.
- [ ] **Aspect filters:** Toggle **Diagrams**, **Voicings**, **Fingerings**, and **All**; confirm card content updates cleanly (and **Left-handed** hides on Piano).
- [ ] **Left-handed mirroring:** Enable **Left-handed** on Ukulele (`Cm7`), 5-string Banjo (`G`), and Guitar (`G`); confirm string labels reverse (`A E C G`, `D B G D g`, `E B G D A E`), barre/dots/banjo peg mirror horizontally, the setting persists across restart, and diagrams in **Song** view and **Editor Preview** also mirror.
- [ ] **Favorites & All instruments:** Star charts across multiple instruments/tunings, open **Favorites**, toggle **All instruments**, filter favorites via search, tap **All voicings** on a favorite card, restart BandMole, and verify all favorites remain saved.
- [ ] **Copy `{define}` & shortcuts:** Tap **Copy** on a fretted and Piano chord card to verify valid `{define: ... frets ...}` and `{define: ... keys ...}` syntax; test `Ctrl+F` (focuses search), `Esc` (clears search), and `Alt+1`/`Alt+2`/`Alt+3` (switches to Guitar, Bass Guitar, Ukulele).
- [ ] **Phase 5 Harmony Search, Full Names, Inversions, Polychords & Shorthand Help:** Search by full English name (`"sixth added ninth"`, `"diminished fifth"`) and navigate the dropdown with `ArrowDown`/`ArrowUp`/`Enter`/`Esc`; search `F6ad9` → verify canonical `F6add9` and full name *"F major sixth added ninth"* on chart cards and performance chord popovers; verify `Cb5`, `G7b5`, `D9b5`, `Bø`/`Bø7` → `Bm7b5`, `Cdim(maj7)`, and `C7#5#9`; search `G7` and step through `Root`/`1st`/`2nd`/`3rd` inversion filter chips (and confirm `C` hides `3rd`); search `D|C` and `F#m|G` on Piano and Guitar to verify stacked polychord diagrams with `Upper:`/`Lower:` labels; click `?` (**Chord Notation Help**) in Charts (and in the ChordPro Editor), filter categories, click **Copy** to verify clipboard notice, and click **Try** (or **Insert** in the editor).
- [ ] **Phase 6 Music Theory Studio (Scales & Modes, Circle of Fifths & Guitar Licks):** Switch modes at the top of Charts (**Chords** | **Scales & Modes** | **Circle of Fifths** | **Licks**; confirm hidden inside Editor picker):
  - **Scales & Modes:** Pick root `D` + `Flats (♭)` toggle, filter **Modes** → `Dorian`, toggle **Relative** (confirm parent key `C Major`, and `C Dorian` shows canonical `Bb Major`, with characteristic interval badges), press `Ctrl+F` to confirm scale search focus, switch **Notes** / **Degrees** and **Box 1–5** on Guitar/Drop D/5-string Banjo (confirming open 5th drone sits at the 5th-fret peg in `Box 2`, Left-handed mirroring) and Piano keyboard strip, enable **7th chords**, and tap `Dm7` to jump straight to **Chords**.
  - **Circle of Fifths:** Open a `{key: D}` or `{key: Gb}` song (optionally transpose `+2`), tap **Sync with Open Song** to jump to `D Major` / `Gb Major` (6 flats), verify the pure vector treble clef & sharp/flat staff renders cleanly, tap enharmonic **Switch to …** on sectors `B/Cb`, `F#/Gb`, `Db/C#`, tap the wheel & keyboard sector chips (including flat key `Bb Major`), tap a related key chip, and tap a diatonic chord to jump straight to **Chords**.
  - **Guitar Licks:** Filter by style (**Blues**), difficulty (**Beginner**), search keyword (`Ctrl+F` focus, including empty state), and **Favorites**; click **`?`** (**TAB symbols & technique help**, both in the Licks toolbar/legend and inside **Add Custom Lick**) to confirm explanations and examples for `h`, `p` (`15p--12`), `b`, `r` (`8r`), `/` (`7/--9`), `\`, `~`, `0`, and `+`; transpose `-1` and `+2` to verify playable fret shifting and updated key/chord badges (including sharp-ending chords like `F#`); click **Copy** to verify `{start_of_tab}` clipboard export; click **View scale** on a flat-key lick (`Bb`/`Eb`) to confirm `Scales & Modes` opens with flats enabled; switch to a non-guitar instrument (e.g., Bass) to confirm the 6-string guitar TAB notice; create, edit, persist across restart, back up/restore (ZIP v4, verifying live Licks reload after import), and delete a **Custom Lick**.

---

## 6. Metadata Import (MusicBrainz)

- [ ] **Pre-fill & live lookup:** Open a ChordPro song missing `artist`/`album`/`year`, open **Import Metadata**, click **Fill from filename** and **Search MusicBrainz**; verify candidates, release selector, and MusicBrainz attribution appear.
- [ ] **Fill-missing-first safety:** Verify existing fields (e.g., `Title`) are unchecked by default while missing fields (`Album`, `Year`, `Duration`) are checked; confirm toggling **Allow overwriting existing fields** unlocks overwrite checkboxes.
- [ ] **Manual edit preservation across release switch:** Edit the `Artist` or `Composer` text box manually, switch the **Release** dropdown, and verify your manual edit stays intact while `Album`/`Year` update.
- [ ] **Directive preview & repeated directives:** Enter two composers (`John Lennon, Paul McCartney`), verify the **ChordPro directives to write** preview card, click **Apply Selected Metadata**, and verify two separate `{composer: ...}` directives were written without altering lyrics, comments, or UTF-8 BOM.
- [ ] **Offline fallback & Cancel safety:** Disconnect network, search the same song to verify cached results load cleanly (with **Cached** badge); make a manual edit and click **Cancel** (or `Esc`) to verify the file on disk is untouched.

---

## 7. Find & Import ChordPro Files Online (`/discover`)

- [ ] **Toolbar & Set Mode guard:** Confirm **Find songs online** appears in the top toolbar (and `More actions` overflow menu below `600 px`) and disables cleanly during active Set Mode.
- [ ] **Search & filter candidates:** Open `/discover`, search by title/keyword, artist, instrument (`Guitar`, `Ukulele`, etc.), and source (`All Sources`, `OzBCoz`, `Public Domain / GitHub`, `Custom`); verify candidates show title, artist, instrument, source, and format badges.
- [ ] **Direct URL import:** Click **Import URL**, enter a direct `.pro`/`.cho`/`.chopro`/`.chordpro` URL, and confirm it downloads and opens in the preview pane (and rejects invalid/non-HTTP URLs cleanly).
- [ ] **Formatted/Raw preview & Phase 1 cleanup:** Toggle **Formatted** (`SongTextRenderer`) and **Raw Source** views across wide (`>= 960 px` split pane) and narrow (`< 960 px` with **Back to results**) viewports; confirm source attribution and **Copy URL** work; on a file with smart quotes/BOM/full-width delimiters, verify **Clean portability issues on import** appears and cleans the saved text when checked.
- [ ] **Subfolder import, overwrite guard & post-import open:** Choose `(Library root)`, an existing subfolder, or **+ Create new subfolder...**, verify traversal names (`../evil.pro`) are rejected, save a new file, re-import the same filename to confirm **Overwrite / Rename / Cancel** works (with Cancel leaving disk untouched), and click **Open Song** and **Open in Editor** to verify `MainView` refreshes immediately.
- [ ] **Offline cache & Preferences management:** In Preferences → **Online Song Discovery**, add and remove a custom GitHub (`owner/repo`) or JSON catalog source, verify offline searches browse stale cached indexes with a clear notice without blocking local features, and verify **Clear discovery cache** removes cached entries.

---

## 8. Preferences & Appearance

- [ ] **Theme sync & persistence:** Toggle **Dark mode** in Preferences, press `Esc` to return to MainView, and confirm the top toolbar icon and theme match; restart BandMole to confirm persistence.
- [ ] **Metadata preferences persistence:** Change filename matching, automatic lookup, multiple-release mode, and no-match behavior; restart BandMole and verify every setting persisted.
- [ ] **Clear cache:** Click **Clear cache**, confirm feedback appears, and verify subsequent offline lookups no longer return cleared cached hits.

---

## 9. Backup & Restore (ZIP Import / Export)

- [ ] **Full export:** Export all 8 categories to a `.zip` file (schema v5); inspect the archive externally to confirm it contains `manifest.json`, `data/*.json` (including `custom_tunings.json`, `custom_licks.json`, `discovery_sources.json`, and portable editor settings such as recent directives and palette collapsed state), and relative-path `songs/*` entries (with no machine-local root path).
- [ ] **Granular export/import:** Export only 1 gig and 1 song; verify only those items appear on the Import tab.
- [ ] **Identical-song silent reuse:** Re-import the exact same backup without changing local songs; verify identical local songs are retained without prompting and reported in the completion summary.
- [ ] **Conflict dialog actions:** Edit a local gig and local song, import the backup, and test **Skip** (local item preserved), **Overwrite** (archive item replaces local), **Overwrite All** / **Skip All** (applies to remaining conflicts without re-prompting), and **Cancel** (rolls back ALL database and file changes atomically).
- [ ] **Invalid archive rejection:** Attempt importing a renamed non-ZIP text file or corrupted ZIP; confirm BandMole shows a clear localized validation error and makes zero database/file changes.
- [ ] **Post-import live refresh:** After overwriting an active song or gig via Import, navigate back to `MainView` and confirm the updated lyrics, gig details, broken links, and theme appear immediately without restarting.

---

## 10. Responsive Layouts, Platforms & Keyboard Navigation

- [ ] **Viewport scaling:** Resize from `390×844` (or `320×568`) through `960 px` breakpoint up to `1280×720`+ (and landscape phone `640×360`); confirm zero RenderFlex overflows, narrow toolbar collapses to **`⋮` More actions**, and `SongView` switches cleanly between side rail and bottom control bar.
- [ ] **Keyboard-only desktop/Web navigation:** Navigate toolbar, tabs, Songs search, gig creation, editor (`Ctrl+S`, `Esc`), Charts (`Ctrl+F`, `Alt+1/2/3`, `Esc`), Metadata (`Ctrl+F`, `Esc`), and Preferences/Backup (`Esc`) without using a mouse.
- [ ] **Web session-only vs. read-write:** On Chrome/Edge, verify `showDirectoryPicker` read/write and IndexedDB reconnect across reload; on Firefox/Safari, verify `<input webkitdirectory>` cancel resolves cleanly, session-only info indicator appears, and ZIP Blob download works.

---

## 11. Master End-to-End Test Sweep Summary

| # | Area | Scenario | Expected Result | Pass |
| --- | --- | --- | --- | --- |
| 1 | **Onboarding** | Fresh launch with no folder chosen | Empty guidance (*"Choose a folder containing your ChordPro or text music files."*) & Choose folder button visible | [ ] |
| 2 | **Library** | Pick nested folder, search (`aA` off/on), expand folder, restart app | Subfolders, songs, expanded state, and selected song restore cleanly | [ ] |
| 3 | **Recovery** | Move/disconnect library folder, relaunch, pick new folder | Unavailable folder banner shown without crash; picking new folder recovers immediately | [ ] |
| 4 | **Playback** | Open `.chopro` song, Play/Stop, manual touch pause, Start/End, Speed, Font size | Smooth scrolling, manual touch pauses immediately, font size persists across sessions | [ ] |
| 5 | **Transposition** | Transpose `.chopro` `+1`/`+2` and Reset; open `.txt` song | Chords, `{key}`, and `{define}` diagrams (with barres) transpose cleanly; `.txt` resets to `0` and disables controls | [ ] |
| 6 | **Chord Popover** | Tap chord while paused vs. while scrolling | Popover opens with diagram & favorite star when paused; ignored while scrolling | [ ] |
| 7 | **Gigs & Sets** | Create gig & 2 sets, test duplicate title/song guards, reorder sets/songs | Duplicates blocked; set numbers auto-update; order persists across restart | [ ] |
| 8 | **Broken Links** | Delete assigned song on disk, verify red highlight, Relink or Remove | Gig stays editable; Relink clears red highlight cleanly | [ ] |
| 9 | **Set Mode** | Open gig song, navigate Next/Prev across sets, toggle theme, click Close set | Library/tabs locked during Set Mode; **Close set** visible only during Set Mode and unlocks everything | [ ] |
| 10 | **Editor** | Create `.chopro`, insert palettes/custom directive/`{define}` from Charts, reorder outline, save | Preview & Outline stay synced; `Ctrl+S` saves; custom directives & `{scroll_speed}` persist | [ ] |
| 11 | **Plain-Text Convert** | Open `.txt`, confirm read-only, click **Convert to ChordPro**, save & test overwrite dialog | Separate `.chopro` saved; original `.txt` untouched; overwrite dialog guards existing targets | [ ] |
| 12 | **Character Hygiene** | Open song with invalid UTF-8 / full-width / invisible / smart-quote chars; test **Inspect & Fix Characters** banner, **Check characters**, Cancel/Discard, direct `.txt` save, and repair-then-convert | File never auto-mutated; Cancel/Discard leave text untouched with zero errors; Apply selected repairs only confirmed items; `.txt` can be saved directly or converted to `.chopro` afterwards | [ ] |
| 13 | **Charts & Theory Studio** | Search across 12 instruments (including Piano keyboard & 5-string Banjo), switch alternate tunings (Drop D/DADGAD), CRUD custom tuning, test Phase 5 harmony/polychords/inversions/shorthand help, explore Phase 6 Scales & Modes, Circle of Fifths (Sync with Open Song), and Guitar Licks (transpose, `{start_of_tab}` copy, custom lick CRUD), enable Left-handed, star favorites | Accurate diagrams/voicings/fingerings, scales/modes, key signatures, and transposable licks; Left-handed mirrors 4–7 string fretboards; custom tunings, custom licks & favorites persist & round-trip in ZIP v4 | [ ] |
| 14 | **Metadata** | Lookup MusicBrainz, verify fill-missing-first, switch release, apply, test offline cache & Cancel | Attribution shown; existing fields protected by default; repeated composers/lyricists written; offline cache works; Cancel leaves file untouched | [ ] |
| 15 | **Online Discovery** | Open `/discover`, search sources or **Import URL**, toggle Formatted/Raw preview, enable portability cleanup, import into new subfolder, test Overwrite/Cancel, click **Open Song** | Candidates load & cache; unsafe paths blocked; Overwrite/Cancel guarded; imported song appears & opens immediately in `MainView`; offline fallback works cleanly | [ ] |
| 16 | **Backup & Restore** | Export full ZIP, modify local data, import with Skip/Overwrite/Cancel, test corrupt ZIP | Identical songs skipped silently; conflict dialog works; Cancel rolls back atomically; corrupt ZIP rejected; live UI refreshes after import | [ ] |
| 17 | **Responsive & Keyboard** | Resize from `390×844` to `1280×720`+ and navigate with keyboard (`Tab`, `Ctrl+S`, `Alt+1/3`, `Esc`) | Zero layout overflows; narrow toolbar collapses to `More actions`; bottom control bar & 4 tabs work cleanly | [ ] |
