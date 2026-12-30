# BandMole

Start here: [User Guide](docs/user_guide.md) · [Functional Test Plan](docs/functional_test_plan.md) · [Docs index](docs/index.md)

---

> An offline-first song library, setlist planner, chord chart finder, and lyrics scroller for musicians.

BandMole helps solo musicians and bands organize local lyric and chord sheets, build gig setlists, edit ChordPro songs, look up chord diagrams, import song metadata, back up and transfer their library between devices, and read hands-free with smooth auto-scrolling during rehearsal and live performance.

![BandMole — Songs Panel and Song Performance View in Dark Mode](docs/screenshots/song_performance_dark.png)

---

## Using BandMole (User Interface Guide)

BandMole adapts automatically to your screen size: a dedicated top toolbar keeps app-wide actions one click away (collapsing secondary actions into a **More** menu on narrow screens), while your song library sits side-by-side next to the active panel on wide screens or switches cleanly into selectable tabs (**Songs**, **Song**, **Gigs**, and **Music Theory Studio**) on narrower screens.

### 1. Top Toolbar & Songs Panel (Your Library)
- **Dedicated top toolbar**: Choose your song folder, create a brand-new ChordPro song, edit or convert the open song, **find and import free ChordPro songs online**, import metadata from MusicBrainz, toggle **Light / Dark mode** with a single click (even during a gig), or open **Preferences** right from the top bar. When you are performing a gig set, a highlighted **Close set** button appears in the toolbar and hides automatically once you finish.
- **Pick your song folder once (and refresh anytime)**: Click the folder icon in the top toolbar (or the button in the empty Songs panel) to choose where your songs live. BandMole scans nested subfolders automatically, displays your folder name, song count, and a **Refresh song library** button (to rescan external file/folder additions, removals, or edits and refresh gig broken links), remembers expanded subfolders, and warns you if any files cannot be read. If a remembered folder is moved, deleted, or on a disconnected drive, BandMole remembers it for later restoration while clearly indicating it is unavailable and offering an inline **Choose song library folder** button to pick a new location without errors.
- **Find songs fast**: Type in the search box to filter by song or folder name. Tap the **`aA`** button if you want case-sensitive matching.
- **Supported files & confirmed deletion**: Open ChordPro files (`.cho`, `.crd`, `.chopro`, `.chordpro`, `.pro`) and plain-text lyric sheets (`.txt`), export any open song to printable **PDF** directly from the top toolbar, or delete a song file safely from the Songs panel after an explicit confirmation prompt (leaving any gig references intact as visible broken links).

### 2. Song Performance View
- **Hands-free auto-scrolling**: Tap **Play** to start smooth, steady vertical scrolling, and tap **Stop** (or simply touch/drag the lyrics) to pause immediately.
- **Adjust on the fly**: Use the labelled control rail on wide screens—or the compact bottom control bar on narrow screens so lyrics span the full width—to change **scroll speed** (`1` to `99`), adjust **text size** (your preferred default size is remembered across sessions), or jump straight to the **Start** or **End** of the song. Scroll controls automatically disable when a song already fits on one screen.
- **Transpose chords**: For ChordPro songs, step the key up or down by semitones at any time (plain-text songs keep transposition disabled). Both `{define}` and inline `{chord}` diagrams transpose automatically alongside the lyrics—resolving playable voicings, barre arcs, and saved favorites for your active instrument.
- **Capo Calculator, Visual Stage Metronome & Bluetooth Foot-Pedals**: Open the **Capo** calculator beside the Key controls to compare played shapes vs. sounding pitch (e.g., *"Sounding Bb → Capo 3, play G shapes"*), rank easiest open-chord capo positions, and sync transposition in one tap; toggle the silent-by-default **Visual Stage Metronome** (reading `{tempo}` and `{time}` with Beat 1 LED pulse, Tap Tempo, and optional synthesized click); or enable **Bluetooth Stage Foot-Pedal** shortcuts in Preferences for hands-free scrolling, page nudging, and gig navigation.
- **Tap any chord to inspect & clickable inline links**: While scrolling is paused, tap any chord name above the lyrics to pop up its fretboard diagram for your active instrument—preferring your saved favorite shape—and star or unstar it right from the popover. Validated `http://`/`https://` links in ChordPro inline markup (`<span href="...">...</span>` and `<a href="...">...</a>`) render as clickable underlined links in performance view, editor preview, and exported PDFs (with generous section white space).

### 3. Gigs & Sets (Setlist Planning & Stage Mode)
- **Organize performances**: Open the **Gigs** tab to create, edit, or delete gigs (with optional date, venue, start time, and notes) and divide each gig into one or more named sets.
- **Build setlists easily**: Add songs from your library by tapping the add-to-set icon or dragging songs directly into a set. Drag or use the arrow buttons to reorder sets and songs—set numbers update automatically, and duplicate songs within a gig are prevented.
- **Handle missing files gracefully & export setlists to PDF**: If a song file is moved or deleted from disk, it stays visible in your gig highlighted in red so you can remove it or relink it—with **Suggested matches** automatically ranked by filename similarity—without losing the rest of your setlist. Click the PDF icon beside your gig selector to export a complete **Gig Setlist PDF booklet** (cover page, Table of Contents with page numbers, set dividers, and every song).
- **Performance set mode**: Tap any song inside a gig to enter set mode. Your current gig, set, and song position appear in the header, **Previous / Next** buttons step cleanly from song to song across set boundaries, and the Songs library and panel tabs lock to prevent accidental taps on stage. Tap **Close set** to unlock normal browsing.

