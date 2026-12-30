// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'BandMole';

  @override
  String get preferences => 'Preferences';

  @override
  String get chooseSongLibraryFolder => 'Choose song library folder';

  @override
  String get refreshSongLibrary => 'Refresh song library';

  @override
  String songLibraryRefreshed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs',
      one: '1 song',
    );
    return 'Song library refreshed ($_temp0).';
  }

  @override
  String get selectSongLibraryFolder => 'Select song library folder';

  @override
  String get searchSongsAndFolders => 'Search songs and folders';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get caseSensitiveSearchOn => 'Case-sensitive search on';

  @override
  String get caseSensitiveSearchOff => 'Case-sensitive search off';

  @override
  String get selectSongToView => 'Select a song to view it here.';

  @override
  String get noMatchingSongsOrFolders => 'No matching songs or folders.';

  @override
  String get noSongsFound => 'No songs found.';

  @override
  String get noLibrarySelected => 'No library selected';

  @override
  String rootLabel(String path) {
    return 'Root: $path';
  }

  @override
  String get songsTab => 'Songs';

  @override
  String get songTab => 'Song';

  @override
  String get songSelectionUnsupported =>
      'Song selection is not supported on this platform.';

  @override
  String get unableToLoadSong => 'Unable to load song.';

  @override
  String get noSongSelected => 'No song selected.';

  @override
  String get encodingIssues =>
      'Song contents has encoding issues. Please review.';

  @override
  String get libraryUnavailable =>
      'The song library is unavailable. Choose it again.';

  @override
  String get decreaseTextFontSize => 'Decrease text font size';

  @override
  String get increaseTextFontSize => 'Increase text font size';

  @override
  String get transposeDown => 'Transpose down one semitone';

  @override
  String get resetTransposition => 'Reset transposition';

  @override
  String get transposeUp => 'Transpose up one semitone';

  @override
  String get goToStart => 'Go to start';

  @override
  String get stopScrolling => 'Stop scrolling';

  @override
  String get startScrolling => 'Start scrolling';

  @override
  String get goToEnd => 'Go to end';

  @override
  String get decreaseScrollSpeed => 'Decrease scroll speed';

  @override
  String get increaseScrollSpeed => 'Increase scroll speed';

  @override
  String get textFontSize => 'Text font size';

  @override
  String get transposeSemitones => 'Transpose semitones';

  @override
  String get scrollSpeed => 'Scroll speed';

  @override
  String get gigsTab => 'Gigs';

  @override
  String get gigs => 'Gigs';

  @override
  String get selectGig => 'Select Gig';

  @override
  String get createGig => 'Create Gig';

  @override
  String get editGig => 'Edit Gig';

  @override
  String get deleteGig => 'Delete Gig';

  @override
  String get deleteGigConfirmation =>
      'Are you sure you want to delete this gig? Song files will remain untouched.';

  @override
  String get gigTitle => 'Gig Title';

  @override
  String get gigTitleRequired => 'Gig title is required';

  @override
  String get gigDate => 'Date';

  @override
  String get gigVenue => 'Venue';

  @override
  String get gigNotes => 'Notes';

  @override
  String get gigStartTime => 'Start Time';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get sets => 'Sets';

  @override
  String get addSet => 'Add Set';

  @override
  String get renameSet => 'Rename Set';

  @override
  String get deleteSet => 'Delete Set';

  @override
  String get setTitle => 'Set Title';

  @override
  String get setTitleRequired => 'Set title is required';

  @override
  String setNumber(int number) {
    return 'Set $number';
  }

  @override
  String get noGigsFound => 'No gigs found. Create one to get started.';

  @override
  String get noSetsInGig => 'No sets in this gig.';

  @override
  String get emptySetDropSongsHere =>
      'Empty set. Drop songs here or select from Songs panel.';

  @override
  String get addToSet => 'Add to Set';

  @override
  String get addToCurrentSet => 'Add to current set';

  @override
  String get relinkSong => 'Re-link Song';

  @override
  String get removeSong => 'Remove Song';

  @override
  String get moveSongUp => 'Move song up';

  @override
  String get moveSongDown => 'Move song down';

  @override
  String get moveSetUp => 'Move set up';

  @override
  String get moveSetDown => 'Move set down';

  @override
  String brokenSongTooltip(String path) {
    return 'Song file missing from disk: $path';
  }

  @override
  String get duplicateGigTitle => 'A gig with this title already exists.';

  @override
  String get duplicateSetTitle =>
      'A set with this title already exists in this gig.';

  @override
  String get duplicateSongInGig => 'This song is already in this gig.';

  @override
  String get gigMustHaveAtLeastOneSet => 'A gig must contain at least one set.';

  @override
  String get nextSong => 'Next song';

  @override
  String get previousSong => 'Previous song';

  @override
  String get closeSet => 'Close set';

  @override
  String get unsupportedSongFile => 'The song file type is not supported.';

  @override
  String get setNotFound => 'Set not found in this gig.';

  @override
  String get editorTitle => 'ChordPro Editor';

  @override
  String get editorNewSong => 'New ChordPro song';

  @override
  String get editorEditSong => 'Edit ChordPro song';

  @override
  String get editorConvertSong => 'Convert text song to ChordPro';

  @override
  String get editorClose => 'Close editor';

  @override
  String get editorSource => 'ChordPro source';

  @override
  String get editorPreview => 'Preview';

  @override
  String get editorOutline => 'Outline';

  @override
  String get editorFilename => 'Song filename';

  @override
  String get editorConvert => 'Convert to ChordPro';

  @override
  String get editorHint =>
      'Place the cursor, then tap or drag a chord or directive into the editor.';

  @override
  String get editorDismiss => 'Dismiss';

  @override
  String get editorCustomDirective => 'Custom directive';

  @override
  String get editorCustomName => 'Name';

  @override
  String get editorAdd => 'Add';

  @override
  String get editorInvalidCustomName => 'Use a new lowercase directive name.';

  @override
  String get editorConvertBeforeSave =>
      'Choose Convert before saving a text song.';

  @override
  String get editorSongSaved => 'Song saved.';

  @override
  String get editorUnsavedChanges => 'Unsaved changes';

  @override
  String get editorSaveBeforeLeaving =>
      'Save changes before leaving the editor?';

  @override
  String get editorDiscard => 'Discard';

  @override
  String editorSaveFailed(String error) {
    return 'Unable to save song: $error';
  }

  @override
  String editorLine(int number) {
    return 'Line $number';
  }

  @override
  String get editorChords => 'Chords';

  @override
  String get editorDirectives => 'Directives';

  @override
  String get editorCustomChord => 'Custom chord';

  @override
  String get editorChordName => 'Chord';

  @override
  String get editorInvalidChord => 'Enter a chord name.';

  @override
  String get editorScopeGlobal => 'Global (all songs)';

  @override
  String get editorScopeSong => 'This song only';

  @override
  String get editorDuplicateCustomDirective =>
      'A directive with this name already exists.';

  @override
  String get editorDeleteCustomDirective => 'Remove custom directive';

  @override
  String get editorReadOnlyBeforeConvert =>
      'Plain-text source is read-only until you choose Convert to ChordPro.';

  @override
  String get editorOverwriteTitle => 'Overwrite existing file?';

  @override
  String editorOverwriteMessage(String path) {
    return '\"$path\" already exists. Do you want to overwrite it?';
  }

  @override
  String get editorOverwrite => 'Overwrite';

  @override
  String get editorInvalidFilename => 'Enter a valid song filename.';

  @override
  String get editorOutsideLibrary =>
      'Song must be inside the selected library.';

  @override
  String get editorFolderUnavailable =>
      'The destination song folder is unavailable.';

  @override
  String get editorWritePermissionRequired =>
      'Write permission is required. Choose the song library folder again.';

  @override
  String get editorMoveSectionUp => 'Move section up';

  @override
  String get editorMoveSectionDown => 'Move section down';

  @override
  String editorConversionAmbiguous(int count) {
    return 'Converted with $count line(s) left unchanged for review.';
  }

  @override
  String get metaKey => 'Key';

  @override
  String get metaCapo => 'Capo';

  @override
  String get metaArtist => 'Artist';

  @override
  String get metaAlbum => 'Album';

  @override
  String get metaYear => 'Year';

  @override
  String get metaComposer => 'Composer';

  @override
  String get metaLyricist => 'Lyricist';

  @override
  String get metaArranger => 'Arranger';

  @override
  String get metaTempo => 'Tempo';

  @override
  String get metaTime => 'Time';

  @override
  String get metaDuration => 'Duration';

  @override
  String get sectionVerse => 'Verse';

  @override
  String get sectionChorus => 'Chorus';

  @override
  String get sectionBridge => 'Bridge';

  @override
  String get sectionIntro => 'Intro';

  @override
  String get sectionOutro => 'Outro';

  @override
  String get sectionTab => 'Tab';

  @override
  String get sectionGrid => 'Grid';

  @override
  String get chartsTab => 'Music Theory Studio';

  @override
  String get chartsTitle => 'Music Theory Studio';

  @override
  String get chartsSearchHint => 'Search chord (e.g. C, F#m7, D/F#, G7#9)';

  @override
  String get chartsClearSearch => 'Clear chord search';

  @override
  String get chartsInstrumentGuitar => 'Guitar';

  @override
  String get chartsInstrumentBass => 'Bass Guitar';

  @override
  String get chartsInstrumentUkulele => 'Ukulele';

  @override
  String get chartsAspectAll => 'All';

  @override
  String get chartsAspectDiagrams => 'Diagrams';

  @override
  String get chartsAspectVoicings => 'Voicings';

  @override
  String get chartsAspectFingerings => 'Fingerings';

  @override
  String get chartsFavorites => 'Favorites';

  @override
  String chartsFavoritesCount(int count) {
    return 'Favorites ($count)';
  }

  @override
  String get chartsSaveFavorite => 'Save to favorites';

  @override
  String get chartsRemoveFavorite => 'Remove from favorites';

  @override
  String get chartsSourceBuiltIn => 'Built-in';

  @override
  String get chartsSourceGenerated => 'Generated';

  @override
  String get chartsDifficultyEasy => 'Easy';

  @override
  String get chartsDifficultyIntermediate => 'Intermediate';

  @override
  String get chartsDifficultyAdvanced => 'Advanced';

  @override
  String chartsConfidence(int percent) {
    return '$percent% match';
  }

  @override
  String get chartsVoicingNotes => 'Notes';

  @override
  String get chartsVoicingIntervals => 'Intervals';

  @override
  String get chartsFretsLabel => 'Frets';

  @override
  String get chartsFingersLabel => 'Fingers';

  @override
  String chartsBaseFretLabel(int fret) {
    return 'Fret $fret';
  }

  @override
  String get chartsCopyChordPro => 'Copy ChordPro define';

  @override
  String get chartsCopiedChordPro => 'Copied ChordPro definition.';

  @override
  String get chartsStarterHeading => 'Popular chords';

  @override
  String chartsResultsSummary(int count, String chord) {
    return '$count chart(s) for $chord';
  }

  @override
  String get chartsInvalidQuery =>
      'Enter a valid chord name such as C, F#m7, D/F#, or G7#9.';

  @override
  String chartsNoResults(String chord, String instrument) {
    return 'No playable charts found for \"$chord\" on $instrument.';
  }

  @override
  String chartsNoFavorites(String instrument) {
    return 'No favorite charts saved for $instrument yet.';
  }

  @override
  String chartsStringTuning(String tuning) {
    return 'Tuning: $tuning';
  }

  @override
  String chartsBarreLabel(int fret) {
    return 'Barre fret $fret';
  }

  @override
  String chartsFretSpanLabel(int span) {
    return 'Span: $span fret(s)';
  }

  @override
  String get chartsLeftHanded => 'Left-handed';

  @override
  String get chartsAllInstruments => 'All instruments';

  @override
  String get chartsShowAllVoicings => 'All voicings';

  @override
  String get chartsInsertDefine => 'Insert ChordPro define';

  @override
  String get chartsLoadFavoritesError =>
      'Unable to load saved favorite charts.';

  @override
  String get chartsSaveFavoriteError => 'Unable to update favorite chart.';

  @override
  String get chartsOpenPicker => 'Chord charts';

  @override
  String get chartsClose => 'Close';

  @override
  String get chartsVoicingOpen => 'Open';

  @override
  String get chartsVoicingOpenRock => 'Open rock';

  @override
  String get chartsVoicingOpenSlash => 'Open slash';

  @override
  String get chartsVoicingCompactOpen => 'Compact open';

  @override
  String get chartsVoicingBarre => 'Barre';

  @override
  String chartsVoicingBarreAtFret(int fret) {
    return 'Barre (fret $fret)';
  }

  @override
  String chartsVoicingSlashAtFret(int fret) {
    return 'Slash voicing (fret $fret)';
  }

  @override
  String chartsVoicingInversionAtFret(int fret) {
    return 'Inversion (fret $fret)';
  }

  @override
  String get chartsVoicingOpenVoicing => 'Open voicing';

  @override
  String chartsVoicingPosition(int fret) {
    return 'Position $fret';
  }

  @override
  String chartsVoicingWithFret(String label, int fret) {
    return '$label (fret $fret)';
  }

  @override
  String relinkBrokenLinkLabel(String path) {
    return 'Current broken link:\n$path';
  }

  @override
  String get relinkTargetPathLabel => 'Target Song Relative Path';

  @override
  String get relinkSelectFromLibrary => 'Or select from current library:';

  @override
  String libraryScanWarnings(int count) {
    return 'Some library paths could not be read ($count).';
  }

  @override
  String get metadataTitle => 'Import Metadata';

  @override
  String get metadataOpenAction => 'Import metadata';

  @override
  String get metadataSearchSection => 'MusicBrainz Search';

  @override
  String get metadataReviewSection => 'Review Changes';

  @override
  String get metadataSearchTitleLabel => 'Song title';

  @override
  String get metadataSearchArtistLabel => 'Artist';

  @override
  String get metadataSearchReleaseLabel => 'Release / album (optional)';

  @override
  String get metadataSearchButton => 'Search MusicBrainz';

  @override
  String get metadataRefreshButton => 'Refresh';

  @override
  String get metadataUseFilenameButton => 'Fill from filename';

  @override
  String get metadataAttribution =>
      'Metadata provided by MusicBrainz (musicbrainz.org).';

  @override
  String get metadataCachedNotice => 'Loaded from local offline cache.';

  @override
  String get metadataOfflineNotice =>
      'You appear to be offline or MusicBrainz is unreachable. Core workflows remain available.';

  @override
  String metadataLookupError(String error) {
    return 'Metadata lookup failed: $error';
  }

  @override
  String get metadataNoMatchMessage =>
      'No confident MusicBrainz match was found.';

  @override
  String get metadataNoMatchManualHint =>
      'You can still enter or edit metadata fields manually below before applying.';

  @override
  String get metadataNoMatchDisabledHint =>
      'Manual editing on no-match is disabled in Metadata Preferences.';

  @override
  String metadataCandidatesHeading(int count) {
    return 'Matches ($count)';
  }

  @override
  String metadataMatchScore(int score) {
    return '$score% score';
  }

  @override
  String get metadataReleaseLabel => 'Release';

  @override
  String metadataCurrentValue(String value) {
    return 'Current: $value';
  }

  @override
  String get metadataCurrentMissing => 'Current: (missing)';

  @override
  String get metadataOverwriteBadge => 'Overwrite existing';

  @override
  String get metadataFillMissingBadge => 'Fill missing';

  @override
  String get metadataOverwriteAllToggle => 'Allow overwriting existing fields';

  @override
  String get metadataSelectMissingOnly => 'Missing fields only';

  @override
  String get metadataMultiValueHint =>
      'Separate multiple names with commas or new lines (saved as repeated directives).';

  @override
  String get metadataApplyButton => 'Apply Selected Metadata';

  @override
  String metadataAppliedMessage(int count) {
    return 'Applied $count metadata field(s).';
  }

  @override
  String get metadataNoFieldsSelected =>
      'Select at least one metadata field to apply.';

  @override
  String get metadataFieldTitle => 'Title';

  @override
  String get metadataPrefsHeading => 'Metadata Lookup (MusicBrainz)';

  @override
  String get metadataPrefsFilenameMatching => 'Filename matching';

  @override
  String get metadataPrefsFilenameMatchingSubtitle =>
      'Pre-fill search terms from the song filename.';

  @override
  String get metadataPrefsAutomaticLookup => 'Automatic lookup';

  @override
  String get metadataPrefsAutomaticLookupSubtitle =>
      'Automatically query MusicBrainz when opening metadata import.';

  @override
  String get metadataPrefsReleaseSelection => 'Multiple release selection';

  @override
  String get metadataPrefsReleaseAsk => 'Ask me (show release selector)';

  @override
  String get metadataPrefsReleaseEarliest =>
      'Automatically pick earliest release';

  @override
  String get metadataPrefsReleaseBest =>
      'Automatically pick best official match';

  @override
  String get metadataPrefsNoMatchBehavior => 'When no confident match is found';

  @override
  String get metadataPrefsNoMatchManual => 'Allow manual editing in review';

  @override
  String get metadataPrefsNoMatchMessageOnly => 'Show no-match message only';

  @override
  String get metadataPrefsClearCache => 'Clear metadata cache';

  @override
  String get metadataPrefsCacheCleared => 'Metadata lookup cache cleared.';

  @override
  String get themePreferencesHeading => 'Appearance Theme';

  @override
  String get themeGreenLight => 'Green Light';

  @override
  String get themeGreenDark => 'Green Dark';

  @override
  String get themeBlueLight => 'Blue Light';

  @override
  String get themeBlueDark => 'Blue Dark';

  @override
  String get gigStartTimeHint => 'e.g. 19:30';

  @override
  String get metadataDirectivePreview => 'ChordPro directives to write';

  @override
  String get dataTransferTitle => 'Backup & Restore';

  @override
  String get dataTransferPrefsHeading => 'Backup & Restore (Import / Export)';

  @override
  String get dataTransferOpenButton => 'Import or Export Data';

  @override
  String get dataTransferOpenSubtitle =>
      'Export or restore gigs, favorites, custom directives, settings, and songs as a portable ZIP archive.';

  @override
  String get dataTransferExportTab => 'Export';

  @override
  String get dataTransferImportTab => 'Import';

  @override
  String get dataTransferSelectAll => 'Select all';

  @override
  String get dataTransferClearAll => 'Clear all';

  @override
  String get dataTransferCategoryGigs => 'Gigs & Sets';

  @override
  String get dataTransferCategoryFavorites => 'Favorite Chord Charts';

  @override
  String get dataTransferCategoryDirectives => 'Custom Directives';

  @override
  String get dataTransferCategorySettings => 'Settings & Preferences';

  @override
  String get dataTransferCategorySongs => 'Song Files';

  @override
  String get dataTransferNoItems => 'No items available.';

  @override
  String get dataTransferExportButton => 'Export to ZIP';

  @override
  String dataTransferExportSuccess(String path) {
    return 'Backup exported to $path.';
  }

  @override
  String dataTransferExportFailed(String error) {
    return 'Export failed: $error';
  }

  @override
  String get dataTransferPickArchiveButton => 'Choose ZIP Archive';

  @override
  String get dataTransferImportButton => 'Import Selected';

  @override
  String dataTransferArchiveLoaded(String fileName, int version) {
    return 'Loaded $fileName (schema v$version).';
  }

  @override
  String dataTransferArchiveInvalid(String error) {
    return 'Invalid backup archive: $error';
  }

  @override
  String dataTransferImportFailed(String error) {
    return 'Import failed and all changes were rolled back: $error';
  }

  @override
  String get dataTransferImportCancelled =>
      'Import cancelled. No changes were made.';

  @override
  String get dataTransferConflictTitle => 'Overwrite existing item?';

  @override
  String dataTransferConflictBody(String label) {
    return '\"$label\" already exists locally and differs from the archive.';
  }

  @override
  String dataTransferConflictExisting(String summary) {
    return 'Local: $summary';
  }

  @override
  String dataTransferConflictIncoming(String summary) {
    return 'Archive: $summary';
  }

  @override
  String get dataTransferActionOverwrite => 'Overwrite';

  @override
  String get dataTransferActionSkip => 'Skip';

  @override
  String get dataTransferActionOverwriteAll => 'Overwrite All';

  @override
  String get dataTransferActionSkipAll => 'Skip All';

  @override
  String get dataTransferSummaryTitle => 'Import Complete';

  @override
  String dataTransferSummaryCounts(int imported, int overwritten, int skipped) {
    return 'Imported: $imported · Overwritten: $overwritten · Skipped: $skipped';
  }

  @override
  String dataTransferSummaryIdenticalSongs(int count) {
    return 'Identical local songs retained without prompting: $count';
  }

  @override
  String dataTransferWarningsHeading(int count) {
    return 'Archive warnings ($count)';
  }

  @override
  String get dataTransferNoLibraryWarning =>
      'No song library folder is configured; song files cannot be exported or extracted until a folder is chosen.';

  @override
  String get dataTransferExportDialogTitle => 'Export BandMole Backup';

  @override
  String dataTransferSetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sets',
      one: '1 set',
    );
    return '$_temp0';
  }

  @override
  String dataTransferByteCount(int count) {
    return '$count bytes';
  }

  @override
  String get dataTransferSettingTheme => 'Appearance theme';

  @override
  String get dataTransferSettingChartInstrument => 'Active chart instrument';

  @override
  String get dataTransferSettingLeftHanded => 'Left-handed chord diagrams';

  @override
  String get dataTransferSettingDefaultFontSize => 'Default lyrics font size';

  @override
  String get dataTransferSettingEditorHintDismissed =>
      'ChordPro editor hint dismissed';

  @override
  String get dataTransferSettingMetadataPrefs => 'Metadata lookup preferences';

  @override
  String get dataTransferSettingEditorChords => 'Custom editor chord palette';

  @override
  String get dataTransferValueEnabled => 'Enabled';

  @override
  String get dataTransferValueDisabled => 'Disabled';

  @override
  String get dataTransferValueCustomConfig => 'Custom configuration';

  @override
  String get dataTransferErrorCorruptedZip =>
      'The selected file is not a valid or readable BandMole ZIP archive.';

  @override
  String get dataTransferErrorMissingManifest =>
      'The backup archive is missing manifest.json.';

  @override
  String get dataTransferErrorUnsupportedVersion =>
      'This backup archive uses an unsupported schema version.';

  @override
  String get dataTransferErrorInvalidSchema =>
      'The backup archive contains invalid or incomplete data.';

  @override
  String get dataTransferErrorUnsafePath =>
      'The backup archive contains an invalid or unsafe song path.';

  @override
  String get switchToLightMode => 'Switch to light mode';

  @override
  String get switchToDarkMode => 'Switch to dark mode';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get prefDarkModeTitle => 'Dark mode';

  @override
  String get prefDarkModeSubtitle => 'Low-glare dark appearance for stage use.';

  @override
  String get moreActions => 'More actions';

  @override
  String songCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs',
      one: '1 song',
    );
    return '$_temp0';
  }

  @override
  String get noLibraryEmptyGuidance =>
      'Choose a folder containing your ChordPro or text music files.';

  @override
  String get songControlsText => 'TEXT';

  @override
  String get songControlsKey => 'KEY';

  @override
  String get songControlsScroll => 'SCROLL';

  @override
  String get songControlsSpeed => 'SPEED';

  @override
  String get webSessionOnlyLibraryHint =>
      'Browser session only — edits stay in memory until you export a backup or switch to Chrome/Edge for direct folder writes.';

  @override
  String get charCheckAction => 'Check characters';

  @override
  String get charCheckInspectAndFix => 'Inspect & Fix Characters';

  @override
  String charCheckBannerSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count character compatibility issues detected in this song.',
      one: '1 character compatibility issue detected in this song.',
    );
    return '$_temp0';
  }

  @override
  String get charCheckDialogTitle => 'Character Compatibility Check';

  @override
  String get charCheckNoIssues =>
      'No character compatibility issues found. This file is clean across platforms.';

  @override
  String get charCheckSelectAllSafe => 'Select all safe fixes';

  @override
  String get charCheckClearSelection => 'Clear selection';

  @override
  String charCheckApplySelected(int count) {
    return 'Apply selected ($count)';
  }

  @override
  String charCheckAppliedMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Applied $count character fixes. Review and save when ready.',
      one: 'Applied 1 character fix. Review and save when ready.',
    );
    return '$_temp0';
  }

  @override
  String get charCheckReadOnlyPlainTextNote =>
      'Applying fixes repairs the text buffer so you can save this plain-text file directly, or click Convert to ChordPro to save a separate .chopro copy.';

  @override
  String get charCheckPlainTextRepairedNotice =>
      'Character fixes applied. Save to update this text file, or choose Convert to ChordPro to save a separate .chopro file.';

  @override
  String get charCheckCategoryEncoding => 'Encoding & Corrupt Bytes';

  @override
  String get charCheckCategorySyntax =>
      'Syntax-Breaking & Invisible Characters';

  @override
  String get charCheckCategoryTypography => 'Typography & Font Portability';

  @override
  String get charCheckCategoryLineEndings => 'Line Endings';

  @override
  String charCheckLineCol(int line, int col, String codePoint) {
    return 'Line $line, Col $col · $codePoint';
  }

  @override
  String charCheckReplaceWith(String replacement) {
    return 'Replace with: $replacement';
  }

  @override
  String get charCheckRemove => 'Remove character';

  @override
  String get charCheckDescInvalidUtf8 =>
      'Invalid UTF-8 byte (likely Windows-1252 / Latin-1) that may display as a replacement symbol.';

  @override
  String get charCheckDescReplacementChar =>
      'Replacement character (U+FFFD) indicating previously lost encoding data.';

  @override
  String get charCheckDescZeroWidth =>
      'Invisible zero-width or mid-file BOM character that can break search or formatting.';

  @override
  String get charCheckDescControlChar =>
      'Non-printable control character that may render inconsistently across platforms.';

  @override
  String get charCheckDescNbsp =>
      'Non-breaking space that can disrupt word wrapping or ChordPro directive parsing.';

  @override
  String get charCheckDescFullWidth =>
      'Full-width delimiter that prevents ChordPro chords or directives from being recognized.';

  @override
  String get charCheckDescSmartQuote =>
      'Curly/smart quote that may render inconsistently in monospace or legacy fonts.';

  @override
  String get charCheckDescTypographicDash =>
      'Typographic dash (en/em dash) that can be normalized to a standard hyphen.';

  @override
  String get charCheckDescEllipsis =>
      'Single-character ellipsis that can be normalized to three standard periods.';

  @override
  String get charCheckDescUnicodeAccidental =>
      'Unicode sharp/flat inside a chord or key directive; ASCII #/b is universally supported.';

  @override
  String get charCheckDescLineEnding =>
      'Legacy or mixed line ending that can cause inconsistent display across operating systems.';

  @override
  String get charCheckDescUtf16 =>
      'File is UTF-16 encoded instead of UTF-8. Converting to UTF-8 restores readable text across all platforms.';

  @override
  String charCheckConvertUtf16(String encoding) {
    return 'Convert file from $encoding to UTF-8';
  }

  @override
  String charCheckJumpToLine(int line) {
    return 'Jump to line $line';
  }

  @override
  String get charCheckCustomReplacementHint => 'Replacement text (optional)';

  @override
  String get charCheckToggleCategory => 'Toggle all in category';

  @override
  String get paletteChordsTab => 'Chords';

  @override
  String get paletteDirectivesTab => 'Directives';

  @override
  String get paletteToggleShow => 'Show palette';

  @override
  String get paletteToggleHide => 'Hide palette';

  @override
  String get paletteInThisSong => 'In this song';

  @override
  String paletteKeyChords(String key) {
    return 'Key of $key';
  }

  @override
  String get paletteFavoritesAndCustom => 'Palette';

  @override
  String get paletteSearchChord => 'Search chord...';

  @override
  String get paletteRecentDirectives => 'Recent';

  @override
  String get paletteFilterDirectivesHint =>
      'Filter directives (name, alias, hint)...';

  @override
  String get paletteCategoryAll => 'All';

  @override
  String get paletteCategoryMetadata => 'Metadata';

  @override
  String get paletteCategorySections => 'Sections';

  @override
  String get paletteCategoryFormatting => 'Formatting';

  @override
  String get paletteCategoryChords => 'Chords & Diagrams';

  @override
  String get paletteCategoryStyling => 'Styling & Layout';

  @override
  String get paletteCategoryDelegated => 'Delegated';

  @override
  String get paletteCategoryCustom => 'Custom';

  @override
  String get paletteFavoriteChords => 'Favorites';

  @override
  String get chartsInsertInlineChord => 'Insert [chord]';

  @override
  String get dataTransferSettingRecentDirectives => 'Recent editor directives';

  @override
  String get dataTransferSettingPaletteCollapsed => 'Editor palette collapsed';

  @override
  String get conversionPreviewTitle => 'Convert to ChordPro';

  @override
  String get conversionPreviewSubtitle =>
      'Review detected elements before converting. Your original .txt file remains untouched on disk.';

  @override
  String conversionCategoryMetadata(int count) {
    return 'Metadata headers ($count)';
  }

  @override
  String conversionCategoryChordDefs(int count) {
    return 'Chord definitions ($count)';
  }

  @override
  String conversionCategorySections(int count) {
    return 'Sections wrapped ($count)';
  }

  @override
  String conversionCategoryTablature(int count) {
    return 'Tablature blocks ($count)';
  }

  @override
  String conversionCategoryChords(int count) {
    return 'Chords & grids ($count)';
  }

  @override
  String conversionAmbiguousNotice(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ambiguous lines left unchanged (lines $lines)',
      one: '1 ambiguous line left unchanged (line $lines)',
    );
    return '$_temp0';
  }

  @override
  String get conversionNoChangesDetected =>
      'No structural changes detected; applying unlocks ChordPro editing.';

  @override
  String get conversionTabBefore => 'Original';

  @override
  String get conversionTabAfter => 'Converted ChordPro';

  @override
  String get conversionApplyAction => 'Apply Conversion';

  @override
  String get outlineSongsInFile => 'Songs in file';

  @override
  String get chartsInstrumentGuitar7 => 'Guitar (7-string)';

  @override
  String get chartsInstrumentBass5 => 'Bass Guitar (5-string)';

  @override
  String get chartsInstrumentBaritoneUkulele => 'Baritone Ukulele';

  @override
  String get chartsInstrumentMandolin => 'Mandolin';

  @override
  String get chartsInstrumentBanjo5 => 'Banjo (5-string)';

  @override
  String get chartsInstrumentBanjoTenor => 'Banjo (4-string Tenor)';

  @override
  String get chartsInstrumentCavaquinho => 'Cavaquinho / Cavaco';

  @override
  String get chartsInstrumentBouzouki => 'Irish Bouzouki';

  @override
  String get chartsInstrumentPiano => 'Piano / Keyboard';

  @override
  String get chartsGroupGuitar => 'Guitars';

  @override
  String get chartsGroupBass => 'Bass';

  @override
  String get chartsGroupUkulele => 'Ukuleles';

  @override
  String get chartsGroupFolkAndWorld => 'Folk & World';

  @override
  String get chartsGroupKeyboard => 'Keyboard';

  @override
  String get chartsSelectInstrumentTitle => 'Select Instrument';

  @override
  String get chartsFilterInstrumentsHint => 'Filter instruments...';

  @override
  String get chartsTuningLabel => 'Tuning';

  @override
  String get chartsKeyboardTuning => 'Standard Keyboard';

  @override
  String get chartsManageCustomTunings => 'Manage custom tunings';

  @override
  String get chartsCustomTuningsTitle => 'Custom Tunings';

  @override
  String get chartsAddCustomTuning => 'Add Custom Tuning';

  @override
  String get chartsEditCustomTuning => 'Edit Custom Tuning';

  @override
  String get chartsCustomTuningNameLabel => 'Tuning name';

  @override
  String get chartsCustomTuningNameHint => 'e.g. Open B, Drop C#';

  @override
  String get chartsCustomTuningStringsLabel => 'Strings';

  @override
  String chartsCustomTuningStringIndex(int index) {
    return 'String $index';
  }

  @override
  String chartsCustomTuningPreview(String notes) {
    return 'Notes: $notes';
  }

  @override
  String get chartsCustomTuningSave => 'Save Tuning';

  @override
  String get chartsCustomTuningDelete => 'Delete';

  @override
  String get chartsCustomTuningEmpty =>
      'No custom tunings saved for this instrument yet.';

  @override
  String get chartsCustomTuningNameRequired => 'Enter a tuning name.';

  @override
  String get chartsCustomTuningDuplicateName =>
      'A tuning with this name already exists.';

  @override
  String get chartsCustomTuningSaveError =>
      'Unable to save custom tuning changes.';

  @override
  String get chartsCustomTuningCancelEdit => 'Cancel edit';

  @override
  String get chartsKeysLabel => 'Keys';

  @override
  String songTuningSuggestion(String tuning) {
    return 'Song tuning: $tuning';
  }

  @override
  String get songTuningSwitchAction => 'Switch Charts';

  @override
  String get songTuningDismissTooltip => 'Dismiss tuning suggestion';

  @override
  String get dataTransferCategoryCustomTunings => 'Custom Tunings';

  @override
  String get dataTransferSettingSelectedTunings =>
      'Selected instrument tunings';

  @override
  String get chartsBrowseChordsTooltip => 'Browse chord catalog';

  @override
  String get chartsShorthandHelpTooltip => 'Chord notation help';

  @override
  String get chartsShorthandHelpTitle => 'Chord Notation & Shorthand Help';

  @override
  String get chartsShorthandFilterHint =>
      'Filter by name, shorthand, alias, or example...';

  @override
  String get chartsShorthandCopyTooltip => 'Copy chord example';

  @override
  String chartsShorthandCopied(String symbol) {
    return 'Copied $symbol to clipboard.';
  }

  @override
  String get chartsShorthandTryAction => 'Try';

  @override
  String get chartsShorthandInsertAction => 'Insert';

  @override
  String chartsShorthandAliasesLabel(String aliases) {
    return 'Aliases: $aliases';
  }

  @override
  String chartsShorthandIntervalsLabel(String intervals) {
    return 'Intervals: $intervals';
  }

  @override
  String get chartsShorthandNoMatches =>
      'No chord shorthand entries match your filter.';

  @override
  String get chartsCategoryAll => 'All';

  @override
  String get chartsCategoryTriads => 'Triads';

  @override
  String get chartsCategoryDiminished => 'Diminished & Half-Dim';

  @override
  String get chartsCategoryAugmentedAltered => 'Augmented & Altered 5ths';

  @override
  String get chartsCategorySeventhsSixths => 'Sevenths & Sixths';

  @override
  String get chartsCategoryExtended => 'Extended (9, 11, 13)';

  @override
  String get chartsCategorySuspendedAdded => 'Suspended & Added';

  @override
  String get chartsCategoryInversionsSlash => 'Inversions & Slash';

  @override
  String get chartsCategoryPolychords => 'Polychords';

  @override
  String get chartsInversionLabel => 'Inversion';

  @override
  String get chartsInversionAll => 'All';

  @override
  String get chartsInversionRoot => 'Root';

  @override
  String get chartsInversionFirst => '1st';

  @override
  String get chartsInversionSecond => '2nd';

  @override
  String get chartsInversionThird => '3rd';

  @override
  String get chartsPolychordUpperLabel => 'Upper';

  @override
  String get chartsPolychordLowerLabel => 'Lower';

  @override
  String get chartsVoicingPolychord => 'Polychord';

  @override
  String chartsVoicingPolychordAtFret(int fret) {
    return 'Polychord (fret $fret)';
  }

  @override
  String get chartsSelectCatalogSuggestion =>
      'Select a matching chord from the list or press Enter.';

  @override
  String get dataTransferCategoryCustomLicks => 'Custom Guitar Licks';

  @override
  String get chartsModeChords => 'Chords';

  @override
  String get chartsModeScales => 'Scales & Modes';

  @override
  String get chartsModeCircle => 'Circle of Fifths';

  @override
  String get chartsModeLicks => 'Licks';

  @override
  String get theoryRootLabel => 'Root';

  @override
  String get theoryPreferFlats => 'Flats (♭)';

  @override
  String get theoryScaleSearchHint => 'Search scales & modes...';

  @override
  String get theoryFamilyAll => 'All';

  @override
  String get theoryFamilyDiatonic => 'Diatonic & Core';

  @override
  String get theoryFamilyModes => 'Modes';

  @override
  String get theoryFamilySynthetic => 'Synthetic & World';

  @override
  String get theoryCompareParallel => 'Parallel';

  @override
  String get theoryCompareRelative => 'Relative';

  @override
  String theoryParentKey(String parent) {
    return 'Parent key: $parent';
  }

  @override
  String get theoryCharacteristicIntervals => 'Signature tones';

  @override
  String get theoryDisplayNotes => 'Notes';

  @override
  String get theoryDisplayDegrees => 'Degrees';

  @override
  String get theoryPositionLabel => 'Position';

  @override
  String get theoryPositionFullNeck => 'Full Neck';

  @override
  String theoryPositionBox(int number) {
    return 'Box $number';
  }

  @override
  String get theoryDiatonicChordsHeading =>
      'Diatonic Chords (tap to view in Chords)';

  @override
  String get theoryShowSevenths => '7th chords';

  @override
  String circleSyncWithSong(String key) {
    return 'Sync with Open Song ($key)';
  }

  @override
  String get circleKeySignatureLabel => 'Key signature';

  @override
  String circleAccidentalsLabel(String accidentals) {
    return 'Accidentals: $accidentals';
  }

  @override
  String get circleRelatedKeysHeading => 'Closely Related Keys';

  @override
  String get circleProgressionsHeading => 'Common Progressions';

  @override
  String get circleDiatonicChordsHeading => 'Diatonic Chords';

  @override
  String get circleMajorRing => 'Major';

  @override
  String get circleMinorRing => 'Relative Minor';

  @override
  String get licksSearchHint => 'Search licks by title, scale, or chord...';

  @override
  String get licksTransposeLabel => 'Transpose';

  @override
  String get licksResetTranspose => 'Reset';

  @override
  String get licksAddCustom => 'Add Custom Lick';

  @override
  String get licksEditCustom => 'Edit Custom Lick';

  @override
  String get licksCopyTab => 'Copy as ChordPro TAB';

  @override
  String licksCopiedTab(String title) {
    return 'Copied $title as ChordPro TAB.';
  }

  @override
  String get licksOpenScale => 'View scale';

  @override
  String get licksTechniqueLegend =>
      'Techniques: h hammer-on · p pull-off · b bend · r release · / \\ slide · ~ vibrato';

  @override
  String get licksLeftHandedNotice =>
      'Left-handed mode active (mirror neck orientation when reading TAB)';

  @override
  String get licksNoMatches => 'No guitar licks match your current filters.';

  @override
  String get licksStyleAll => 'All Styles';

  @override
  String get licksStyleRock => 'Rock';

  @override
  String get licksStyleBlues => 'Blues';

  @override
  String get licksStyleJazz => 'Jazz';

  @override
  String get licksStyleCountry => 'Country';

  @override
  String get licksStyleFunk => 'Funk';

  @override
  String get licksStyleAcousticFolk => 'Acoustic / Folk';

  @override
  String get licksStyleMetalHardRock => 'Metal / Hard Rock';

  @override
  String get licksDifficultyAll => 'All Levels';

  @override
  String get licksDifficultyBeginner => 'Beginner';

  @override
  String get licksDifficultyIntermediate => 'Intermediate';

  @override
  String get licksDifficultyAdvanced => 'Advanced';

  @override
  String get licksFieldTitle => 'Title';

  @override
  String get licksFieldStyle => 'Style';

  @override
  String get licksFieldDifficulty => 'Difficulty';

  @override
  String get licksFieldKey => 'Key';

  @override
  String get licksFieldTempo => 'Tempo (BPM)';

  @override
  String get licksFieldScale => 'Scale / Mode';

  @override
  String get licksFieldChords => 'Chord context';

  @override
  String get licksFieldDescription => 'Notes / feel';

  @override
  String get licksFieldTabNotation =>
      'TAB events (string:fret[tech], e.g. 4:5h 4:7 3:5 2:8b)';

  @override
  String get licksFieldTabInvalid =>
      'Enter valid TAB events like 4:5h 4:7 3:5+2:5 (strings 1–6, frets 0–24).';

  @override
  String get licksFieldTitleRequired => 'Enter a lick title.';

  @override
  String get licksSaveAction => 'Save Lick';

  @override
  String get licksDeleteAction => 'Delete';

  @override
  String get licksCustomBadge => 'Custom';

  @override
  String get licksTabHelpTooltip => 'TAB symbols & technique help';

  @override
  String get licksTabHelpTitle => 'Guitar TAB Symbols & Techniques';

  @override
  String get licksTabHelpIntro =>
      'Characters immediately after a fret number (such as 15p, 7/, or 8r) describe how to play that note. Strings are shown from high e (top, string 1) down to low E (bottom, string 6).';

  @override
  String get licksTabHelpExampleLabel => 'Example';

  @override
  String get licksTabHelpHammerOnTitle => 'Hammer-on';

  @override
  String get licksTabHelpHammerOnDesc =>
      'Pick the first fret, then firmly tap a higher fret on the same string with another finger without picking again.';

  @override
  String get licksTabHelpPullOffTitle => 'Pull-off';

  @override
  String get licksTabHelpPullOffDesc =>
      'Pick the higher fret (e.g. 15), then snap your finger off the string to sound the next lower fretted or open note without picking again.';

  @override
  String get licksTabHelpBendTitle => 'Bend';

  @override
  String get licksTabHelpBendDesc =>
      'Pick the note and push or pull the string across the fretboard to raise its pitch (typically a half step or whole step).';

  @override
  String get licksTabHelpReleaseTitle => 'Release bend';

  @override
  String get licksTabHelpReleaseDesc =>
      'After bending a string up, smoothly let it return back down toward its natural unbent pitch.';

  @override
  String get licksTabHelpSlideUpTitle => 'Slide up';

  @override
  String get licksTabHelpSlideUpDesc =>
      'Pick the note and keep pressure on the string as you glide your finger up the neck (toward the guitar body) to a higher fret.';

  @override
  String get licksTabHelpSlideDownTitle => 'Slide down';

  @override
  String get licksTabHelpSlideDownDesc =>
      'Pick the note and glide your finger down the neck (toward the headstock/nut) to a lower fret.';

  @override
  String get licksTabHelpVibratoTitle => 'Vibrato';

  @override
  String get licksTabHelpVibratoDesc =>
      'Sustain the note while gently oscillating your fretting finger to create a vocal pitch shimmer.';

  @override
  String get licksTabHelpOpenStringTitle => 'Open string';

  @override
  String get licksTabHelpOpenStringDesc =>
      'Play the string without pressing down any fret.';

  @override
  String get licksTabHelpDoubleStopTitle =>
      'Simultaneous notes (double-stop / chord)';

  @override
  String get licksTabHelpDoubleStopDesc =>
      'Frets stacked vertically in TAB are played together. When authoring custom licks, join simultaneous notes with + (e.g. 3:5+2:5).';

  @override
  String circleEnharmonicSwitch(String keyName) {
    return 'Switch to $keyName';
  }

  @override
  String circleKeyMajor(String keyName) {
    return '$keyName Major';
  }

  @override
  String circleKeyMinor(String keyName) {
    return '$keyName (Minor)';
  }

  @override
  String get circleSignatureNone => '0 sharps / 0 flats';

  @override
  String circleSignatureSharps(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sharps',
      one: '1 sharp',
    );
    return '$_temp0';
  }

  @override
  String circleSignatureFlats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count flats',
      one: '1 flat',
    );
    return '$_temp0';
  }

  @override
  String get circleRoleDominant => 'Dominant';

  @override
  String get circleRoleSubdominant => 'Subdominant';

  @override
  String get circleRoleRelativeMajor => 'Relative Major';

  @override
  String get circleRoleRelativeMinor => 'Relative Minor';

  @override
  String get circleRoleParallelMajor => 'Parallel Major';

  @override
  String get circleRoleParallelMinor => 'Parallel Minor';

  @override
  String get circleProgPopAxis => 'Pop / Axis';

  @override
  String get circleProgJazzTurnaround => 'Jazz Turnaround';

  @override
  String get circleProgClassicRockFolk => 'Classic Rock / Folk';

  @override
  String get circleProgDooWop => '50s Doo-Wop';

  @override
  String get circleProgAndalusianMinor => 'Andalusian / Pop Minor';

  @override
  String get circleProgMinorCadence => 'Minor Cadence';

  @override
  String get circleProgMinorJazzTurnaround => 'Minor Jazz Turnaround';

  @override
  String get circleProgRockMinor => 'Rock Minor';

  @override
  String licksKeyBadge(String keyName) {
    return 'Key: $keyName';
  }

  @override
  String licksTempoBadge(int bpm) {
    return '$bpm BPM';
  }

  @override
  String get licksLoadError =>
      'Could not load saved guitar licks; showing built-in catalog.';

  @override
  String get licksSaveError => 'Could not save guitar lick changes.';

  @override
  String get licksStandardGuitarNotice =>
      'Standard 6-string guitar TAB (EADGBE)';

  @override
  String get discoverMenuLabel => 'Find songs online';

  @override
  String get discoverTitle => 'Find ChordPro Songs Online';

  @override
  String get discoverKeywordHint => 'Song title or keyword...';

  @override
  String get discoverArtistHint => 'Artist (optional)';

  @override
  String get discoverInstrumentLabel => 'Instrument';

  @override
  String get discoverInstrumentAny => 'Any Instrument';

  @override
  String get discoverSourceLabel => 'Source';

  @override
  String get discoverSourceAll => 'All Sources';

  @override
  String get discoverSourceOzbcoz => 'OzBCoz';

  @override
  String get discoverSourceGithub => 'Public Domain / GitHub';

  @override
  String get discoverSourceCustom => 'Custom Catalogs';

  @override
  String get discoverSearchAction => 'Search';

  @override
  String get discoverRefreshTooltip => 'Refresh catalogs from online sources';

  @override
  String get discoverImportUrlAction => 'Import URL';

  @override
  String get discoverImportUrlDialogTitle => 'Import ChordPro from URL';

  @override
  String get discoverImportUrlHint => 'https://example.com/song.pro';

  @override
  String get discoverFetchAction => 'Load Preview';

  @override
  String get discoverOfflineCacheNotice =>
      'Offline or source unavailable — showing cached catalog entries.';

  @override
  String get discoverWebCorsNotice =>
      'Some external sites block direct browser requests (CORS). Open the site in a browser tab or paste a direct CORS-enabled URL.';

  @override
  String get discoverEmptyPrompt =>
      'Search by song title, artist, or instrument, or click Import URL to preview a direct ChordPro link.';

  @override
  String get discoverNoResults => 'No matching ChordPro files found.';

  @override
  String discoverCandidatesCount(int count) {
    return '$count candidate(s)';
  }

  @override
  String get discoverSelectCandidatePrompt =>
      'Select a song from the list to preview and import.';

  @override
  String get discoverBackToResults => 'Back to results';

  @override
  String get discoverPreviewFormatted => 'Formatted';

  @override
  String get discoverPreviewRaw => 'Raw Source';

  @override
  String discoverSourceAttribution(String sourceName) {
    return 'Source: $sourceName';
  }

  @override
  String get discoverCopySourceUrl => 'Copy source URL';

  @override
  String get discoverCopiedSourceUrl => 'Copied source URL.';

  @override
  String discoverPortabilityIssuesFound(int count) {
    return '$count character portability issue(s) detected';
  }

  @override
  String get discoverCleanOnImport => 'Clean portability issues on import';

  @override
  String get discoverNoLibraryNotice =>
      'Select a song library folder in the main screen before importing songs.';

  @override
  String get discoverDestinationFolder => 'Destination folder';

  @override
  String get discoverLibraryRootOption => '(Library root)';

  @override
  String get discoverNewSubfolderOption => '+ Create new subfolder...';

  @override
  String get discoverNewSubfolderLabel =>
      'New subfolder path (e.g. rock/classic)';

  @override
  String get discoverFilenameLabel => 'Filename (saved as .chopro)';

  @override
  String get discoverImportButton => 'Import to Library';

  @override
  String get discoverOverwriteTitle => 'File already exists';

  @override
  String discoverOverwriteMessage(String target) {
    return 'A song named \"$target\" already exists in your library. Overwrite it, rename your file, or cancel?';
  }

  @override
  String get discoverOverwriteAction => 'Overwrite';

  @override
  String get discoverRenameAction => 'Rename';

  @override
  String discoverImportSuccess(String name) {
    return 'Imported \"$name\" to your song library.';
  }

  @override
  String get discoverOpenSongAction => 'Open Song';

  @override
  String get discoverOpenEditorAction => 'Open in Editor';

  @override
  String discoverErrorGeneric(String detail) {
    return 'Could not load online songs: $detail';
  }

  @override
  String discoverImportFailed(String detail) {
    return 'Import failed: $detail';
  }

  @override
  String get discoverPrefsHeading => 'Online Song Discovery';

  @override
  String get discoverPrefsCustomSourcesSubtitle =>
      'Add custom JSON catalog URLs or public GitHub repositories (owner/repo).';

  @override
  String get discoverPrefsAddSource => 'Add Source';

  @override
  String get discoverPrefsSourceName => 'Source name';

  @override
  String get discoverPrefsSourceUrl => 'Catalog JSON URL or GitHub owner/repo';

  @override
  String get discoverPrefsSourceKindJson => 'JSON Catalog URL';

  @override
  String get discoverPrefsSourceKindGithub => 'GitHub Repository';

  @override
  String get discoverPrefsNoCustomSources =>
      'No custom discovery sources configured.';

  @override
  String get discoverPrefsClearCache => 'Clear discovery catalog cache';

  @override
  String get discoverPrefsCacheCleared => 'Discovery catalog cache cleared.';

  @override
  String get discoverPrefsDeleteSourceTooltip => 'Delete source';

  @override
  String get discoverPrefsValidationNameRequired => 'Enter a source name.';

  @override
  String get discoverPrefsValidationUrlRequired =>
      'Enter a catalog URL or GitHub owner/repo.';

  @override
  String get discoverPrefsValidationInvalidJsonUrl =>
      'Enter a valid http:// or https:// catalog URL.';

  @override
  String get discoverPrefsValidationInvalidGithubRepo =>
      'Enter a valid GitHub repository (owner/repo or https://github.com/owner/repo).';

  @override
  String get discoverPrefsActionError => 'Could not update discovery sources.';

  @override
  String get discoverErrorNetwork =>
      'Network error while contacting online source.';

  @override
  String get discoverErrorRateLimited =>
      'Online source is rate-limiting requests. Try again shortly.';

  @override
  String get discoverErrorNotFound =>
      'Requested song or catalog was not found (404).';

  @override
  String get discoverErrorCors =>
      'Blocked by browser CORS policy. Open the URL directly or paste a CORS-enabled link.';

  @override
  String get discoverErrorInvalidPayload =>
      'Online source returned an unrecognized catalog format.';

  @override
  String get discoverErrorInvalidUrl =>
      'Enter a valid http:// or https:// URL.';

  @override
  String get discoverErrorFileTooLarge =>
      'Online file exceeded the maximum safe download size.';

  @override
  String get dataTransferCategoryDiscoverySources => 'Online Discovery Sources';

  @override
  String get charCheckDescTrailingWhitespace =>
      'Trailing whitespace at end of line';

  @override
  String get editorChangeKeyAction => 'Change key';

  @override
  String get editorChangeKeyTitle => 'Change Song Key';

  @override
  String editorChangeKeyCurrentLabel(String key) {
    return 'Current key: $key';
  }

  @override
  String get editorChangeKeyTargetLabel => 'New key';

  @override
  String editorChangeKeySemitoneShift(String shift) {
    return 'Transposition: $shift semitone(s)';
  }

  @override
  String get editorChangeKeyNoShiftHint =>
      'Same pitch — only enharmonic spelling will be updated if changed.';

  @override
  String editorChangeKeyPreviewSummary(
    String targetKey,
    int chordCount,
    int defineCount,
  ) {
    return 'Updates key to $targetKey, transposing $chordCount inline chord(s) and $defineCount chord definition(s).';
  }

  @override
  String get editorChangeKeyApply => 'Change Key';

  @override
  String get editorChangeKeyMissingTitle => 'Song Key Required';

  @override
  String get editorChangeKeyMissingBody =>
      'Specify a valid key directive (for example, key: Bb or key: Am) before changing the song key.';

  @override
  String get editorChangeKeyInsertDirective => 'Insert key directive';

  @override
  String editorChangeKeySuccess(String fromKey, String toKey) {
    return 'Changed key from $fromKey to $toKey.';
  }

  @override
  String get scalesHelpTooltip => 'Scales & Modes help';

  @override
  String get scalesHelpTitle => 'Scales & Modes Guide';

  @override
  String get scalesHelpFilterHint =>
      'Filter topics (e.g. diatonic, modes, relative, box)...';

  @override
  String get scalesHelpNoMatches => 'No guide topics match your filter.';

  @override
  String get scalesHelpCategoryAll => 'All';

  @override
  String get scalesHelpCategoryFamilies => 'Scale Families';

  @override
  String get scalesHelpCategoryRelationships => 'Relationships';

  @override
  String get scalesHelpCategoryDiagram => 'Fretboard & Chords';

  @override
  String get scalesHelpDiatonicTitle => 'Diatonic & Core';

  @override
  String get scalesHelpDiatonicDesc =>
      'Foundational Western scales including Major (Ionian), Natural, Harmonic, and Melodic Minor, Major & Minor Pentatonic, and the Blues scale.';

  @override
  String get scalesHelpModesTitle => 'Modes';

  @override
  String get scalesHelpModesDesc =>
      'The seven church modes (Ionian, Dorian, Phrygian, Lydian, Mixolydian, Aeolian, Locrian) formed by starting a major scale on different scale degrees, each giving a distinct harmonic color.';

  @override
  String get scalesHelpSyntheticTitle => 'Synthetic & World';

  @override
  String get scalesHelpSyntheticDesc =>
      'Symmetrical, altered, and traditional world scales (Whole Tone, Diminished, Altered, Hijaz / Phrygian Dominant, Double Harmonic, Hungarian Minor, Japanese Hirajoshi & In-Sen) for jazz tension and global styles.';

  @override
  String get scalesHelpParallelTitle => 'Parallel Comparison';

  @override
  String get scalesHelpParallelDesc =>
      'Compares scales that share the same root note (e.g., C Major vs. C Dorian). Keeping the tonic fixed highlights how changed intervals alter the mood.';

  @override
  String get scalesHelpRelativeTitle => 'Relative Comparison & Parent Key';

  @override
  String get scalesHelpRelativeDesc =>
      'Shows the parent Major key that shares the exact same notes and key signature as a mode (e.g., D Dorian uses the exact same notes as C Major).';

  @override
  String get scalesHelpCharacteristicTitle => 'Characteristic Intervals';

  @override
  String get scalesHelpCharacteristicDesc =>
      'Signature scale degrees (such as ♮6 in Dorian, #4 in Lydian, or b7 in Mixolydian) that distinguish a mode or synthetic scale from standard Major or Minor.';

  @override
  String get scalesHelpNotesDegreesTitle => 'Notes vs. Degrees';

  @override
  String get scalesHelpNotesDegreesDesc =>
      'Switch diagram markers between pitch names (C, D, E) and scale degrees (1, 2, b3, 5) to learn movable patterns across any key.';

  @override
  String get scalesHelpPositionBoxesTitle => 'Position Boxes (1–5) & Full Neck';

  @override
  String get scalesHelpPositionBoxesDesc =>
      'Focus on one of five CAGED-style fret-range boxes for practicing fingerings, or view the Full Neck across every fret (synchronized with your active instrument and tuning).';

  @override
  String get scalesHelpPreferFlatsTitle => 'Flats (♭) Spelling';

  @override
  String get scalesHelpPreferFlatsDesc =>
      'Switches enharmonic note labels between sharp spellings (F#, C#) and flat spellings (Gb, Db) to match your song or key signature.';

  @override
  String get scalesHelpDiatonicChordsTitle => 'Diatonic Chords (Triads & 7ths)';

  @override
  String get scalesHelpDiatonicChordsDesc =>
      'Lists the chords built naturally from each degree of the active scale. Toggle 7th chords and tap any chord chip to jump straight to its voicings in Chords mode.';

  @override
  String get circleHelpTooltip => 'Circle of Fifths help';

  @override
  String get circleHelpTitle => 'Circle of Fifths Guide';

  @override
  String get circleHelpFilterHint =>
      'Filter topics (e.g. dominant, relative minor, enharmonic)...';

  @override
  String get circleHelpNoMatches => 'No guide topics match your filter.';

  @override
  String get circleHelpCategoryAll => 'All';

  @override
  String get circleHelpCategoryWheel => 'Wheel & Signatures';

  @override
  String get circleHelpCategoryRelationships => 'Key Relationships';

  @override
  String get circleHelpCategoryWorkflow => 'Chords & Workflow';

  @override
  String get circleHelpWheelTitle =>
      'Circle of Fifths (Clockwise & Counter-Clockwise)';

  @override
  String get circleHelpWheelDesc =>
      'Moving clockwise ascends by a perfect fifth, adding one sharp (or removing one flat): C → G → D → A. Moving counter-clockwise ascends by a perfect fourth, adding one flat: C → F → Bb → Eb.';

  @override
  String get circleHelpKeySignatureTitle => 'Key Signatures & Treble Staff';

  @override
  String get circleHelpKeySignatureDesc =>
      'Displays the exact sharps (F#, C#, G#, D#, A#, E#, B#) or flats (Bb, Eb, Ab, Db, Gb, Cb, Fb) in the selected key on a treble staff.';

  @override
  String get circleHelpRingsTitle =>
      'Major (Outer Ring) & Relative Minor (Inner Ring)';

  @override
  String get circleHelpRingsDesc =>
      'The outer ring shows Major keys and the inner ring shows their Relative Minor keys, which share the exact same key signature and set of notes (for example, C Major and A Minor).';

  @override
  String get circleHelpDominantTitle => 'Dominant (V — +1 Clockwise)';

  @override
  String get circleHelpDominantDesc =>
      'The key one step clockwise (a perfect fifth above the tonic). Dominant harmony builds tension that pulls strongly back toward the home key (e.g., G is the dominant of C).';

  @override
  String get circleHelpSubdominantTitle =>
      'Subdominant (IV — −1 Counter-Clockwise)';

  @override
  String get circleHelpSubdominantDesc =>
      'The key one step counter-clockwise (a perfect fourth above the tonic). Subdominant harmony opens the progression away from home before moving to the dominant or returning to the tonic (e.g., F in C Major).';

  @override
  String get circleHelpRelativeTitle => 'Relative Major & Relative Minor';

  @override
  String get circleHelpRelativeDesc =>
      'Pairs a Major key and Minor key that share the exact same notes and key signature (3 semitones apart, e.g., C Major ↔ A Minor), enabling smooth mood shifts.';

  @override
  String get circleHelpParallelTitle => 'Parallel Major & Parallel Minor';

  @override
  String get circleHelpParallelDesc =>
      'Pairs a Major key and Minor key sharing the same tonic note (3 steps apart on the wheel, e.g., C Major ↔ C Minor), useful for modal interchange and borrowed chords.';

  @override
  String get circleHelpEnharmonicTitle =>
      'Enharmonic Keys (B/Cb, F#/Gb, Db/C#)';

  @override
  String get circleHelpEnharmonicDesc =>
      'Three positions at the bottom of the wheel can be written using either sharps or flats for the same pitches (e.g., F# Major = Gb Major). Tap the enharmonic chip to switch spellings.';

  @override
  String get circleHelpDiatonicTitle => 'Diatonic Chords & Roman Numerals';

  @override
  String get circleHelpDiatonicDesc =>
      'Shows the seven chords native to the active key. Uppercase numerals (I, IV, V) are major, lowercase (ii, iii, vi) are minor, and ° (vii° or ii°) marks diminished chords. Tap any chord to view its chart.';

  @override
  String get circleHelpProgressionsTitle => 'Common Progressions';

  @override
  String get circleHelpProgressionsDesc =>
      'Lists genre-standard chord progressions realized in the active key (such as Pop Axis I–V–vi–IV or Jazz Turnaround ii–V–I) for songwriting, ear training, and transposition.';

  @override
  String get circleHelpSyncSongTitle => 'Sync with Open Song';

  @override
  String get circleHelpSyncSongDesc =>
      'When the currently open ChordPro song specifies a key directive, tap Sync with Open Song to jump the wheel directly to the song\'s active (transposed) key.';

  @override
  String get capoButtonTooltip => 'Capo calculator';

  @override
  String capoBadge(int fret) {
    return 'Capo $fret';
  }

  @override
  String get capoDialogTitle => 'Capo Calculator';

  @override
  String capoSoundingSummary(String soundingKey, int capo, String playedKey) {
    return 'Sounding $soundingKey → Capo $capo, play $playedKey shapes';
  }

  @override
  String capoOpenSummary(String soundingKey) {
    return 'Sounding $soundingKey — No capo (open position)';
  }

  @override
  String get capoFretLabel => 'Capo fret';

  @override
  String get capoNoCapoOption => 'No capo (0)';

  @override
  String capoFretOption(int fret) {
    return 'Fret $fret';
  }

  @override
  String get capoSuggestedHeading => 'Best open-chord capo positions';

  @override
  String capoSuggestedOpenRatio(int openCount, int totalCount) {
    return '$openCount/$totalCount open';
  }

  @override
  String get capoMappingHeading => 'Chord shapes (Sounding → Played)';

  @override
  String get capoApplyPlayedShapes => 'Display played shapes';

  @override
  String get capoResetSounding => 'Reset to sounding pitch';

  @override
  String get capoNoChordsHint =>
      'Open a ChordPro song with chords to calculate capo shapes.';

  @override
  String capoDirectiveHint(int fret) {
    return 'Song specifies capo $fret.';
  }

  @override
  String get metronomeToggleTooltip => 'Stage metronome';

  @override
  String get metronomeStart => 'Start metronome';

  @override
  String get metronomeStop => 'Stop metronome';

  @override
  String metronomeBpmLabel(int bpm) {
    return '$bpm BPM';
  }

  @override
  String get metronomeTapTempo => 'Tap';

  @override
  String get metronomeClickOn => 'Click on';

  @override
  String get metronomeClickSilent => 'Silent';

  @override
  String get metronomeClickUnavailable =>
      'Audio click unavailable on this device';

  @override
  String get metronomeDecreaseBpm => 'Decrease BPM';

  @override
  String get metronomeIncreaseBpm => 'Increase BPM';

  @override
  String get metronomeTimeSignature => 'Time signature';

  @override
  String get pedalPrefsHeading => 'Bluetooth Stage Foot-Pedal';

  @override
  String get pedalPrefsEnableTitle => 'Enable foot-pedal shortcuts';

  @override
  String get pedalPrefsEnableSubtitle =>
      'Use HID Bluetooth pedals (AirTurn, PageFlip, Donner) for hands-free scrolling and setlist navigation.';

  @override
  String get pedalPrefsPresetsLabel => 'Quick presets';

  @override
  String get pedalPresetAirTurn => 'AirTurn / PageFlip';

  @override
  String get pedalPresetSetlistArrows => 'Setlist Arrows';

  @override
  String get pedalPresetReset => 'Reset';

  @override
  String get pedalActionToggleScroll => 'Start / stop scrolling';

  @override
  String get pedalActionNextSong => 'Next gig song';

  @override
  String get pedalActionPreviousSong => 'Previous gig song';

  @override
  String get pedalActionPageDown => 'Scroll page down';

  @override
  String get pedalActionPageUp => 'Scroll page up';

  @override
  String get pedalKeyNone => 'Unassigned';

  @override
  String get dataTransferSettingPedalBindings => 'Stage foot-pedal bindings';

  @override
  String get audioPlayChordTooltip => 'Play chord preview';

  @override
  String get audioPlayScaleTooltip => 'Play scale preview';

  @override
  String get audioPlayLickTooltip => 'Play lick preview';

  @override
  String get audioUnavailableTooltip =>
      'Offline audio playback is unavailable on this platform';

  @override
  String get audioStopTooltip => 'Stop audio preview';

  @override
  String get pdfExportSongAction => 'Export song PDF';

  @override
  String get pdfExportGigAction => 'Export setlist PDF';

  @override
  String pdfExportSuccess(String path) {
    return 'Exported PDF to $path.';
  }

  @override
  String pdfExportWebSuccess(String filename) {
    return 'Downloaded $filename.';
  }

  @override
  String pdfExportFailed(String error) {
    return 'PDF export failed: $error';
  }

  @override
  String get pdfExportNoSongsInGig =>
      'Add at least one available song before exporting a setlist PDF.';

  @override
  String get songDeleteTooltip => 'Delete song';

  @override
  String get songDeleteDialogTitle => 'Delete song file?';

  @override
  String songDeleteDialogMessage(String name) {
    return 'Permanently delete \"$name\" from your song library? Any gigs referencing this song will keep it visible as a broken link for manual relinking.';
  }

  @override
  String get songDeleteConfirmAction => 'Delete file';

  @override
  String songDeletedMessage(String name) {
    return 'Deleted \"$name\".';
  }

  @override
  String songDeleteFailed(String error) {
    return 'Unable to delete song: $error';
  }

  @override
  String get relinkSuggestedHeading => 'Suggested matches';

  @override
  String get relinkAllLibraryHeading => 'All library songs';

  @override
  String relinkMatchScore(int percent) {
    return '$percent% match';
  }

  @override
  String get relinkReasonMoved => 'Same filename in another folder';

  @override
  String get relinkReasonConverted => 'Matching title with different extension';

  @override
  String get relinkReasonSimilar => 'Similar filename';

  @override
  String get splashTagline => 'Song Library · Setlists · Theory Studio';

  @override
  String get splashSkipHint => 'Tap or press any key to continue';

  @override
  String editorScanSongChords(int count) {
    return 'Scan song chords ($count)';
  }

  @override
  String get editorScanChordsDialogTitle => 'Add Chord Charts from Song';

  @override
  String editorScanChordsSubtitle(int count, String instrument, String tuning) {
    return 'Scanned $count unique chords for $instrument ($tuning). Select the chord charts to insert as ChordPro definitions.';
  }

  @override
  String get editorScanChordsEmpty =>
      'No inline [Chord] tokens were found in this song yet.';

  @override
  String get editorScanChordsSelectMissing => 'Select missing';

  @override
  String get editorScanChordsSelectAll => 'Select all';

  @override
  String get editorScanChordsClearSelection => 'Clear';

  @override
  String get editorScanChordsAlreadyDefined => 'Already defined';

  @override
  String get editorScanChordsNoChartFound =>
      'No chart available for this token';

  @override
  String editorScanChordsAddSelected(int count) {
    return 'Add $count chord charts';
  }

  @override
  String editorScanChordsAddedMessage(int count) {
    return 'Added $count chord charts to the song.';
  }

  @override
  String get editorScanChordsPrevVoicing => 'Previous voicing';

  @override
  String get editorScanChordsNextVoicing => 'Next voicing';

  @override
  String songLinkOpenFailed(String url) {
    return 'Unable to open link: $url';
  }

  @override
  String get aboutBandMoleHeading => 'About';

  @override
  String aboutBandMoleVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutBandMoleSummary =>
      'Offline-first song library, setlist manager, ChordPro editor, and Music Theory Studio for musicians.';

  @override
  String get aboutBandMoleLicense =>
      'License: GNU AGPL-3.0-or-later — Copyright (C) 2026 Daniel De Leonardis';

  @override
  String get aboutBandMoleLegalese =>
      'Copyright (C) 2026 Daniel De Leonardis\nLicensed under the GNU Affero General Public License v3.0 or later (AGPL-3.0-or-later).';

  @override
  String get aboutBandMoleAttribution =>
      'Metadata lookup powered by MusicBrainz. Supports ChordPro 6.101 directives.';

  @override
  String get aboutBandMoleLicenses => 'Open-source licenses';

  @override
  String capoOpenChoice(String key) {
    return 'Open ($key)';
  }

  @override
  String get capoLegendOpen => 'Open-friendly';

  @override
  String get capoLegendBarre => 'Barre / moved';

  @override
  String get pedalActiveBadge => 'Pedal';

  @override
  String gigProgressLabel(int current, int total) {
    return 'Song $current of $total';
  }

  @override
  String get editorUnsavedBadge => 'Unsaved';

  @override
  String editorStatusPosition(int line, int column) {
    return 'Ln $line, Col $column';
  }

  @override
  String editorStatusChords(int count) {
    return '$count chords';
  }

  @override
  String get editorPreviewHeader => 'Live Preview';

  @override
  String get gigsEmptyTitle => 'No gigs yet';

  @override
  String get gigsEmptySubtitle =>
      'Create a gig to organize sets, reorder songs, and perform hands-free.';

  @override
  String licksShowingCount(int shown, int total) {
    return 'Showing $shown of $total licks';
  }

  @override
  String get licksResetFilters => 'Reset filters';

  @override
  String get chartsEmptyHint =>
      'Try another chord symbol, inversion filter, or browse the chord catalog.';

  @override
  String get relinkSearchLibraryHint => 'Filter library songs...';

  @override
  String get dataTransferImportHeroTitle => 'Restore from a BandMole backup';

  @override
  String get dataTransferImportHeroSubtitle =>
      'Choose a .zip archive exported from BandMole to preview and restore gigs, charts, tunings, licks, settings, and songs.';

  @override
  String dataTransferSelectedSummary(int count) {
    return '$count items selected';
  }

  @override
  String get metadataLoadingStatus =>
      'Querying MusicBrainz for recordings and credits...';
}
