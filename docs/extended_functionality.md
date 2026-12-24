# BandMole Extended Functionality Plan & Specification

> Date: 2026-12-16  
> Scope: Phased design, architectural integration, and measurable success criteria for expanding BandMole across file portability, full ChordPro 6.101 authoring, intelligent plain-text conversion, multi-instrument/alternate-tuning charts, advanced chord theory, scales/modes/Circle of Fifths, guitar licks, online ChordPro discovery/import, and stage-ready enhancements.  
> Baseline: Built on the current BandMole architecture ([architecture.md](architecture.md), [platforms.md](platforms.md), [tech_debt.md](tech_debt.md)) preserving **offline-first operation**, **unified SQLite (`bandmole.db`) + Web fallbacks**, **generated English localization** (never localizing song content), **responsive layouts**, and **≥ 90% branch coverage** across all tracked areas.

---

## 1. Phase Roadmap & Dependencies

```mermaid
flowchart LR
    P1["Phase 1: Cross-Platform File Hygiene"] --> P2["Phase 2: Full ChordPro Spec & Clean Palettes"]
    P2 --> P3["Phase 3: Smart Text-to-ChordPro Conversion"]
    P4["Phase 4: Expanded Instruments & Alternate Tunings"] --> P5["Phase 5: Extended Chords, Full Names & Shorthand Help"]
    P5 --> P6["Phase 6: Scales, Modes, Circle of Fifths & Guitar Licks"]
    P1 --> P7["Phase 7: Find & Import ChordPro Files Online"]
    P2 --> P7
    P5 --> P8["Phase 8: Additional Stage & Practice Enhancements"]
    P6 --> P8
```

| Phase | Focus Area | Primary Code Areas | DB / Archive Impact |
| --- | --- | --- | --- |
| **Phase 1** | Cross-Platform Character Hygiene & Guided Repair | `song_loader`, `chordpro_editor`, `core` | None |
| **Phase 2** | Full ChordPro 6.101 Specification & Organized Editor Palettes | `chordpro_editor`, `lyrics_scroller` | `app_settings` (pinned directives) |
| **Phase 3** | Intelligent Section, Definition & Tab Text-to-ChordPro Conversion | `chordpro_editor` | None |
| **Phase 4** | Expanded Instrument Catalog & Alternate Tunings | `song_charts`, `lyrics_scroller`, `core`, `data_transfer` | `bandmole.db` v3 (`instrument_tunings`, custom tunings); Backup archive v3 |
| **Phase 5** | Extended Chords, Inversions, Polychords, Full Names, Searchable Picker & Shorthand Help | `song_charts`, `lyrics_scroller` | None (favorites key includes tuning/inversion cleanly) |
| **Phase 6** | Music Theory Studio (Scales, Modes, Circle of Fifths) & Guitar Licks *(Implemented)* | `song_charts`, `core`, `data_transfer`, `song_loader` | `bandmole.db` v4 (`guitar_licks`, `favorite_licks`); Backup archive v4 (`data/custom_licks.json`) |
| **Phase 7** | Online ChordPro Discovery, Preview & Safe Library Import *(Implemented)* | `song_discovery`, `chordpro_editor`, `song_loader`, `preferences`, `data_transfer`, `core` | `bandmole.db` v5 (`discovery_catalog_cache`, `discovery_custom_sources`); Backup archive v5 (`data/discovery_sources.json`) |
| **Phase 8** | Additional Musician & Stage Enhancements (Capo Helper, Visual Metronome, PDF Export, Foot Pedals, Audio Preview, Song Delete/Auto-Relink) | Cross-feature | Optional preferences in `app_settings` |

---

## 2. Phase 1 — Cross-Platform Character Hygiene & Guided Repair

### Problem Statement
Musicians import `.txt` and ChordPro files created in Word, macOS TextEdit, Notepad, email, or web pages. These frequently contain Windows-1252 bytes (`0x91`–`0x97`, `0x85`, `0xA0`), curly quotes (`‘’“”`), em/en dashes (`—–`), zero-width spaces (`U+200B`), mid-file BOMs (`U+FEFF`), full-width punctuation (`［］｛｝：`), legacy `\r` or mixed line endings, or font-dependent Unicode music glyphs that render as tofu (`□`), break ChordPro directive/chord parsing, or display inconsistently across Windows, Android, Linux, Web, macOS, and iOS.

### Detailed Specification
1. **Pure-Dart Analyzer (`TextCompatibilityScanner`)**:
   - New domain service in `lib/src/features/chordpro_editor/domain/text_compatibility_scanner.dart` (reused by `SongRepositoryImpl`, `ChordProEditorView`, and Phase 7 online preview).
   - Inspects raw bytes (when available) and decoded text to detect categorized `TextCompatibilityIssue` items:
     - **Encoding / Corrupt Bytes (Error)**: Invalid UTF-8 sequences (`isMalformed == true`), stray `U+FFFD` replacement characters, or probable Windows-1252 / Latin-1 bytes (with preview of Windows-1252 re-decoded replacement).
     - **Syntax-Breaking / Invisible Characters (Warning)**: Zero-width space/joiners (`U+200B`, `U+200C`, `U+200D`, `U+2060`), soft hyphen (`U+00AD`), mid-file BOM (`U+FEFF`), non-breaking spaces (`U+00A0` inside directives/chords), C0/C1 control characters (excluding `\t`, `\r`, `\n`), and full-width brackets/braces/colons (`［`, `］`, `｛`, `｝`, `：`) that silently prevent `[Chord]` or `{directive}` recognition.
     - **Cross-Platform Typography / Font Portability (Info / Warning)**: Smart quotes (`‘’` → `'`, `“` `”` → `"`), em/en/figure dashes (`—`, `–` → `-`), horizontal ellipsis (`…` → `...`), fraction/chord-adjacent Unicode symbols (`♯` → `#`, `♭` → `b` inside `[...]` when portability mode is chosen), and mixed or legacy classic-Mac (`\r`-only) line endings (normalized to consistent `\n` or `\r\n`).
   - Each issue records `lineNumber`, `column`, `codePoint` (e.g., `U+2019`), `originalSnippet`, `suggestedReplacement`, `severity`, `category`, and a localized human explanation.
2. **User Confirmation & Repair Workflow**:
   - **Never mutates a file automatically.**
   - In `MainView` / `SongView`: If a loaded song contains encoding or portability errors, upgrade the existing malformed-encoding notice into an actionable banner/button (**Inspect & Fix Characters**) that opens the file in the editor's inspection dialog.
   - In `ChordProEditorView`: Add a toolbar action (**Check Characters**) opening `CharacterCompatibilityDialog`:
     - Groups issues by category with counts, line/column jump, and clear before → after diff highlighting.
     - Lets the user toggle individual fixes, **Select all safe fixes**, **Apply selected** (applies into the editor buffer so the user can review and press Save, or Discard), or **Cancel** (leaves text untouched).
   - For read-only `.txt` files, users can either repair a `.txt` copy explicitly (with confirmation) or apply fixes during **Convert to ChordPro**.