![BandMole — Gigs and Setlist Planner](docs/screenshots/gigs_setlist.png)

![BandMole — Active Set Mode and Light Mode with Contextual Close Set Button](docs/screenshots/set_mode_light.png)

### 4. ChordPro Editor
- **Write with live preview and outline**: Edit ChordPro source text alongside a live formatted preview and a clickable **Outline** of verses, choruses, bridges, and directives (reorder sections by dragging or using keyboard-accessible move buttons).
- **Organized, collapsible Palette Dock**: Switch between **Chords** (**In This Song**, cursor-aware enharmonic **Key Chords** auto-populated from `{key}`, starred Song Charts **Favorites**, saved palette + `+ Custom` + **Search chord...**) and **Directives** (persisted **Recent** strip updated on tap or drag-and-drop, instant search by name/alias/hint preserved across tab switches, 7 ChordPro 6.101 categories including delegated ABC/LilyPond/SVG blocks, and rich tooltips), or collapse the dock completely (remembered across sessions) to maximize editing space.
- **Built-in Chord Charts picker**: Tap the grid icon in the editor toolbar (or **Search chord...** in the Chords palette) to search chord shapes and insert either an inline `[Chord]` or a `{define: ...}` diagram directive directly into your song while preserving your file's line endings.
- **Smart, reviewable plain-text conversion**: Plain-text `.txt` files open read-only until you explicitly click **Convert to ChordPro**, which opens an interactive **Conversion Preview** dialog showing detected metadata headers (including first-line `Title - Artist` and colon-less `Capo`/`Key`), plain-text chord definitions (normalized with `base-fret`), song sections (`Intro`, `Verse`, `Pre-Chorus`, `Chorus` & chorus recall, `Bridge`, `Solo`/`Break`/`Instrumental`, `Outro`—including inline progressions after `:` or spaced `-`), ASCII tablature staves (preserving tuning rows above tabs), chord grids/barlines/dash progressions, and any ambiguous lines—letting you toggle categories with a live diff-highlighted Before/After preview and clickable ambiguous-line jump chips before applying. Saving writes a separate `.chopro` file (asking for confirmation before overwriting an existing file) while leaving your original `.txt` file untouched.
- **Change Song Key (permanent transposition)**: Click **Change key** in the editor toolbar (or narrow **More** menu) to rewrite a song's `{key: ...}` directive (for example, `Bb` → `G`) and transpose every inline `[Chord]` and `{define}`/`{chord}` directive across the active song while preserving comments, tabs, delegated blocks, and line endings—requiring an explicit `{key: ...}` directive first (with a quick insert helper if missing) and never auto-saving.
- **Cross-platform character hygiene & guided repair**: BandMole automatically flags malformed encoding or syntax-breaking characters (UTF-16LE/BE files, invalid Windows-1252 bytes, invisible/control characters, full-width ChordPro delimiters, smart quotes, typographic dashes, Unicode `♯`/`♭` inside chords/directives, classic-Mac `\r` or mixed line endings, and trailing spaces/tabs at line ends) with an actionable **Inspect & Fix Characters** banner (outside Set Mode) and an on-demand **Check characters** tool inside the editor. Nothing is ever mutated automatically: review highlighted snippets, jump to lines, enter custom replacements for unrecoverable `U+FFFD` characters, and save repaired `.txt` files directly or convert them to `.chopro` afterwards.
- **Unsaved-change protection & shortcuts**: BandMole prompts you to **Save**, **Discard**, or **Cancel** if you leave with unsaved edits, and supports desktop shortcuts (`Ctrl+S` to save, `Esc` to close).

![BandMole — ChordPro Editor with Palettes, Live Preview, and Outline](docs/screenshots/chordpro_editor.png)

### 5. Music Theory Studio (Chord Charts, Scales, Circle of Fifths & Licks)
- **Search across 12 instruments & 33+ tunings**: Open the **Music Theory Studio** tab (or the editor picker) and use the grouped, searchable **Instrument Selector** to pick **Guitar (6- & 7-string)**, **Bass Guitar (4- & 5-string)**, **Ukulele (Soprano/Concert/Tenor & Baritone)**, **Mandolin**, **Banjo (5-string & 4-string Tenor)**, **Cavaquinho / Cavaco**, **Irish Bouzouki**, or **Piano / Keyboard**. Pick any built-in alternate tuning (such as Drop D, DADGAD, Open G, Low-G, Cross-A, or Sawmill) from the **Tuning** dropdown, or create, edit, and save your own 4–7 string **Custom Tunings**—and switch directly from `{meta: tuning ...}` songs with one tap in the performance reader.
- **Searchable chord catalog, full names, inversions & polychords**: Type or browse the keyboard-navigable chord dropdown by **symbol** (`F6add9`, `G7b5`, `D9b5`, `Bm7b5`, `C/E`, `D|C`), **shorthand alias** (`C°`, `Bø`, `F6ad9`, `G7-5`), or **full English name** (`"diminished fifth"`, `"sixth added ninth"`, `"half-diminished"`). Every chart card, dropdown item, and performance chord popover displays the full musical name (e.g., `F6add9` → *"F major sixth added ninth"*, `D|C` → *"D major over C major (polychord)"*). Filter non-slash chords by **Inversion** (`All`, `Root`, `1st`, `2nd`, `3rd`), explore stacked **Polychords** (`Upper|Lower`) with explicit Upper/Lower tone layers, or click **`?`** (**Chord Notation Help**, also in the ChordPro Editor) to browse, **Copy**, or **Try** chord shorthands.
- **Scales & Modes, Circle of Fifths & Guitar Licks (with contextual `?` guides)**: Switch modes at the top of **Music Theory Studio** between **Chords**, **Scales & Modes** (32 Diatonic, Modal, and Synthetic/World scales with enharmonic note/degree labels, Parallel vs. Relative parent keys, Position Boxes 1–5 across any instrument/tuning/left-handed mode or Piano strip, clickable diatonic triad/7th chords, and an inline **`?`** guide), **Circle of Fifths** (interactive Major & Relative Minor wheel, treble key signature staff, clickable diatonic chords, modulation highlights, progressions, one-tap **Sync with Open Song** honoring transposition, and an inline **`?`** guide), and **Licks** (42 curated licks across 7 styles plus custom lick CRUD, `-6..+6` key transposition, favorites, TAB symbols `?` help, **View scale** jump, and one-tap `{start_of_tab}` copy).
- **Choose what you want to see**: View **Diagrams** (interactive fretboard diagrams with active tuning string labels & 5-string banjo drone peg markers, or 1–3 octave Piano keyboard diagrams with highlighted roots), **Voicings** (notes and intervals), and **Fingerings** (frets, fingers, barres, and fret span) together or filter to a single view. Results combine curated built-in shapes and dynamically generated voicings ranked by playability, with difficulty and match badges.
- **Offline audio preview, Left-handed mode & Favorites**: Click the speaker icon on any chord card, scale, or guitar lick to hear a synthesized offline audio preview (plucked-string or keyboard tone, gracefully disabled where audio output is unavailable). Toggle **Left-handed** on fretted instruments to mirror fretboard diagrams across Music Theory Studio, Editor preview, and Song view. Star your preferred shapes to save them to **Favorites**, browse favorites for the active instrument or across **All instruments**, jump from any favorite to **All voicings**, or copy a ChordPro `{define}` line (including `keys` definitions for Piano).
- **Keyboard shortcuts**: On desktop, use `Ctrl+F` to focus search, `ArrowDown`/`ArrowUp`/`Enter`/`Esc` to navigate the chord dropdown, `Esc` to clear search, and `Alt+1` / `Alt+2` / `Alt+3` to jump quickly to Guitar, Bass Guitar, or Ukulele.

![BandMole — Chord Charts and Music Theory Studio](docs/screenshots/chord_charts.png)

![BandMole — Interactive Circle of Fifths and Vector Key Signature Staff](docs/screenshots/circle_of_fifths.png)

### 6. Metadata Import (MusicBrainz)
- **Look up song details (preferring original studio albums)**: Open **Import metadata** from the Songs toolbar or the ChordPro Editor to search MusicBrainz for `title`, `artist`, `album`, `year`, `duration`, `composer`, and `lyricist`. BandMole can pre-fill search terms from your filename or let you search manually, and ranks official **original studio albums** ahead of compilations, live albums, remasters, singles, and soundtracks—showing release-type context right in the release selector.
- **Review before anything is saved**: Every change is shown side-by-side with your song's current values and a live preview of the ChordPro directives to be written. Missing fields are checked automatically while existing fields remain protected unless you explicitly opt in to overwrite them.
- **Flexible editing & offline cache**: Switch between multiple releases without losing your manual edits, enter multiple composers or lyricists (saved as repeated directives), and keep working even offline—previous lookups are cached locally and manual editing stays available. Cancelling leaves your song completely untouched.

### 7. Find & Import ChordPro Songs Online
- **Browse curated & custom sources**: Click **Find Songs Online** in the top toolbar (or narrow overflow menu; disabled during Set Mode) to search free public ChordPro songbooks (**OzBCoz**, public-domain/CC **GitHub** ChordPro repositories, and your own **Custom JSON catalogs** configured in Preferences) by title, artist, instrument, or source—or paste any direct `.pro`/`.cho`/`.chopro`/`.chordpro` link via **Import URL**.
- **Preview & clean before saving**: Inspect any candidate in **Formatted** (`SongTextRenderer`) or **Raw Source** mode with full source attribution and license links. If portability issues (smart quotes, invisible characters, full-width delimiters, mixed line endings) are detected, tick **Clean portability issues on import** to fix them safely before saving.
- **Safe subfolder import & offline cache**: Pick `(Library root)`, any existing subfolder, or **+ Create new subfolder...**, edit the sanitized filename, and import directly into your library (with Overwrite/Rename/Cancel protection if the target exists). BandMole refreshes your Songs panel immediately, offers **Open Song** or **Open in Editor**, and caches indexes locally for 24 hours so you can keep browsing offline.