### Success Criteria (Phase 1)
> **Status:** Implemented & verified (`flutter analyze --no-pub`: 0 issues; `flutter test --no-pub --coverage --branch-coverage`: 296/296 tests passing; `tool/check_coverage.dart`: 94.9% overall tracked branch coverage with `chordpro_editor` 93.8%, `song_loader` 92.5%, `data_transfer` 94.8%; `integration_test/chordpro_editor_test.dart -d windows`: 2/2 passing; `flutter build web --no-pub`: passing).

- [x] `TextCompatibilityScanner` accurately detects invalid UTF-8 / Windows-1252 bytes (including multi-byte malformed UTF-8 maximal subparts), invisible/zero-width characters, full-width ChordPro delimiters, smart punctuation, Unicode chord accidentals, mixed/`\r` line endings, and C0/C1 control characters with exact 1-based line and column offsets.
- [x] Applying selected fixes updates only the user-confirmed occurrences, preserves all untouched text/directives, lets users save repaired `.txt` files directly in place OR subsequently convert them to `.chopro`, and leaves files unchanged on Cancel/Discard.
- [x] Unit tests cover every issue category, batch apply, partial selection, and idempotency (re-scanning after applying all fixes yields zero issues); widget tests verify `CharacterCompatibilityDialog`, `ChordProEditorView` (wide toolbar and narrow overflow menu), and the `MainView` compatibility banner across narrow, landscape, and wide viewports.
- [x] `flutter analyze --no-pub` = 0 issues and branch coverage remains **≥ 90%** across all tracked areas.

---

## 3. Phase 2 — Full ChordPro 6.101 Specification & Organized Editor Palettes

### Problem Statement
BandMole currently supports 32 core directives in `ChordProDocument.supportedDirectives`, and `ChordProChordPalette` / `ChordProDirectivePalette` render flat wrap lists of chips that become cluttered as chords and directives grow.

### Detailed Specification
1. **Complete ChordPro 6.101 Directive Registry (`ChordProDirectiveCatalog`)**:
   - Replace the flat `supportedDirectives` / `builtInDirectiveAliases` sets in `chordpro_document.dart` with a structured, metadata-rich `ChordProDirectiveSpec` catalog covering **all** ChordPro 6.101 categories:
     - **Preamble**: `{new_song}` (`ns`).
     - **Metadata**: `{title}` (`t`), `{sorttitle}`, `{subtitle}` (`st`), `{artist}`, `{sortartist}`, `{composer}`, `{lyricist}`, `{arranger}`, `{copyright}`, `{album}`, `{year}`, `{key}`, `{time}`, `{tempo}`, `{duration}`, `{capo}`, `{tag}`, `{meta}` (with full `%{key}` and conditional `%{key|true|false}` interpolation in `SongFormatter`).
     - **Environments (paired blocks)**: `{start_of_verse}`/`{end_of_verse}` (`sov`/`eov`), `{start_of_chorus}`/`{end_of_chorus}` (`soc`/`eoc`), `{chorus}`, `{start_of_bridge}`/`{end_of_bridge}` (`sob`/`eob`), `{start_of_tab}`/`{end_of_tab}` (`sot`/`eot`), `{start_of_grid}`/`{end_of_grid}` (`sog`/`eog`), `{start_of_part}`/`{end_of_part}` (`sop`/`eop`), `{start_of_intro}`/`{end_of_intro}`, `{start_of_outro}`/`{end_of_outro}`, `{start_of_textblock}`/`{end_of_textblock}`.
     - **Delegated Environments**: `{start_of_abc}`/`{end_of_abc}`, `{start_of_ly}`/`{end_of_ly}`, `{start_of_svg}`/`{end_of_svg}`:
       - Parsed cleanly as distinct `SongSectionType` blocks, shown in `ChordProOutlinePanel`, preserved verbatim on save/transpose, rendered inline for safe SVG (`start_of_svg` when simple/supported) and styled as labelled monospace notation blocks for ABC/LilyPond (staying 100% offline without requiring external Perl/LilyPond binaries).
     - **Formatting & Page Flow**: `{comment}` (`c`), `{comment_italic}` (`ci`), `{comment_box}` (`cb`), `{highlight}`, `{image}` (restricted safely to relative paths contained within the song library root via `ArchivePathValidator`), `{new_page}` (`np`), `{new_physical_page}` (`npp`), `{column_break}` (`colb`), `{columns}` (`col`), `{pagetype}`, `{titles}`.
     - **Fonts, Sizes & Colours**: `{textfont}` (`tf`), `{textsize}` (`ts`), `{textcolour}` (`tc`/`textcolor`), `{chordfont}` (`cf`), `{chordsize}` (`cs`), `{chordcolour}` (`cc`/`chordcolor`), `{titlefont}`, `{titlesize}`, `{titlecolour}`, `{tabfont}`, `{tabsize}`, `{tabcolour}`, `{gridfont}`, `{gridsize}`, `{gridcolour}`, `{footerfont}`, `{footersize}`, `{footercolour}`, plus safe inline ChordPro/Pango markup (`<b>`, `<i>`, `<u>`, `<s>`, `<span color="..." size="...">`).
     - **Chords, Diagrams & Transposition**: `{define}` (including `copy`, `display`, `base-fret`, `frets`, `fingers`, `keys`), `{chord}`, `{diagrams}` (`on`/`off`/`top`/`bottom`/`right`/`all`/`none`), `{transpose}`, and full conditional instrument/selector suffixes (`-guitar`, `-bass`, `-ukulele`, `-mandolin`, etc., and negated `!` selectors).
     - **Custom Directives**: `{scroll_speed}` / `{x_scroll_speed}` and user-defined `{x_*}` / global custom directives.
   - Multi-song files separated by `{new_song}`: Outline panel groups songs cleanly and allows jumping between songs in a single file.
2. **Decluttered Chord & Directive Palette UI (`ChordProEditorView` & `chordpro_palettes.dart`)**:
   - Replace the sprawling stacked chip strips with a compact, **collapsible tabbed Palette Dock** (desktop side/top drawer; narrow bottom sheet or compact collapsible section):
     - **Chords Tab**:
       1. **In This Song** strip (auto-populated from `doc.usedChords`, always 1 tap away).
       2. **Key Chords** strip (when `{key: ...}` is present, shows the 7 diatonic chords for that key—e.g. for `G`: `G Am Bm C D Em F#dim`—so musicians rarely need to hunt).
       3. **Favorites & Custom** (compact scrollable row + `+ Custom` button + **Search Chord…** trigger linked to the Phase 5 searchable picker).
     - **Directives Tab**:
       1. **Pinned / Recent** single compact row (persisted in `app_settings`).
       2. **Instant Filter** text field (searches directive name, short alias, and description—e.g., typing `"box"` finds `comment_box` / `cb`).
       3. **Categorized Segmented/Accordion Groups**: *Metadata*, *Sections*, *Formatting*, *Chords & Diagrams*, *Styling & Layout*, *Delegated*, *Custom*.
       4. Hover/selection tooltip shows syntax template and one-line usage hint; dragging or tapping inserts at cursor with smart cursor placement (e.g., inside `{title: |}` or between `{start_of_verse}\n|\n{end_of_verse}`).
   - Add an **Editor Palette Toggle** button so writers can collapse the palette completely to maximize editing space.

### Success Criteria (Phase 2)
> **Status:** Implemented & verified, including Phase 2 hardening (`TD-11`–`TD-14`) (`flutter analyze --no-pub`: 0 issues; `flutter test --no-pub --coverage --branch-coverage`: 309/309 tests passing; `tool/check_coverage.dart`: 94.6% overall tracked branch coverage with `lyrics_scroller` 94.2%, `chordpro_editor` 93.4%, `song_charts` 94.7%, `data_transfer` 94.4%; `integration_test/chordpro_editor_test.dart -d windows`: 2/2 passing; `flutter build web --no-pub`: passing).

- [x] All ChordPro 6.101 directive categories above are catalogued in `ChordProDirectiveCatalog` (with enharmonic diatonic key-chord spelling), recognized by `ChordProDocument` (outline, multi-song `{new_song}` slices with slice-scoped `moveSection` & cursor-aware `keyForOffset`, delegated block interior skipping, templates, alias validation), parsed by `SongFormatter` (isolated per-song `{new_song}` metadata/chorus recall, conditional `%{key|true|false}` interpolation, distinct `Tab`/`Grid` section types, generic conditional selectors, and delegated ABC/LilyPond/SVG blocks), and rendered appropriately by `SongTextRenderer` (including XML-entity-aware inline markup with mismatched-tag unwinding, offline SVG `viewBox` rendering with strict monospace fallback on unsupported tags, `{titles}` alignment, explicit `{column_break}` wide-column splits, and platform-neutral local `{image}` loading via `song_asset_loader.dart` + `ArchivePathValidator`).
- [x] `ChordProPaletteDock`, `ChordProChordPalette`, and `ChordProDirectivePalette` organize items by context/category with instant filtering preserved across tab switches, **In This Song**, cursor-aware **Key Chords**, and starred Song Charts **Favorites** strips, persisted recent directives (updated on tap and drag-drop) and collapsed state (both included in portable ZIP backups), inline `[Chord]` and line-ending-preserving `{define}` insertion from `ChartsPanelView`, and zero horizontal/vertical overflow from `320 px` to `2560 px`.
- [x] Existing ChordPro documents, custom directives, and `scroll_speed` behavior remain 100% backwards-compatible.
- [x] Unit, widget, and updated `integration_test/chordpro_editor_test.dart` tests pass with **≥ 90%** branch coverage.

---

## 4. Phase 3 — Smart Text-to-ChordPro Conversion

### Problem Statement
`ChordProDocument.convertDetailed` currently only wraps explicit `[Verse]`, `[Chorus]`, and `[Bridge]` headers and basic chord-over-lyric lines. Real plain-text sheets commonly include chord definitions at the top, `Intro`, `Pre-Chorus`, `Instrumental` / `Break` / `Solo`, `Interlude`, `Outro` / `Coda` / `Tag`, ASCII guitar tabs, and header metadata (`Title:`, `Artist:`, `Capo:`).

### Detailed Specification
1. **Enhanced Deterministic Detection Engine (`TextToChordProConverter`)**:
   - Strictly adheres to BandMole's **explicit, conservative conversion invariant** (plain-text `.txt` files remain read-only until the user invokes **Convert to ChordPro**; original `.txt` is never altered; output saves as a separate `.chopro`).
   - **Header Metadata Detection**: Recognizes explicit `Key: Value` header lines at the top of the file (`Title:`, `Artist:`, `By:`, `Key:`, `Capo:`, `Tempo:`, `BPM:`, `Time:`, `Tuning:`) → emits `{title: ...}`, `{artist: ...}`, `{key: ...}`, `{capo: ...}`, `{tempo: ...}`, `{time: ...}`, `{meta: tuning ...}`.
   - **Inline Chord Definition Detection**: Recognizes common plain-text voicing definitions (e.g., `G: 320003`, `Am = x02210`, `Fmaj7 (xx3210)`, `D/F#: 200232`, `C  x32010`, including 4-string ukulele/bass patterns like `C: 0003`) → converts to valid `{define: <Name> base-fret <N> frets <f1> <f2> ...}` directives (automatically normalizing high-fret voicings like `x 5 7 7 6 5` to `base-fret 5 frets x 1 3 3 2 1`)!
   - **Comprehensive Section Header Detection & Block Wrapping**:
     - Recognizes bracketed (`[Intro]`, `[Verse 2]`, `[Guitar Solo]`), colon-terminated (`Pre-Chorus:`, `Instrumental Break:`, `Outro:`), parenthesized (`(Chorus)`), or standalone labelled section headings (case-insensitive) across:
       - **Intro / Introduction** → `{start_of_intro}`…`{end_of_intro}` (or `{start_of_part label="Intro"}`…`{end_of_part}` configurable/standard)
       - **Verse** → `{start_of_verse label="..."}`…`{end_of_verse}`
       - **Pre-Chorus / Lift** → `{start_of_part label="Pre-Chorus"}`…`{end_of_part}`
       - **Chorus / Refrain** → `{start_of_chorus label="..."}`…`{end_of_chorus}` (and detects short recall lines like `(Chorus)` / `[Chorus x2]` → `{chorus}` or `{comment: Chorus x2}`)
       - **Bridge / Middle 8** → `{start_of_bridge label="..."}`…`{end_of_bridge}`
       - **Instrumental / Solo / Break / Guitar Solo / Interlude / Turnaround** → `{start_of_part label="..."}`…`{end_of_part}`
       - **Outro / Ending / Coda / Tag** → `{start_of_outro}`…`{end_of_outro}`
     - Closes each section automatically before the next section header or end-of-file (skipping trailing blank lines cleanly).
   - **ASCII Tablature Block Detection**: Recognizes contiguous 4-to-6 line tablature staves (`e|---`, `B|---`, `G|---`, `D|---`, `A|---`, `E|---` or `A|---`..`G|---` for ukulele/bass) and wraps them in `{start_of_tab}`…`{end_of_tab}` so chords/dashes inside tabs are never corrupted by chord-over-lyric merging!
   - **Chord-Only / Instrumental Bar Line Handling**: Preserves barlines (`| G | D | Em | C |`) inside `{start_of_part}` / `{start_of_intro}` / `{start_of_outro}` cleanly as `[G]  [D]  [Em]  [C]` or `{start_of_grid}` when structured grid bars are detected.
2. **Conversion Preview & Review Dialog (`ConversionPreviewDialog`)**:
   - Before replacing the editor buffer on **Convert to ChordPro**, presents a concise review dialog showing:
     - Checkable categories: *Metadata headers found (N)*, *Chord definitions converted (N)*, *Sections wrapped (list of names)*, *Tablature blocks wrapped (N)*, and *Ambiguous lines flagged (N)*.
     - Side-by-side or toggled before/after preview so the user can uncheck any heuristic before clicking **Apply Conversion**.