![BandMole — Find and Import ChordPro Songs Online](docs/screenshots/song_discovery.png)

### 8. Preferences & Backup / Restore
- **Light & Dark mode**: Flip the **Dark mode** switch in Preferences (or use the sun/moon toggle directly on the top toolbar) to switch between a crisp Light appearance for bright rehearsal rooms and a low-glare Dark appearance for stage use.
- **Backup & Restore (Import / Export)**: Open **Backup & Restore** from Preferences (or the narrow toolbar overflow menu) to save a standard `.zip` backup (schema v5) of your whole library or pick individual gigs, favorite chord charts, custom tunings, custom guitar licks, global custom directives, custom online discovery sources, portable app preferences, and song files. When importing on another device, BandMole validates the archive first (automatically migrating older v1/v2/v3/v4 backups), skips identical local songs automatically, warns you before overwriting any conflicting item (**Overwrite**, **Skip**, **Overwrite All**, **Skip All**, or **Cancel**), surfaces missing song link warnings, and rolls back both database and file changes if anything is cancelled or fails.
- **Online Song Discovery settings**: Add or remove custom GitHub (`owner/repo`) or JSON manifest catalog sources and clear the local discovery catalog cache.
- **Metadata lookup settings**: Configure filename matching, automatic lookup on open, multiple-release selection (**Ask me**, earliest release, or best official match), no-match behavior (allow manual editing or show message only), and clear the local metadata cache.

![BandMole — Preferences](docs/screenshots/preferences.png)

![BandMole — Backup and Restore (ZIP Export / Import)](docs/screenshots/data_transfer.png)

---

## Current Implementation Status