### Success Criteria (Phase 3)
> **Status:** Implemented & verified, including Phase 3 hardening (`TD-15`–`TD-17`) (`flutter analyze --no-pub`: 0 issues; `flutter test --no-pub --coverage --branch-coverage`: 323/323 tests passing; `tool/check_coverage.dart`: 94.6% overall tracked branch coverage with `chordpro_editor` 93.6%, `text_to_chordpro_converter.dart` 94.5%, `conversion_preview_dialog.dart` 95.9%; `integration_test/chordpro_editor_test.dart -d windows`: 2/2 passing; `flutter build web --no-pub`: passing).

- [x] Plain-text sheets containing chord definitions, metadata headers, `Intro`, `Verse`, `Pre-Chorus`, `Chorus` (and chorus recall), `Bridge`, `Instrumental`/`Break`/`Solo`, `Outro`, structured chord grids/barlines, and ASCII tab blocks convert into valid, cleanly closed ChordPro 6.101 directives without corrupting lyrics or tab lines.
- [x] High-fret plain-text chord definitions (e.g., `B: x24442`, `A: 577655`) normalize accurately to `{define}` with valid `base-fret` and relative fret numbers.
- [x] Ambiguous lines (e.g., single-word lyrics `"A"` or `"Am"`) are never silently mangled and are reported clearly in `ConversionPreviewDialog`.
- [x] Plain-text `.txt` source remains untouched on disk; saving still writes a separate `.chopro` with overwrite confirmation.
- [x] Unit tests cover every section type, chord definition format, tab block, edge case (unclosed sections, consecutive blank lines, CRLF), and `ConversionPreviewDialog` interactions with **≥ 90%** branch coverage.

---

## 5. Phase 4 — Expanded Instrument Catalog & Alternate Tunings

### Problem Statement
`ChordInstrument` is currently a hard-coded 3-value `enum` (`guitar`, `bass`, `ukulele`) with fixed standard tunings, even though `BandMoleDatabase` already includes a seeded `instrument_tunings` table.