BandMole implements:
- **Release 1 (Songs Panel & Lyrics Performance)**: Recursive song library scanning, persisted folder/selection state, Android Storage Access Framework read access, UTF-8-safe loading, and hands-free auto-scrolling.
- **Release 2 (Song Groups)**: Gigs, sets, relative song references, broken-link relinking, performance set mode, and native SQLite persistence.
- **Release 3 (ChordPro Editor)**: Full Release 3 ChordPro 6.101 authoring, live preview, outline reordering, palettes, conservative `.txt` conversion, atomic desktop writes, and SQLite custom directives/chord palette. *(Desktop implemented; Android SAF device write verification remains open.)*
- **Release 4 (Song Charts)**: Built-in and generated chord charts for Guitar, Bass Guitar, and Ukulele, left-handed mirroring, SQLite favorites, editor `{define}` picker, instrument-profile directive filtering, and performance chord popovers.
- **Release 5 (Metadata)**: Rate-limited MusicBrainz lookup with `Retry-After` handling, unified SQLite offline caching (with LRU/TTL pruning and work-credits cache), mandatory review UI with directive preview, configurable preferences, and attribution. *(Desktop verified; Android device verification remains open.)*
- **Release 6 (Data Import and Export)**: Full and granular `.zip` backup and restore for gigs/sets, favorite chord charts, global custom directives, portable settings, and relative-path song files, with schema-version migration hooks, strict path validation, silent reuse of identical songs, interactive conflict resolution (`Overwrite`, `Skip`, `Overwrite All`, `Skip All`, `Cancel`), broken-link warnings, and atomic SQLite + staged file rollback. *(Desktop verified; Android SAF device verification remains open.)*
- **Extended Functionality — Phase 1 (Cross-Platform Character Hygiene & Guided Repair)**: Pure-Dart `TextCompatibilityScanner` (UTF-16LE/BE BOM restoration, RFC 3629 multi-byte UTF-8 / Windows-1252 hints, invisible/control/full-width/typography/accidental/line-ending checks with exact BOM/surrogate-aware line & column offsets), virtualized `CharacterCompatibilityDialog` (per-category toggles, highlighted visible markers, jump-to-line, custom `U+FFFD` replacement), `MainView` **Inspect & Fix Characters** banner, direct `.txt` repair saving (`preservePlainText`) or subsequent ChordPro conversion, and desktop integration tests.
- **Extended Functionality — Phase 2 (Full ChordPro 6.101 Specification & Organized Editor Palettes)**: Complete `ChordProDirectiveCatalog` covering all ChordPro 6.101 categories and aliases with enharmonic diatonic key chords, isolated multi-song `{new_song}` headers/metadata/chorus recall and outline slice navigation, conditional `%{key|true|false}` interpolation, offline delegated ABC/LilyPond/SVG blocks (with `viewBox` offset and strict unsupported-tag monospace fallback), safe inline ChordPro/Pango markup (`<b>`, `<i>`, `<u>`, `<s>`, `<span>` with XML entity decoding and mismatched-tag unwinding), platform-neutral local `{image}` loading (`song_asset_loader.dart` with `width`/`scale`/`align` and relative-path containment), distinct `Tab`/`Grid` styling, `{titles}` alignment, explicit `{column_break}` wide-column splits, `{diagrams: right}`, `{highlight}`, generic conditional selectors (`-guitar`, `-vocal`, `!`), and the collapsible tabbed `ChordProPaletteDock` (**In This Song**, cursor-aware **Key Chords**, starred **Favorites**, persisted **Recent** directives & collapsed state included in portable ZIP backups, preserved filter/category across tab switches, and inline `[Chord]` / `{define}` insertion).
- **Extended Functionality — Phase 3 (Smart Text-to-ChordPro Conversion)**: Deterministic `TextToChordProConverter` detecting Unicode first-line `Title - Artist` headers, colon and colon-less preamble metadata (`Capo 2`, `Key of G`, `Title:`, `Artist:`/`By:`, `Tempo:`/`BPM:`, `Time:`, `Tuning:`, etc.), `Chords:` headings above plain-text chord definitions with automatic high-fret `base-fret` normalization, full section headers (`Intro`, `Verse`, `Pre-Chorus`, `Chorus` & recall, `Bridge`, `Solo`/`Break`/`Instrumental`, `Outro` with inline colon/dash progressions, qualifiers, and decorative banners), 4–7 line ASCII tablature blocks (`{start_of_tab}`, preserving tuning rows above tabs), structured inline/multi-line chord grids (`{start_of_grid}`), and BOM/NBSP-safe bar-line and dash/slash progressions, paired with the responsive `ConversionPreviewDialog` (toggleable heuristics, visual diff highlighting, and clickable ambiguous-line jump chips before applying).
- **Extended Functionality — Phase 4 (Expanded Instrument Catalog & Alternate Tunings)**: Data-driven `InstrumentProfile`, `InstrumentTuning`, and `BuiltInInstrumentCatalog` covering 12 popular instruments (Guitar 6/7-string, Bass 4/5-string, Ukulele High-G/Low-G/D-Tuning, Baritone Ukulele, Mandolin, Banjo 5-string with 5th-string short-drone capo & 4-string Tenor, Cavaquinho, Irish Bouzouki, and Piano/Keyboard) and 33 built-in tunings; dynamic voicing generation for any built-in or custom tuning plus curated open shapes for Drop D, DADGAD, Open G, Mandolin, Baritone Ukulele, 5-string Banjo, and Piano; shared `KeyboardDiagramPainter` and upgraded 4–7 string `FretboardDiagramPainter`; grouped searchable `InstrumentPickerDialog`, Tuning selector, and `CustomTuningDialog` (CRUD persisted in `bandmole.db` v3 / Web `localStorage` and Backup Archive v3 with automatic v2 → v3 migration and lossless favorite migration); expanded ChordPro conditional directive aliases for all 12 instruments and one-tap `{meta: tuning ...}` quick-switch suggestions in performance view.
- **Extended Functionality — Phase 5 (Extended Chords, Inversions, Polychords, Full Names, Searchable Dropdown & Shorthand Help)**: Expanded `ParsedChord` harmony engine (flat-5/sharp-5, diminished/half-diminished `°`/`o`/`ø`/`ø7`, `6add9`/`6ad9`, extended/altered/omitted chords, computed `ChordInversion`, interactive `All`/`Root`/`1st`/`2nd`/`3rd` inversion filtering, and pipe-delimited polychords `Upper|Lower` on Keyboard and Fretted instruments with Upper/Lower tone layers), `ChordNameFormatter` plain-English full names on every chart card, dropdown row, and performance popover, keyboard-navigable `ChordSearchDropdown` backed by `ChordCatalog` (>950 entries plus dynamic slash/polychord matching), and searchable 8-category `ChordShorthandHelpDialog` with **Copy** and **Try** / editor **Insert** actions.
- **Extended Functionality — Phase 6 (Music Theory Studio: Scales, Modes, Circle of Fifths & Guitar Licks)**: 4-mode Theory Studio switcher inside `ChartsPanelView` (**Chords** | **Scales & Modes** | **Circle of Fifths** | **Licks**), 32 scales & modes (`ScaleLibrary`, `ScaleFretboardWidget`, `ScalesModesView`) with enharmonic spelling, Parallel/Relative parent keys, Notes/Degrees, Position Boxes 1–5 across all 12 instruments/33+ tunings/Left-handed mirroring & Piano strip, and clickable diatonic triads/7th chords; interactive 12-sector **Circle of Fifths** (`CircleOfFifths`, `CircleOfFifthsView`, `CircleOfFifthsPainter`, `KeySignatureStaffPainter`) with treble key signatures, modulation highlights, progressions, and **Sync with Open Song** honoring transposition; and 42 curated + user custom **Guitar Licks** (`GuitarLick`, `BuiltInGuitarLicks`, `SqliteGuitarLickRepository`, `LicksPanelView`, `CustomLickDialog`, persisted in `bandmole.db` v4 / `SharedPreferences` and Backup Archive v4) with `-6..+6` transposition, favorites, scale jump, and `{start_of_tab}` export.
- **Extended Functionality — Phase 7 (Find & Import ChordPro Files Online)**: Pluggable `ChordProDiscoverySource` architecture (`OzBCozDiscoverySource`, `GitHubChordProDiscoverySource`, `CustomCatalogAndUrlSource`), rate-limited `DiscoveryHttpClient` (`>= 1000 ms`, `Retry-After` retry, ETag `304`, response size caps, Web Fetch-safe headers & CORS guidance), `bandmole.db` v5 caching (`discovery_catalog_cache`, `discovery_custom_sources` + Web `SharedPreferences` fallback), `/discover` `SongDiscoveryView` (search/filter, **Import URL**, Formatted/Raw preview, automatic Phase 1 portability cleanup, safe library subfolder creation & sanitized filename via `ChordProSongStore`, Overwrite/Rename/Cancel protection, post-import **Open Song** / **Open in Editor** refresh), and `DiscoveryPreferencesCard` in `PreferenceView`.
- **Extended Functionality — Phase 8 (Music Theory Studio Polish, Editor Key Transposition, Trailing-Whitespace Hygiene, Original-Album Metadata & §9.2 Stage/Practice Enhancements)**: Renamed Charts tab & `/charts` title to **Music Theory Studio** with responsive tab layout; added searchable, categorized `?` help guides in **Scales & Modes** (`ScalesModesHelpDialog`) and **Circle of Fifths** (`CircleOfFifthsHelpDialog`); added permanent **Change key** transposition in `ChordProEditorView` (`ChangeKeyDialog`, `ChordProKeyTransposer`) requiring an explicit `{key}` directive; extended `TextCompatibilityScanner` & `CharacterCompatibilityDialog` to remove trailing spaces/tabs across `.txt` and ChordPro files; upgraded MusicBrainz release ranking to prefer official original studio albums (`release-group` primary/secondary types & earliest year); and implemented all six §9.2 Stage & Practice enhancements: **Capo Calculator** (`CapoAdvisor` / `CapoCalculatorDialog`), **Visual Stage Metronome** (`StageMetronomeBar` with Tap Tempo & optional click), **Pure-Dart PDF Song & Gig Setlist Export** (`BandMolePdfExporter` + `PdfFileSaver`), **Bluetooth Stage Foot-Pedal** settings/shortcuts (`PedalBindings` / `PedalPreferencesCard`), **Offline Audio Preview** (`OfflineAudioSynth` + `OfflineAudioPlayer` across Chords, Scales, Licks & Metronome), and **Confirmed Song Deletion + Filename-Heuristic Relinking** (`SongFileDeleter` + `SongRelinkMatcher`, closing `TD-02`).