### Detailed Specification
1. **Data-Driven `InstrumentProfile` & `InstrumentTuning` Models**:
   - Replace rigid tuning lookup on `ChordInstrument` with `InstrumentProfile` (id, localized name, family: `fretted` vs `keyboard`, string/course count, `maxFret`, `maxSpan`, ChordPro selector alias, default tuning ID) and `InstrumentTuning` (id, instrumentId, name, `openStringMidi`, `openStringNames`, `isReentrant`, `isCustom`, optional `shortStringCapo` for 5-string banjo's 5th string).
   - **Built-in Instrument Catalog (12 popular instruments)**:
     1. **Guitar (6-string)** — Standard, Drop D, Double Drop D, DADGAD, Open G, Open D, Open E, Open C, Half-Step Down (`E♭`), Whole-Step Down (`D`), Drop C.
     2. **Guitar (7-string)** — Standard (`B-E-A-D-G-B-E`), Drop A.
     3. **Bass Guitar (4-string)** — Standard (`E-A-D-G`), Drop D, Half-Step Down, BEAD.
     4. **Bass Guitar (5-string)** — Standard (`B-E-A-D-G`), High-C (`E-A-D-G-C`).
     5. **Ukulele (Soprano / Concert / Tenor)** — Standard High-G (`G4-C4-E4-A4` re-entrant), Low-G (`G3-C4-E4-A4`), D-Tuning (`A4-D4-F#4-B4`).
     6. **Baritone Ukulele** — Standard (`D3-G3-B3-E4`).
     7. **Mandolin** — Standard (`G3-D4-A4-E5`), Cross-A (`A3-E4-A4-E5`), Sawmill (`G3-D4-G4-D5`).
     8. **Banjo (5-string)** — Open G (`G4-D3-G3-B3-D4`), Double C (`G4-C3-G3-C4-D4`), Sawmill (`G4-D3-G3-C4-D4`), Open D (`F#4-D3-F#3-A3-D4`).
     9. **Banjo (4-string Tenor / Irish)** — Jazz Tenor (`C3-G3-D4-A4`), Irish Tenor (`G2-D3-A3-E4`).
     10. **Cavaquinho / Cavaco** — Standard (`D4-G4-B4-D5`).
     11. **Irish Bouzouki** — GDAD (`G2-D3-A3-D4`), GDAE (`G2-D3-A3-E4`).
     12. **Piano / Keyboard** — Reusable `KeyboardDiagramWidget` (promoting `SongTextRenderer`'s existing keyboard renderer into a first-class interactive Charts instrument with highlighted root, intervals, and inversions!).
2. **Dynamic Voicing Generation for Any Tuning**:
   - Update `ChordChartGenerator` to accept `(InstrumentProfile, InstrumentTuning)` so **every** built-in and custom alternate tuning produces playable, ergonomically ranked voicings, fingerings, barres, and exact note/interval labels automatically.
   - Preserve curated `BuiltInChordLibrary` shapes for standard tunings (plus add curated open shapes for Drop D, DADGAD, Open G, Mandolin, Baritone Uke, 5-string Banjo, and Piano), while seamlessly falling back to dynamic generation for any custom tuning.
   - Update `FretboardDiagramPainter` to display the active tuning's string note labels cleanly at the bottom/top of the nut (and indicate 5th-string drone peg offset on 5-string banjo).
3. **Custom Tunings UI & Persistence (`bandmole.db` v3 + Backup Archive v3)**:
   - In `ChartsPanelView`: Replace the 3-item `SegmentedButton` with a compact **Instrument Selector dropdown** (grouped by family with search) + **Tuning Selector dropdown** right beside it, plus a **Manage / Add Custom Tuning** dialog (pick string count 4–7 and set each string's note & octave, e.g., `D2 A2 D3 G3 A3 D4`).
   - Persist active instrument ID, active tuning ID per instrument, and user custom tunings in `bandmole.db` (schema v3 with automatic v2 → v3 migration) and Web `SharedPreferences`.
   - Include custom tunings in Backup & Restore (`ArchiveMigrator` v2 → v3, `data/custom_tunings.json`), and preserve existing favorites (adding `tuning_id` column defaulting to `'standard'` so all existing v2 favorites migrate cleanly!).
   - Extend ChordPro conditional directive filtering (`SongFormatter`) to honor all new instrument IDs (`-mandolin`, `-banjo`, `-piano`, `-baritone-uke`, etc.) and read `{meta: tuning ...}` as a quick-switch suggestion in performance view.

### Success Criteria (Phase 4)
> **Status:** Implemented & verified (`flutter analyze --no-pub`: 0 issues; `flutter test --no-pub --coverage --branch-coverage`: 339/339 tests passing; `tool/check_coverage.dart`: 94.1% overall tracked branch coverage with `song_charts` 92.0%, `core` 97.4%, `lyrics_scroller` 93.9%, `data_transfer` 94.8%; `integration_test/song_charts_test.dart -d windows`: 1/1 passing; `integration_test/data_transfer_test.dart -d windows`: 1/1 passing; `flutter build web --no-pub`: passing JS + Wasm dry run).

- [x] All 12 instruments and their built-in alternate tunings return accurate, playable chord diagrams, voicings, and fingerings (including Piano keyboard diagrams and 5-string Banjo / re-entrant Ukulele handling).
- [x] Users can create, edit, delete, and select custom tunings; custom tunings persist across restarts in `bandmole.db` v3 (and Web `localStorage`) and round-trip cleanly through Backup & Restore (with automatic v2 → v3 migration).
- [x] Existing Guitar/Bass/Ukulele favorites migrate losslessly with `tuning_id = 'standard'`; `FretboardDiagramPainter` renders accurate string labels and mirrors cleanly in Left-handed mode for 4-, 5-, 6-, and 7-string layouts.
- [x] Unit, widget, responsive matrix (`320 px`–`2560 px`), and `integration_test/song_charts_test.dart` tests pass with **≥ 90%** branch coverage.

---

## 6. Phase 5 — Extended Chords, Inversions, Polychords, Full Names, Searchable Dropdown & Shorthand Help

### Problem Statement
Users need deeper harmonic coverage (e.g., diminished fifth `b5`, `7b5`, `9b5`, inversions, extended chords, polychords), plain-English full chord names (e.g., `F6add9` → *"F major sixth added ninth"*), a searchable chord dropdown instead of guessing syntax, and an in-app shorthand reference with copy support.

### Detailed Specification
1. **Expanded `ParsedChord` Parser & Harmony Engine**:
   - Extend `ParsedChord.parse(...)` to handle:
     - **Diminished fifth / flat-5 family**: `b5`, `-5`, `dim5` (e.g., `Cb5`, `C(b5)`), `7b5` / `7-5`, `9b5` / `9-5`, `maj7b5`, `m7b5` / `ø` / `ø7`, `dim` / `°` / `o`, `dim7` / `°7` / `o7`, `dim(maj7)`.
     - **Augmented / sharp-5 family**: `aug`, `+`, `7#5` / `7+5`, `maj7#5`, `9#5`, `7#5#9`, `7#5b9`.
     - **Extensions, additions & omissions**: `6`, `m6`, `6/9`, `6add9` *(including forgiving alias `6ad9` → canonical `6add9`)*, `m6/9`, `add2`, `add4`, `add9`, `add11`, `add13`, `sus2`, `sus4`, `7sus4`, `9sus4`, `13sus4`, `9`, `m9`, `maj9`, `11`, `m11`, `maj11`, `13`, `m13`, `maj13`, `7alt`, `7b9`, `7#9`, `7#11`, `maj7#11`, `7b13`, `5` (power chord), `(no3)`, `(no5)`.
     - **Inversions**: Explicit bass slash notes (`C/E`, `C/G`, `G7/B`, `G7/D`, `G7/F`) annotated with computed `ChordInversion` (`rootPosition`, `firstInversion`, `secondInversion`, `thirdInversion`, `slashNonChordTone`), plus an optional **Inversion Filter** chip bar (`All`, `Root`, `1st`, `2nd`, `3rd`) in `ChartsPanelView`!
     - **Polychords**: Pipe notation (`Upper|Lower`, e.g., `D|C`, `F#m|G`, `Eb|C7`) parsed into two `ParsedChord` components (`upperChord`, `lowerChord`) with lower chord pitched in the bass register and upper chord stacked above, supported in both Keyboard and Fretted generators with clear upper/lower tone labels.
2. **Full Musical Name Formatter (`ChordNameFormatter`)**:
   - Pure-Dart localized formatter producing clear, musically accurate full names displayed prominently on every chart card, popover, and dropdown item:
     - `F6add9` (or input `F6ad9`) → **"F major sixth added ninth"**
     - `Cb5` → **"C major diminished fifth (flat five)"**
     - `G7b5` → **"G dominant seventh diminished fifth"**
     - `D9b5` → **"D dominant ninth diminished fifth"**
     - `Bm7b5` → **"B half-diminished seventh"**
     - `C/E` → **"C major — 1st inversion (E bass)"**
     - `D|C` → **"D major over C major (polychord)"**
3. **Searchable Chord Dropdown / Picker (`ChordSearchDropdown`)**:
   - Accessible, keyboard-navigable searchable picker in `ChartsPanelView` (and reusable in the ChordPro Editor palette):
     - Built from a structured catalog of roots (`C`..`B`, sharps & flats) × curated chord qualities/extensions (~60+ chord types, >700 instant combinations) plus dynamic matching for arbitrary slash inversions and polychords.
     - Matches by **symbol** (`F6add9`, `G7b5`, `Bm7b5`), **shorthand alias** (`C°`, `Bø`, `F6ad9`), or **full English name** (`"diminished fifth"`, `"sixth added ninth"`, `"half-diminished"`).
     - Each dropdown row shows the canonical symbol, full musical name, and interval formula (`1 3 5 6 9`).
4. **Chord Shorthand Help & Copy Reference (`ChordShorthandHelpDialog`)**:
   - Accessible via a `?` **Chord Notation Help** button in `ChartsPanelView` (and from the ChordPro Editor):
     - Categorized, searchable reference table: *Triads*, *Diminished & Half-Diminished*, *Augmented & Altered 5ths*, *Sevenths & Sixths*, *Extended (9, 11, 13)*, *Suspended & Added*, *Inversions & Slash*, *Polychords*.
     - Each row displays: **Full Name**, **Primary Shorthand** (e.g., `dim`, `7b5`, `9b5`, `6add9`, `m7b5`), **Accepted Aliases** (`°`, `o`, `ø`, `+`), **Example** (`G7b5`), **Intervals** (`1 3 b5 b7`), a **Copy** icon (copies the shorthand or example to clipboard with snackbar feedback), and a **Try** button (loads the example directly into Charts!).

### Success Criteria (Phase 5)
> **Status:** Implemented & verified (`flutter analyze --no-pub`: 0 issues; `flutter test --no-pub --coverage --branch-coverage`: 360/360 tests passing; `tool/check_coverage.dart`: 93.8% overall tracked branch coverage with `song_charts` 91.8%, `core` 97.4%, `lyrics_scroller` 93.7%, `chordpro_editor` 93.4%; `integration_test/song_charts_test.dart -d windows`: 1/1 passing; `flutter build web --no-pub`: passing JS + Wasm dry run).

- [x] `ParsedChord` parses all listed extended, altered-5th (`b5`, `-5`, `dim5`, `7b5`, `9b5`, `maj7b5`), `6add9`/`6ad9`, diminished (`dim`, `°`, `o`, `dim7`, `°7`, `o7`, `dim(maj7)`), half-diminished (`m7b5`, `ø`, `ø7`), augmented (`aug`, `+`, `7#5`/`7+5`, `maj7#5`, `9#5`, `7#5#9`, `7#5b9`), inversion, and polychord (`|`) inputs deterministically with accurate pitch-class intervals (while keeping flat/sharp-root power chords like `Db5`/`Bb5`/`C#5` unambiguous vs `Cb5`/`Fb5`/`D(b5)`/`C(#5)`).
- [x] `ChordNameFormatter` produces accurate, localized full names for all supported chord types, inversions, and polychords, displayed on every chart result card, dropdown row, summary banner, and performance chord popover.
- [x] Searchable chord dropdown (`ChordSearchDropdown` backed by `ChordCatalog` with >950 combinations plus dynamic slash/polychord entries) filters instantaneously by symbol, alias, or full name and supports keyboard navigation (`ArrowDown`/`ArrowUp`/`Enter`/`Esc`).
- [x] `ChordShorthandHelpDialog` displays categorized shorthands with working **Copy** and **Try** (or **Insert** in the ChordPro Editor) actions.
- [x] Unit tests (`phase_5_harmony_and_catalog_test.dart`) cover ≥ 100 chord/inversion/polychord/full-name/catalog cases; widget tests (`phase_5_charts_ui_test.dart`) and `integration_test/song_charts_test.dart` cover dropdown search, inversion filtering, polychords, and shorthand copy/try with **≥ 90%** branch coverage across all 10 tracked areas.

---

## 7. Phase 6 — Music Theory Studio (Scales, Modes, Circle of Fifths) & Guitar Licks

### Problem Statement
Musicians learning songs, improvising solos, or transposing keys need integrated offline access to scales, modes, key signatures (Circle of Fifths), and practical genre licks—all synchronized with their active instrument, alternate tuning, and left-handed setting.

### Detailed Specification
1. **Navigation & Layout**:
   - Add clean sub-navigation inside the **Charts / Theory** area (compact segmented switcher: **Chords** | **Scales & Modes** | **Circle of Fifths** | **Licks**) so `MainView`'s top-level tab count stays uncluttered on phones while giving 1-tap access on all screen sizes.
2. **Scales & Modes (`ScaleLibrary`, `ScaleFretboardWidget`)**:
   - **Scale Families**:
     - **Diatonic & Core**: Major (Ionian), Natural Minor (Aeolian), Harmonic Minor, Melodic Minor (jazz ascending), Major Pentatonic, Minor Pentatonic, Minor Blues, Major Blues.
     - **Modes (all 7 Major modes + Harmonic/Melodic Minor modes)**: Ionian, Dorian, Phrygian, Lydian, Mixolydian, Aeolian, Locrian; Phrygian Dominant, Lydian Dominant, Altered (Super Locrian), Dorian ♭2, Lydian Augmented.
     - **Synthetic & World Scales**: Whole Tone, Diminished (Whole-Half & Half-Whole), Augmented, Double Harmonic Major (Byzantine), Hungarian Minor, Neapolitan Major & Minor, Enigmatic, Prometheus, Hirajoshi, In-Sen.
   - **Interactive Controls**:
     - Root selector (`C`..`B` with enharmonic toggle) + Scale/Mode searchable dropdown.
     - **Parallel vs. Relative Mode Toggle** (shows parent key signature, characteristic interval badges such as `#4` for Lydian or `♮6` for Dorian, and mood/genre notes).
     - **Multi-Instrument Visualization**:
       - Horizontal full-neck fretboard diagram (frets `0–15` with root notes highlighted in primary color, characteristic/blue notes highlighted in secondary color, toggleable **Note Names** vs **Scale Degrees** `1 b3 4 b5 5 b7`, optional **Position Box** filter `Full Neck` / `Box 1–5`, honoring active **Instrument**, **Alternate Tuning**, and **Left-Handed** mode!).
       - Piano keyboard scale strip when Piano is selected.
     - **Diatonic Chords Bar**: Lists all 7 diatonic triads & seventh chords built from the active scale/mode—tapping any chord jumps straight to its diagram in **Chords**!
3. **Interactive Key Signatures & Circle of Fifths (`CircleOfFifthsWidget`)**:
   - Custom-painted interactive **Circle of Fifths** (`CustomPainter` with polar hit-testing + keyboard focus traversal for each key):
     - Outer ring: 12 Major keys (`C, G, D, A, E, B/C♭, F#/G♭, D♭/C#, A♭, E♭, B♭, F`).
     - Inner ring: 12 Relative Minor keys (`Am, Em, Bm, F#m, C#m, G#m/A♭m, D#m/E♭m, B♭m/A#m, Fm, Cm, Gm, Dm`).
     - Center / side detail card:
       - Key signature sharp/flat count and exact accidentals (`F#, C#, G#` or `B♭, E♭`) with a clean vector treble/bass clef key-signature glyph.
       - Active key's **7 diatonic chords** (`I, ii, iii, IV, V, vi, vii°` for Major; `i, ii°, III, iv, v/V, VI, VII` for Minor)—tapping any chord opens its chart.
       - Closely related modulation keys (dominant, subdominant, relative minor/major, parallel minor/major) highlighted on the wheel.
       - Common chord progressions (`I–V–vi–IV`, `ii–V–I`, `I–IV–V`, `i–VI–III–VII`) rendered in the selected key.
       - **Sync with Open Song**: One-tap button to jump the wheel to the active song's `{key}` (accounting for current transposition!).
4. **Guitar Licks Library (`LickRepository`, `LicksPanelView`)**:
   - Curated offline catalog seeded in `bandmole.db` v3 (`guitar_licks`, `favorite_licks`; Web fallback in-memory + `SharedPreferences` favorites) with **40+ practical, musical licks** across styles:
     - **Styles**: Rock, Blues (12-bar turnarounds, BB box, pentatonic bends), Jazz (`ii–V–I` lines, arpeggio enclosures), Country (chicken pickin', hybrid double-stops), Funk (syncopated 9th/13th rhythm chops), Acoustic/Folk (walk-ups/walk-downs), Metal/Hard Rock.
     - **Metadata per lick**: Title, style tag, difficulty (`Beginner`, `Intermediate`, `Advanced`), default key, suggested tempo, underlying scale/mode & chord context (clickable to open in **Scales & Modes**!), and structured fret/string tab events (with technique markers: `h` hammer-on, `p` pull-off, `b` bend, `r` release, `/` slide up, `\` slide down, `~` vibrato).
   - **Interactive Features**:
     - Filter by style, difficulty, search keyword, or **Favorites only**.
     - **Instant Key Transposition** (`-6` to `+6` semitones or pick target key): automatically shifts tab frets cleanly onto playable neck positions and updates the displayed key/scale!
     - **User Custom Licks**: Users can create, edit, favorite, and back up their own custom licks (portable in Backup & Restore archive v3).
     - **Insert into Song**: One-tap **Copy as `{start_of_tab}`** to paste any transposed lick directly into the ChordPro Editor.

### Success Criteria (Phase 6 — Verified & Complete)
- [x] Scales & Modes engine (`ScaleLibrary`, `ScaleFretboardWidget`, `ScalesModesView`) computes exact enharmonically spelled notes, canonical Circle-of-Fifths parent major keys (`C Dorian` → `Bb Major`), interval formulas, diatonic triads & 7th chords, and full-neck (`0..15`) / Box 1–5 fretboard & Piano keyboard positions for all 32 major, minor, modal, and synthetic/world scales across all 12 instruments, 33+ alternate/custom tunings, 5-string banjo short drone 5th-fret peg alignment, and Left-handed mirroring.
- [x] Interactive Circle of Fifths (`CircleOfFifths`, `CircleOfFifthsView`, `CircleOfFifthsPainter`, `KeySignatureStaffPainter`) renders cleanly across phone (`320 px`), landscape (`640×360`), and desktop (`2560 px`), supports polar tap hit-testing and keyboard sector/ring chips, displays pure vector treble key-signature staves (zero font-dependent Unicode tofu), enharmonic spelling toggles (`B/Cb`, `F#/Gb`, `Db/C#`), clickable 7 diatonic chords, closely related modulation keys, and progressions, and syncs with the open song's transposed `{key}` and enharmonic spelling via **Sync with Open Song**.
- [x] Guitar Licks library (`GuitarLick`, `BuiltInGuitarLicks` with 42 curated licks across 7 styles, `SqliteGuitarLickRepository` / `SharedPreferencesGuitarLickRepository`, `LicksPanelView`, `CustomLickDialog`, `LickTabHelpDialog`) displays styled, transposable (`-6..+6`) TAB with technique markers and an interactive TAB symbols help dialog, style/difficulty/search/favorite filters, live import refresh and dismissible error banners, clickable **View scale** jump (propagating flat spelling), user custom lick CRUD in `bandmole.db` v4 (`guitar_licks`, `favorite_licks` with lossless v3 → v4 migration), strictly validated portable Backup & Restore archive v4 (`DataTransferCategory.customLicks`, `data/custom_licks.json`, automatic v1 → v2 → v3 → v4 migration, conflict resolution & atomic rollback), and one-tap `{start_of_tab}` copy export.
- [x] All theory & lick views work 100% offline, respect Left-handed mode and `Ctrl+F` per-mode search routing, compile cleanly for Web (JS + Wasm dry run), and pass unit (`phase_6_theory_and_licks_test.dart`), widget (`phase_6_theory_ui_test.dart`), and Windows desktop integration (`integration_test/song_charts_test.dart`, `integration_test/data_transfer_test.dart`) suites with **0 analyzer issues**, **372/372** unit/widget tests passing, and **93.4%** overall tracked branch coverage (`5304/5679`, `song_charts` at **91.5%**, all 10 areas **91.5%–100.0%**).

---

## 8. Phase 7 — Find & Import ChordPro Files Online

### Problem Statement
Musicians want to discover free ChordPro charts online (such as OzBCoz's guitar and ukulele songbooks), search by song/artist/instrument, preview candidate files before committing, and import chosen files cleanly into a folder inside their song library.

### Legal, Network & Offline-First Principles
- **Offline-first invariant**: Online discovery never blocks local library, performance, editing, or gig workflows; when offline, cached catalog indexes remain browsable and a clear offline notice is shown.
- **Respectful & legally clean access**:
  - Uses BandMole's `RequestRateLimiter` (`>= 1000 ms` minimum spacing, `Retry-After` handling, polite `User-Agent` on native, Fetch-compliant headers on Web).
  - Never circumvents paywalls, logins, or anti-bot protections.
  - Clearly displays source attribution and license/terms links for every candidate.

### Curated Free ChordPro Sources & Pluggable Adapter Design
Because most free ChordPro repositories differ in structure (for example, **OzBCoz** `https://ozbcoz.com/Songs/cp/index.php?instr=guitar` provides free public `.pro` downloads via an HTML index rather than a JSON REST API, whereas open community songbooks on GitHub expose structured raw trees), BandMole should implement a **pluggable `ChordProDiscoverySource` interface** with three concrete adapters:

1. **`OzBCozDiscoverySource`** *(Built-in community archive)*:
   - Fetches and locally caches (24-hour TTL in `bandmole.db` `discovery_catalog_cache`) the public song index pages for supported instruments (`https://ozbcoz.com/Songs/cp/index.php?instr=guitar`, `?instr=ukulele`, `?instr=baritone`, etc.).
   - Parses song title, artist, instrument tag, and direct `.pro`/ChordPro download URL locally so searches are instant and generate minimal server load (zero request-per-keystroke!).
   - Fetches the individual `.pro` file on-demand only when the user selects a candidate to preview.
   - *(Note on Web CORS: if browser CORS blocks direct cross-origin fetches to third-party HTML sites, `Web` surfaces a clear "Open in browser / Paste URL or Import file" fallback—matching `PTD-01` MusicBrainz Web principles!)*
2. **`GitHubChordProDiscoverySource`** *(Open public-domain & CC repositories)*:
   - Queries curated public-domain / Creative Commons ChordPro GitHub repositories (e.g., traditional folk, hymns, carols, or user-added GitHub `owner/repo` sources) via GitHub's public Trees/Raw API with ETag caching.
3. **`CustomCatalogAndUrlSource`** *(User-extensible, future-proof)*:
   - Lets users configure custom JSON catalog manifest URLs in Preferences (simple schema: `{ "name": "...", "songs": [{ "title", "artist", "instrument", "url", "format" }] }`) OR paste any direct `.cho`/`.pro`/`.chordpro` URL to preview and import!

### User Workflow & UI (`/discover` Route)
1. **Entry point**: **Find Songs Online** button in `MainView`'s top toolbar / overflow menu (disabled during active Set Mode).
2. **Search Bar & Filters**:
   - Inputs: **Song title / keyword**, **Artist** (optional), **Instrument** dropdown (`Any`, `Guitar`, `Ukulele`, `Baritone Ukulele`, `Bass`, etc.), and **Source** filter (`All Sources`, `OzBCoz`, `Public Domain / GitHub`, `Custom`).
   - Quick **Import from URL** action for direct `.pro`/`.cho` links.
3. **Candidate Results List**:
   - Displays matching candidate rows with Title, Artist, Instrument badge, Source badge, and format (`.pro`/`.cho`).
   - Selecting a candidate loads it into the **Preview Pane** (split-pane on wide screens `>= 960 px`, full-screen sheet/step on narrow screens).
4. **Live Preview & Hygiene Check**:
   - Renders the candidate via `SongTextRenderer` (with a **Formatted Preview / Raw Source** toggle) so the user verifies chord alignment and quality before importing.
   - Automatically runs Phase 1 `TextCompatibilityScanner` and offers a one-click **"Clean portability issues on import"** checkbox if smart quotes, Windows-1252 characters, or broken delimiters are detected!
   - Displays source attribution and a link to open the original page.
5. **Safe Folder-Targeted Import**:
   - User picks the destination folder inside their configured song library root via a **Library Subfolder Picker** (lists existing subfolders + option to **Create new subfolder**), edits the filename if desired (sanitized via `ArchivePathValidator` to block path traversal), and clicks **Import to Library**.
   - If the target file already exists, shows `OverwriteFileDialog` (Overwrite / Rename / Cancel).
   - Writes through `ChordProSongStore` (works identically across Windows, Linux, Android SAF with `createSubfolders: true`, macOS/iOS bookmarks, and Web `WebSongLibraryStore`!).
   - Immediately refreshes `MainView`'s song list and gig broken links (`dataTransferImportRevisionProvider` / `_refreshSongs`) and offers **Open Song** or **Open in Editor**.

### Success Criteria (Phase 7 — Verified & Complete)
> **Status:** Implemented & verified, including Phase 7 hardening (`TD-39`–`TD-46`) (`flutter analyze --no-pub`: 0 issues; `flutter test --no-pub --coverage --branch-coverage`: 384/384 tests passing; `dart run tool/check_coverage.dart`: 93.0% overall tracked branch coverage (`5834/6273`) across all 11 tracked areas with `song_discovery` at 90.0% (`470/522`) and `data_transfer` at 93.5% (`673/720`); `integration_test/song_discovery_test.dart -d windows`: 1/1 passing; `integration_test/data_transfer_test.dart -d windows`: 1/1 passing; `flutter build web --no-pub`: passing JS + Wasm dry run).

- [x] Pluggable `ChordProDiscoverySource` contract supports `OzBCozDiscoverySource`, `GitHubChordProDiscoverySource`, and `CustomCatalogAndUrlSource` with mocked HTTP unit tests (`song_discovery_domain_and_adapters_test.dart`) covering HTML/JSON/Trees parsing, `>= 1000 ms` rate limiting, ETag/24h caching, 404/429/503 `Retry-After`/timeout/CORS classification, size caps, and malformed HTML/JSON resilience.
- [x] Users can search by title, artist, instrument, and source on `/discover` (`SongDiscoveryView`), import direct `.pro`/`.cho`/`.chopro`/`.chordpro` URLs, inspect candidate lists, preview both rendered ChordPro (`SongTextRenderer`) and raw source across wide split-pane (`>= 960 px`) and narrow (`< 960 px`) viewports, optionally apply Phase 1 `TextCompatibilityScanner` portability cleanup, choose or create a subfolder inside their song library, and save with overwrite/rename & `ArchivePathValidator` path-traversal protection.
- [x] Imported songs save via `ChordProSongStore` (`relativeDirectory` + `createSubfolders` across desktop IO, Android SAF, and Web `WebSongLibraryStore`), refresh the Songs panel and gig broken links immediately, offer **Open Song** and **Open in Editor**, and never mutate files if the user cancels.
- [x] Offline mode degrades gracefully with `bandmole.db` v5 (`discovery_catalog_cache`, `discovery_custom_sources`; Web `SharedPreferences` fallback) stale-cache browsing and clear status banners without blocking any core app feature, plus custom source & cache management in `PreferenceView` (`DiscoveryPreferencesCard`).
- [x] Unit, widget (`song_discovery_ui_test.dart`), and mocked-HTTP Windows desktop integration (`integration_test/song_discovery_test.dart`) tests pass with **≥ 90%** branch coverage across all 11 tracked areas.

---

## 9. Phase 8 — Additional Recommended Musician & Stage Enhancements

Beyond the requested features (including Scales, Modes, and Circle of Fifths in Phase 6), the following high-value additions align tightly with BandMole's offline-first rehearsal and live-performance mission:

| Enhancement | Musician Value | Integration Point & Scope |
| --- | --- | --- |
| **1. Capo Calculator & Transposition Sync** | Shows played chord shapes vs. sounding pitch (e.g., *"Sounding B♭ → Capo 3, play G shapes"*), suggests easiest open-chord capo positions for any song, and syncs `{capo}` with `SongView` and `ChartsPanelView`. | Pure-Dart `CapoAdvisor` + compact popover button beside `KEY` controls in `SongView`. |
| **2. Silent Visual Stage Metronome (with Optional Click)** | Reads `{tempo}` and `{time}` from the active song to flash a clean, stage-friendly beat pulse (accented beat 1) for band count-ins without needing external metronome apps. | Compact bar in `SongView` header; 100% offline, zero required audio hardware. |
| **3. PDF Song & Gig Setlist Export / Print** | Exports a single ChordPro song or an entire Gig setlist (with cover page, set dividers, page numbers, and chord diagrams) to a portable `.pdf` for printing or sharing with bandmates. | Pure-Dart PDF layout engine reusing `SongFormatter` + `FretboardDiagramPainter` geometry, exported via `file_picker` / Web Blob download. |
| **4. Bluetooth Stage Foot-Pedal Support** | Hands-free scroll start/stop, jump-to-next/previous gig song, and page nudging using standard HID Bluetooth pedals (AirTurn, PageFlip, Donner) via configurable keyboard bindings (`PageDown`, `PageUp`, `Space`, `ArrowRight`/`Left`). | Configurable key-binding card in `PreferenceView` (`app_settings`), wired into `SongView` `CallbackShortcuts`. |
| **5. Offline Audio Preview for Chords, Scales & Licks** | Lets musicians *hear* an unfamiliar altered chord (`G7b5`), polychord (`D|C`), synthetic scale, or blues lick offline using lightweight synthesized plucked-string / piano audio. | Optional "Play" icon on `ChordDiagramWidget`, `ScaleFretboardWidget`, and `LicksPanelView` (gracefully disabled if audio backend unavailable). |
| **6. Confirmed Song Deletion & Filename-Heuristic Relinking (`TD-02`)** | Closes the last two deferred requirement parity items in [tech_debt.md](tech_debt.md): confirmed deletion of songs from the Songs panel (leaving gig references as broken links) and automatic relink suggestions when files are moved or renamed. | `MainView` context action + `GigLoadValidator` heuristic matcher with explicit user confirmation for ambiguous matches. |

### Success Criteria (Phase 8)
- [ ] Each selected Phase 8 capability ships behind clean domain/data/presentation boundaries, stays 100% offline-capable, adds generated English localization strings (never localizing song content), respects responsive layouts (`320 px`–`2560 px`), and maintains **≥ 90% branch coverage** across all tracked areas.

---

## 10. Cross-Phase Engineering & Quality Gates

Every phase above must satisfy these standing repository invariants before being marked complete:

1. **Offline-First & Cross-Platform**: Zero unconditional `dart:io` imports in shared code; `flutter build web --no-pub` (JS + Wasm dry run), `flutter build apk --debug`, `flutter build linux --debug`, and Windows builds remain green.
2. **Schema & Backup Portability**: Any `bandmole.db` schema upgrade (`v2 → v3`) must include an idempotent `onUpgrade` migration test and a corresponding `ArchiveMigrator` version bump so older `.zip` backups restore losslessly.
3. **Localization & Song Fidelity**: All new UI strings live in `lib/l10n/app_en.arb` + `app_localizations_fallback.dart`; song lyrics, chord annotations, and user-authored labels are never localized or silently altered without user confirmation.
4. **Testing & Coverage Gate**: `dart analyze` reports **0 issues**, all unit/widget/responsive tests pass, `dart run tool/check_coverage.dart` enforces **≥ 90.0%** branch coverage across every tracked area (adding any new feature modules such as `song_discovery` to `tool/check_coverage.dart`), and desktop integration suites verify end-to-end workflows.