See the [Documentation Index](docs/index.md) for the live feature/platform matrix and [Technical Debt & Decisions](docs/tech_debt.md) for verification limits and deferred items.

---

## Architecture & Tech Stack

- **Framework**: [Flutter](https://flutter.dev/) `3.47.1` pinned by `.fvmrc`, with the project-pinned Dart SDK constraint `^3.13.1`
- **State Management**: [Flutter Riverpod](https://riverpod.dev/) (`flutter_riverpod` + `riverpod_annotation` / `riverpod_generator`)
- **Navigation**: [GoRouter](https://pub.dev/packages/go_router) with `MaterialApp.router` and payload-guarded nested routes (`/`, `/lyrics`, `/preferences`, `/editor`, `/charts`, `/metadata`, `/data-transfer`, `/discover`)
- **Data Modeling**: [Freezed](https://pub.dev/packages/freezed) immutable state objects
- **Networking**: [http](https://pub.dev/packages/http) for rate-limited MusicBrainz WS/2 metadata lookups and online ChordPro discovery (offline-first; never blocks core workflows)
- **Archives**: [archive](https://pub.dev/packages/archive) + [file_picker](https://pub.dev/packages/file_picker) for versioned `.zip` backup creation, validation, and selective restore
- **Storage**: Unified native SQLite database (`bandmole.db` via `BandMoleDatabase`, schema v5, and `sqflite` / `sqflite_common_ffi`) storing gigs/sets, global custom ChordPro directives, editor chord palette, favorite chord charts, built-in & custom instrument tunings, seeded & custom guitar licks + favorite licks, starter chords, MusicBrainz search & work-credits caches, online discovery catalog caches & custom sources, ignored filename tokens, and `app_settings` (`AppSettingsRepository`), with automatic migration from legacy split databases, older schemas, and `SharedPreferences`. [shared_preferences](https://pub.dev/packages/shared_preferences) is retained as the non-IO/Web fallback and test-isolation layer.
- **File System**: Repository-based, platform-specific directory scanning, file reading, atomic song writes, and staged ZIP file imports (`SongLibraryScanner`, `SongRepository`, `ChordProSongStore`, `DataTransferFileGateway`), using `file_picker` v13 (`CrossPlatformSongFilePicker` + `SongLibraryDirectoryPickerHelper` with Windows initial-directory validation and Linux `zenity`/`kdialog` fallback), `AndroidSafLibrary` on Android, `AppleBookmarkLibrary` (`bandmole/apple_bookmarks`) on macOS/iOS, and `WebSongLibraryStore` (File System Access API / `<input webkitdirectory>` + IndexedDB handle reconnect) on Web.

---

## Project Structure

```text
lib/
|-- main.dart                  # Application entry point
|-- l10n/                      # ARB localization resources and generated AppLocalizations
`-- src/
    |-- app.dart               # MaterialApp.router configuration and Windows semantics guard
    |-- core/
    |   |-- app_version.dart
    |   |-- data/
    |   |   |-- bandmole_database.dart
    |   |   |-- legacy_db_path_helper*.dart
    |   |   `-- sqlite_app_settings_repository.dart
    |   |-- domain/
    |   |   `-- app_settings_repository.dart
    |   |-- providers/
    |   |   |-- app_settings_provider.dart
    |   |   |-- bandmole_database_provider.dart
    |   |   |-- bandmole_database_provider_io.dart
    |   |   `-- bandmole_database_provider_stub.dart
    |   `-- widgets/
    |       |-- fretboard_diagram_painter.dart
    |       `-- keyboard_diagram_painter.dart
    |-- features/
    |   |-- chordpro_editor/
    |   |   |-- data/             # IO/SAF & Web song stores, SQLite directives & chord palette
    |   |   |-- domain/           # ChordProDocument, ChordProDirectiveCatalog, TextToChordProConverter, TextCompatibilityScanner, store and preferences contracts
    |   |   `-- presentation/     # Editor view, ChordProPaletteDock, outline, ConversionPreviewDialog, CharacterCompatibilityDialog, dialogs, providers
    |   |-- data_transfer/
    |   |   |-- data/             # DataTransferService, IO/SAF & Web staged ZIP file gateways
    |   |   |-- domain/           # Archive codec, migrator, path validator, selection/conflict models
    |   |   `-- presentation/     # DataTransferView, ConflictResolutionDialog, providers
    |   |-- lyrics_scroller/
    |   |   |-- data/             # Conditional IO/Web local {image} asset loader (song_asset_loader*.dart)
    |   |   |-- domain/           # AutoScrollableText (Freezed), SongFormatter, SongInlineMarkupParser, SimpleSvgParser
    |   |   `-- presentation/     # SongView, AutoScrollableTextWidget, SongTextRenderer, transposed chord resolver, providers
    |   |-- metadata/
    |   |   |-- data/             # MusicBrainz client, rate limiter, SQLite cache & prefs repos
    |   |   |-- domain/           # Metadata models, filename parser, ChordPro merger, lookup service
    |   |   `-- presentation/     # MetadataReviewView, MetadataReviewController, providers
    |   |-- preferences/
    |   |   |-- data/             # Theme preference service (backed by AppSettingsRepository)
    |   |   |-- domain/           # AppTheme enum and theme definitions
    |   |   `-- presentation/     # PreferenceView and AppThemeNotifier
    |   |-- song_charts/
    |   |   |-- data/             # SQLite & SharedPreferences favorite chart, custom tuning, and guitar lick repositories
    |   |   |-- domain/           # 12-instrument catalog & tunings, expanded chord/polychord/inversion parser, ChordNameFormatter, ChordCatalog, built-in library, generator, ranking, search service, ScaleLibrary, CircleOfFifths, GuitarLick & BuiltInGuitarLicks
    |   |   `-- presentation/     # ChartsPanelView, ChordSearchDropdown, ChordShorthandHelpDialog, InstrumentPickerDialog, CustomTuningDialog, ChordDiagramWidget, ScalesModesView, ScaleFretboardWidget, CircleOfFifthsView, LicksPanelView, CustomLickDialog, LickTabHelpDialog, controller, providers
    |   |-- song_discovery/
    |   |   |-- data/             # Rate-limited DiscoveryHttpClient, OzBCoz, GitHub & Custom JSON/URL adapters, SQLite & SharedPreferences cache repos
    |   |   |-- domain/           # Discovery models, ChordProDiscoverySource contract, DiscoveryCacheRepository, DiscoveryService
    |   |   `-- presentation/     # SongDiscoveryView (/discover), DiscoveryPreferencesCard, conditional IO/Web cache & service providers
    |   |-- song_groups/
    |   |   |-- data/             # SQLite & SharedPreferences (Web) repositories, platform file checks, load validation
    |   |   |-- domain/           # Gig, set, song assignment, repository contract
    |   |   `-- presentation/     # Gigs controller, panel, dialogs, localization
    |   `-- song_loader/
    |       |-- data/             # Android SAF & Apple bookmark libraries, IO/Web scanners & readers, Web directory bridge, cross-platform file picker, Windows/Linux folder picker helper
    |       |-- domain/           # Song, SongFile, SongLibrary, SongLibraryScanner, SongPathUtils
    |       `-- presentation/     # MainView, SongLoaderController, SongLoaderEffectsListener, providers
    `-- navigation/
        |-- app_router.dart
        `-- app_routes.dart
```

---

## Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) `3.47.1` (or FVM using `.fvmrc`); the current Dart SDK constraint is `^3.13.1`
- Supported desktop/mobile platform toolchain:
  - **Windows**: Visual Studio C++ desktop build tools
  - **Linux**: `clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev`, `liblzma-dev`, `libsqlite3-dev`, plus `xdg-desktop-portal` (or `zenity`/`kdialog` fallback) at runtime for native folder/file dialogs
  - **Android**: Android SDK + JDK 17 (API 29+ / Android 10+ target for SAF). For signed release builds, copy `android/key.properties.example` to `android/key.properties` (gitignored) or set `BANDMOLE_KEYSTORE_*` environment variables. On Windows hosts where `PUB_CACHE` and this repository live on different drive letters (e.g. `C:\` and `F:\`), add `kotlin.incremental=false` to your local gitignored `android/local.properties`.
  - **Web**: Compiles cleanly via `flutter build web` (JS + Wasm dry run verified); supports browser folder picking (File System Access API `showDirectoryPicker` with IndexedDB handle reconnect and `<input webkitdirectory>` session-only fallback), reading/editing/saving songs, browser-persisted gigs (`localStorage` with quota cache-pruning retry), and `.zip` backup export/import (see [Multi-Platform & Responsive Design](docs/platforms.md))

### Installation

1. Clone the repository:
   ```bash
   git clone https://github.com/DanielDeLeonardis/bandmole.git
   cd bandmole
   ```

2. Install dependencies:
   ```bash
   flutter pub get
   ```

3. Generate code (Freezed & Riverpod):
   ```bash
   dart run build_runner build
   ```

4. Run the application:
   ```bash
   flutter run
   ```

---

## Testing & Static Analysis

Run the full test suite:
```bash
flutter test
```

Run static analysis:
```bash
dart analyze
```

Run feature branch coverage and enforce the 90% target:
```powershell
powershell -ExecutionPolicy Bypass -File tool/coverage.ps1
```
The gate requires LCOV `BRDA` branch records and exits clearly when the active collector only emits line coverage.

Run the functional integration suites on a connected platform:
```bash
# Song library scanning, playback, scrolling, Light/Dark toggle & unavailable root recovery
flutter test integration_test/song_library_and_playback_test.dart -d windows
flutter test integration_test/song_library_and_playback_test.dart -d <android-device-id>

# Gigs, sets, Set Mode locking, cross-set navigation, broken-link relinking & keyboard use
flutter test integration_test/gigs_and_sets_test.dart -d windows

# ChordPro editor, plain-text conversion, character hygiene repair, outline reordering, SQLite directives & overwrite guard
flutter test integration_test/chordpro_editor_test.dart -d windows

# Song Charts & Theory Studio: 12 instruments, alternate/custom tunings, polychords, inversions, full names, shorthand help, Scales & Modes, Circle of Fifths, Guitar Licks, left-handed mode, shortcuts, chord popovers & SQLite v4 persistence
flutter test integration_test/song_charts_test.dart -d windows

# MusicBrainz metadata import, review, repeated directives, SQLite cache & safe cancel
flutter test integration_test/metadata_import_test.dart -d windows

# Full and selective ZIP backup export, conflict resolution & atomic restore
flutter test integration_test/data_transfer_test.dart -d windows

# Online ChordPro discovery, preview, portability cleanup, subfolder import & MainView open (mocked HTTP)
flutter test integration_test/song_discovery_test.dart -d windows
```

All integration suites run against isolated unified `BandMoleDatabase` instances. The 90% branch-coverage gate is enforced by `tool/check_coverage.dart` across `core`, all 9 active feature areas (`song_loader`, `lyrics_scroller`, `preferences`, `song_groups`, `chordpro_editor`, `song_charts`, `metadata`, `data_transfer`, `song_discovery`), and shared `navigation` (11 areas total). See [Testing & Release Sign-Off](docs/testing_and_signoff.md) for the verified coverage baseline and multi-platform sign-off checklist.

Android library access uses a persisted Storage Access Framework tree grant. The device workflow should select a shared-storage folder, verify nested song browsing and loading, force-stop and relaunch, then verify the same root remains available. Cancelled selections and revoked grants are surfaced as recoverable warnings and can be reselected through the folder button.

---

## Documentation

Comprehensive product and technical documentation is maintained in the [`docs/`](docs/index.md) directory:

- [User Guide](docs/user_guide.md) — Step-by-step illustrated user walkthrough with 24 screenshots, platform notes, and keyboard shortcuts
- [Functional Test Plan](docs/functional_test_plan.md) — Feature-by-feature manual QA test cases and master end-to-end test sweep checklist
- [Documentation Index](docs/index.md) — Directory map and live feature/platform status matrix
- [Requirements & Product Scope](docs/requirements.md) — Product goals, feature specifications, acceptance criteria, and cross-cutting technical requirements
- [Architecture](docs/architecture.md) — Component breakdown, state flows, layered architecture, and UI conventions
- [Multi-Platform & Responsive Design](docs/platforms.md) — Platform matrix (Windows, Android, Linux, Web, macOS, iOS), native integrations, and responsive layout rules
- [Testing & Release Sign-Off](docs/testing_and_signoff.md) — Unit/widget/functional integration suites, 90% branch-coverage gate, CI matrix, and manual hardware/browser sign-off checklist
- [Technical Debt & Decisions](docs/tech_debt.md) — Consolidated register of open technical debt, deferred enhancements, hard-coded-values database status, and resolved engineering decisions
- [Extended Functionality Plan](docs/extended_functionality.md) — Phased specification and success criteria for upcoming editor, charts, music theory, licks, file hygiene, and online song discovery expansions

---

## License

Copyright (C) 2026 Daniel De Leonardis

BandMole is licensed under the **GNU Affero General Public License v3.0 or later (`AGPL-3.0-or-later`)**. See [LICENSE](LICENSE) for the full license text.
