import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'BandMole'**
  String get appTitle;

  /// No description provided for @preferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get preferences;

  /// No description provided for @chooseSongLibraryFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose song library folder'**
  String get chooseSongLibraryFolder;

  /// No description provided for @refreshSongLibrary.
  ///
  /// In en, this message translates to:
  /// **'Refresh song library'**
  String get refreshSongLibrary;

  /// No description provided for @songLibraryRefreshed.
  ///
  /// In en, this message translates to:
  /// **'Song library refreshed ({count, plural, =1{1 song} other{{count} songs}}).'**
  String songLibraryRefreshed(int count);

  /// No description provided for @selectSongLibraryFolder.
  ///
  /// In en, this message translates to:
  /// **'Select song library folder'**
  String get selectSongLibraryFolder;

  /// No description provided for @searchSongsAndFolders.
  ///
  /// In en, this message translates to:
  /// **'Search songs and folders'**
  String get searchSongsAndFolders;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @caseSensitiveSearchOn.
  ///
  /// In en, this message translates to:
  /// **'Case-sensitive search on'**
  String get caseSensitiveSearchOn;

  /// No description provided for @caseSensitiveSearchOff.
  ///
  /// In en, this message translates to:
  /// **'Case-sensitive search off'**
  String get caseSensitiveSearchOff;

  /// No description provided for @selectSongToView.
  ///
  /// In en, this message translates to:
  /// **'Select a song to view it here.'**
  String get selectSongToView;

  /// No description provided for @noMatchingSongsOrFolders.
  ///
  /// In en, this message translates to:
  /// **'No matching songs or folders.'**
  String get noMatchingSongsOrFolders;

  /// No description provided for @noSongsFound.
  ///
  /// In en, this message translates to:
  /// **'No songs found.'**
  String get noSongsFound;

  /// No description provided for @noLibrarySelected.
  ///
  /// In en, this message translates to:
  /// **'No library selected'**
  String get noLibrarySelected;

  /// No description provided for @rootLabel.
  ///
  /// In en, this message translates to:
  /// **'Root: {path}'**
  String rootLabel(String path);

  /// No description provided for @songsTab.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get songsTab;

  /// No description provided for @songTab.
  ///
  /// In en, this message translates to:
  /// **'Song'**
  String get songTab;

  /// No description provided for @songSelectionUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Song selection is not supported on this platform.'**
  String get songSelectionUnsupported;

  /// No description provided for @unableToLoadSong.
  ///
  /// In en, this message translates to:
  /// **'Unable to load song.'**
  String get unableToLoadSong;

  /// No description provided for @noSongSelected.
  ///
  /// In en, this message translates to:
  /// **'No song selected.'**
  String get noSongSelected;

  /// No description provided for @encodingIssues.
  ///
  /// In en, this message translates to:
  /// **'Song contents has encoding issues. Please review.'**
  String get encodingIssues;

  /// No description provided for @libraryUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The song library is unavailable. Choose it again.'**
  String get libraryUnavailable;

  /// No description provided for @decreaseTextFontSize.
  ///
  /// In en, this message translates to:
  /// **'Decrease text font size'**
  String get decreaseTextFontSize;

  /// No description provided for @increaseTextFontSize.
  ///
  /// In en, this message translates to:
  /// **'Increase text font size'**
  String get increaseTextFontSize;

  /// No description provided for @transposeDown.
  ///
  /// In en, this message translates to:
  /// **'Transpose down one semitone'**
  String get transposeDown;

  /// No description provided for @resetTransposition.
  ///
  /// In en, this message translates to:
  /// **'Reset transposition'**
  String get resetTransposition;

  /// No description provided for @transposeUp.
  ///
  /// In en, this message translates to:
  /// **'Transpose up one semitone'**
  String get transposeUp;

  /// No description provided for @goToStart.
  ///
  /// In en, this message translates to:
  /// **'Go to start'**
  String get goToStart;

  /// No description provided for @stopScrolling.
  ///
  /// In en, this message translates to:
  /// **'Stop scrolling'**
  String get stopScrolling;

  /// No description provided for @startScrolling.
  ///
  /// In en, this message translates to:
  /// **'Start scrolling'**
  String get startScrolling;

  /// No description provided for @goToEnd.
  ///
  /// In en, this message translates to:
  /// **'Go to end'**
  String get goToEnd;

  /// No description provided for @decreaseScrollSpeed.
  ///
  /// In en, this message translates to:
  /// **'Decrease scroll speed'**
  String get decreaseScrollSpeed;

  /// No description provided for @increaseScrollSpeed.
  ///
  /// In en, this message translates to:
  /// **'Increase scroll speed'**
  String get increaseScrollSpeed;

  /// No description provided for @textFontSize.
  ///
  /// In en, this message translates to:
  /// **'Text font size'**
  String get textFontSize;

  /// No description provided for @transposeSemitones.
  ///
  /// In en, this message translates to:
  /// **'Transpose semitones'**
  String get transposeSemitones;

  /// No description provided for @scrollSpeed.
  ///
  /// In en, this message translates to:
  /// **'Scroll speed'**
  String get scrollSpeed;

  /// No description provided for @gigsTab.
  ///
  /// In en, this message translates to:
  /// **'Gigs'**
  String get gigsTab;

  /// No description provided for @gigs.
  ///
  /// In en, this message translates to:
  /// **'Gigs'**
  String get gigs;

  /// No description provided for @selectGig.
  ///
  /// In en, this message translates to:
  /// **'Select Gig'**
  String get selectGig;

  /// No description provided for @createGig.
  ///
  /// In en, this message translates to:
  /// **'Create Gig'**
  String get createGig;

  /// No description provided for @editGig.
  ///
  /// In en, this message translates to:
  /// **'Edit Gig'**
  String get editGig;

  /// No description provided for @deleteGig.
  ///
  /// In en, this message translates to:
  /// **'Delete Gig'**
  String get deleteGig;

  /// No description provided for @deleteGigConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this gig? Song files will remain untouched.'**
  String get deleteGigConfirmation;

  /// No description provided for @gigTitle.
  ///
  /// In en, this message translates to:
  /// **'Gig Title'**
  String get gigTitle;

  /// No description provided for @gigTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Gig title is required'**
  String get gigTitleRequired;

  /// No description provided for @gigDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get gigDate;

  /// No description provided for @gigVenue.
  ///
  /// In en, this message translates to:
  /// **'Venue'**
  String get gigVenue;

  /// No description provided for @gigNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get gigNotes;

  /// No description provided for @gigStartTime.
  ///
  /// In en, this message translates to:
  /// **'Start Time'**
  String get gigStartTime;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @sets.
  ///
  /// In en, this message translates to:
  /// **'Sets'**
  String get sets;

  /// No description provided for @addSet.
  ///
  /// In en, this message translates to:
  /// **'Add Set'**
  String get addSet;

  /// No description provided for @renameSet.
  ///
  /// In en, this message translates to:
  /// **'Rename Set'**
  String get renameSet;

  /// No description provided for @deleteSet.
  ///
  /// In en, this message translates to:
  /// **'Delete Set'**
  String get deleteSet;

  /// No description provided for @setTitle.
  ///
  /// In en, this message translates to:
  /// **'Set Title'**
  String get setTitle;

  /// No description provided for @setTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Set title is required'**
  String get setTitleRequired;

  /// No description provided for @setNumber.
  ///
  /// In en, this message translates to:
  /// **'Set {number}'**
  String setNumber(int number);

  /// No description provided for @noGigsFound.
  ///
  /// In en, this message translates to:
  /// **'No gigs found. Create one to get started.'**
  String get noGigsFound;

  /// No description provided for @noSetsInGig.
  ///
  /// In en, this message translates to:
  /// **'No sets in this gig.'**
  String get noSetsInGig;

  /// No description provided for @emptySetDropSongsHere.
  ///
  /// In en, this message translates to:
  /// **'Empty set. Drop songs here or select from Songs panel.'**
  String get emptySetDropSongsHere;

  /// No description provided for @addToSet.
  ///
  /// In en, this message translates to:
  /// **'Add to Set'**
  String get addToSet;

  /// No description provided for @addToCurrentSet.
  ///
  /// In en, this message translates to:
  /// **'Add to current set'**
  String get addToCurrentSet;

  /// No description provided for @relinkSong.
  ///
  /// In en, this message translates to:
  /// **'Re-link Song'**
  String get relinkSong;

  /// No description provided for @removeSong.
  ///
  /// In en, this message translates to:
  /// **'Remove Song'**
  String get removeSong;

  /// No description provided for @moveSongUp.
  ///
  /// In en, this message translates to:
  /// **'Move song up'**
  String get moveSongUp;

  /// No description provided for @moveSongDown.
  ///
  /// In en, this message translates to:
  /// **'Move song down'**
  String get moveSongDown;

  /// No description provided for @moveSetUp.
  ///
  /// In en, this message translates to:
  /// **'Move set up'**
  String get moveSetUp;

  /// No description provided for @moveSetDown.
  ///
  /// In en, this message translates to:
  /// **'Move set down'**
  String get moveSetDown;

  /// No description provided for @brokenSongTooltip.
  ///
  /// In en, this message translates to:
  /// **'Song file missing from disk: {path}'**
  String brokenSongTooltip(String path);

  /// No description provided for @duplicateGigTitle.
  ///
  /// In en, this message translates to:
  /// **'A gig with this title already exists.'**
  String get duplicateGigTitle;

  /// No description provided for @duplicateSetTitle.
  ///
  /// In en, this message translates to:
  /// **'A set with this title already exists in this gig.'**
  String get duplicateSetTitle;

  /// No description provided for @duplicateSongInGig.
  ///
  /// In en, this message translates to:
  /// **'This song is already in this gig.'**
  String get duplicateSongInGig;

  /// No description provided for @gigMustHaveAtLeastOneSet.
  ///
  /// In en, this message translates to:
  /// **'A gig must contain at least one set.'**
  String get gigMustHaveAtLeastOneSet;

  /// No description provided for @nextSong.
  ///
  /// In en, this message translates to:
  /// **'Next song'**
  String get nextSong;

  /// No description provided for @previousSong.
  ///
  /// In en, this message translates to:
  /// **'Previous song'**
  String get previousSong;

  /// No description provided for @closeSet.
  ///
  /// In en, this message translates to:
  /// **'Close set'**
  String get closeSet;

  /// No description provided for @unsupportedSongFile.
  ///
  /// In en, this message translates to:
  /// **'The song file type is not supported.'**
  String get unsupportedSongFile;

  /// No description provided for @setNotFound.
  ///
  /// In en, this message translates to:
  /// **'Set not found in this gig.'**
  String get setNotFound;

  /// No description provided for @editorTitle.
  ///
  /// In en, this message translates to:
  /// **'ChordPro Editor'**
  String get editorTitle;

  /// No description provided for @editorNewSong.
  ///
  /// In en, this message translates to:
  /// **'New ChordPro song'**
  String get editorNewSong;

  /// No description provided for @editorEditSong.
  ///
  /// In en, this message translates to:
  /// **'Edit ChordPro song'**
  String get editorEditSong;

  /// No description provided for @editorConvertSong.
  ///
  /// In en, this message translates to:
  /// **'Convert text song to ChordPro'**
  String get editorConvertSong;

  /// No description provided for @editorClose.
  ///
  /// In en, this message translates to:
  /// **'Close editor'**
  String get editorClose;

  /// No description provided for @editorSource.
  ///
  /// In en, this message translates to:
  /// **'ChordPro source'**
  String get editorSource;

  /// No description provided for @editorPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get editorPreview;

  /// No description provided for @editorOutline.
  ///
  /// In en, this message translates to:
  /// **'Outline'**
  String get editorOutline;

  /// No description provided for @editorFilename.
  ///
  /// In en, this message translates to:
  /// **'Song filename'**
  String get editorFilename;

  /// No description provided for @editorConvert.
  ///
  /// In en, this message translates to:
  /// **'Convert to ChordPro'**
  String get editorConvert;

  /// No description provided for @editorHint.
  ///
  /// In en, this message translates to:
  /// **'Place the cursor, then tap or drag a chord or directive into the editor.'**
  String get editorHint;

  /// No description provided for @editorDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get editorDismiss;

  /// No description provided for @editorCustomDirective.
  ///
  /// In en, this message translates to:
  /// **'Custom directive'**
  String get editorCustomDirective;

  /// No description provided for @editorCustomName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get editorCustomName;

  /// No description provided for @editorAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get editorAdd;

  /// No description provided for @editorInvalidCustomName.
  ///
  /// In en, this message translates to:
  /// **'Use a new lowercase directive name.'**
  String get editorInvalidCustomName;

  /// No description provided for @editorConvertBeforeSave.
  ///
  /// In en, this message translates to:
  /// **'Choose Convert before saving a text song.'**
  String get editorConvertBeforeSave;

  /// No description provided for @editorSongSaved.
  ///
  /// In en, this message translates to:
  /// **'Song saved.'**
  String get editorSongSaved;

  /// No description provided for @editorUnsavedChanges.
  ///
  /// In en, this message translates to:
  /// **'Unsaved changes'**
  String get editorUnsavedChanges;

  /// No description provided for @editorSaveBeforeLeaving.
  ///
  /// In en, this message translates to:
  /// **'Save changes before leaving the editor?'**
  String get editorSaveBeforeLeaving;

  /// No description provided for @editorDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get editorDiscard;

  /// No description provided for @editorSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to save song: {error}'**
  String editorSaveFailed(String error);

  /// No description provided for @editorLine.
  ///
  /// In en, this message translates to:
  /// **'Line {number}'**
  String editorLine(int number);

  /// No description provided for @editorChords.
  ///
  /// In en, this message translates to:
  /// **'Chords'**
  String get editorChords;

  /// No description provided for @editorDirectives.
  ///
  /// In en, this message translates to:
  /// **'Directives'**
  String get editorDirectives;

  /// No description provided for @editorCustomChord.
  ///
  /// In en, this message translates to:
  /// **'Custom chord'**
  String get editorCustomChord;

  /// No description provided for @editorChordName.
  ///
  /// In en, this message translates to:
  /// **'Chord'**
  String get editorChordName;

  /// No description provided for @editorInvalidChord.
  ///
  /// In en, this message translates to:
  /// **'Enter a chord name.'**
  String get editorInvalidChord;

  /// No description provided for @editorScopeGlobal.
  ///
  /// In en, this message translates to:
  /// **'Global (all songs)'**
  String get editorScopeGlobal;

  /// No description provided for @editorScopeSong.
  ///
  /// In en, this message translates to:
  /// **'This song only'**
  String get editorScopeSong;

  /// No description provided for @editorDuplicateCustomDirective.
  ///
  /// In en, this message translates to:
  /// **'A directive with this name already exists.'**
  String get editorDuplicateCustomDirective;

  /// No description provided for @editorDeleteCustomDirective.
  ///
  /// In en, this message translates to:
  /// **'Remove custom directive'**
  String get editorDeleteCustomDirective;

  /// No description provided for @editorReadOnlyBeforeConvert.
  ///
  /// In en, this message translates to:
  /// **'Plain-text source is read-only until you choose Convert to ChordPro.'**
  String get editorReadOnlyBeforeConvert;

  /// No description provided for @editorOverwriteTitle.
  ///
  /// In en, this message translates to:
  /// **'Overwrite existing file?'**
  String get editorOverwriteTitle;

  /// No description provided for @editorOverwriteMessage.
  ///
  /// In en, this message translates to:
  /// **'\"{path}\" already exists. Do you want to overwrite it?'**
  String editorOverwriteMessage(String path);

  /// No description provided for @editorOverwrite.
  ///
  /// In en, this message translates to:
  /// **'Overwrite'**
  String get editorOverwrite;

  /// No description provided for @editorInvalidFilename.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid song filename.'**
  String get editorInvalidFilename;

  /// No description provided for @editorOutsideLibrary.
  ///
  /// In en, this message translates to:
  /// **'Song must be inside the selected library.'**
  String get editorOutsideLibrary;

  /// No description provided for @editorFolderUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The destination song folder is unavailable.'**
  String get editorFolderUnavailable;

  /// No description provided for @editorWritePermissionRequired.
  ///
  /// In en, this message translates to:
  /// **'Write permission is required. Choose the song library folder again.'**
  String get editorWritePermissionRequired;

  /// No description provided for @editorMoveSectionUp.
  ///
  /// In en, this message translates to:
  /// **'Move section up'**
  String get editorMoveSectionUp;

  /// No description provided for @editorMoveSectionDown.
  ///
  /// In en, this message translates to:
  /// **'Move section down'**
  String get editorMoveSectionDown;

  /// No description provided for @editorConversionAmbiguous.
  ///
  /// In en, this message translates to:
  /// **'Converted with {count} line(s) left unchanged for review.'**
  String editorConversionAmbiguous(int count);

  /// No description provided for @metaKey.
  ///
  /// In en, this message translates to:
  /// **'Key'**
  String get metaKey;

  /// No description provided for @metaCapo.
  ///
  /// In en, this message translates to:
  /// **'Capo'**
  String get metaCapo;

  /// No description provided for @metaArtist.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get metaArtist;

  /// No description provided for @metaAlbum.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get metaAlbum;

  /// No description provided for @metaYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get metaYear;

  /// No description provided for @metaComposer.
  ///
  /// In en, this message translates to:
  /// **'Composer'**
  String get metaComposer;

  /// No description provided for @metaLyricist.
  ///
  /// In en, this message translates to:
  /// **'Lyricist'**
  String get metaLyricist;

  /// No description provided for @metaArranger.
  ///
  /// In en, this message translates to:
  /// **'Arranger'**
  String get metaArranger;

  /// No description provided for @metaTempo.
  ///
  /// In en, this message translates to:
  /// **'Tempo'**
  String get metaTempo;

  /// No description provided for @metaTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get metaTime;

  /// No description provided for @metaDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get metaDuration;

  /// No description provided for @sectionVerse.
  ///
  /// In en, this message translates to:
  /// **'Verse'**
  String get sectionVerse;

  /// No description provided for @sectionChorus.
  ///
  /// In en, this message translates to:
  /// **'Chorus'**
  String get sectionChorus;

  /// No description provided for @sectionBridge.
  ///
  /// In en, this message translates to:
  /// **'Bridge'**
  String get sectionBridge;

  /// No description provided for @sectionIntro.
  ///
  /// In en, this message translates to:
  /// **'Intro'**
  String get sectionIntro;

  /// No description provided for @sectionOutro.
  ///
  /// In en, this message translates to:
  /// **'Outro'**
  String get sectionOutro;

  /// No description provided for @sectionTab.
  ///
  /// In en, this message translates to:
  /// **'Tab'**
  String get sectionTab;

  /// No description provided for @sectionGrid.
  ///
  /// In en, this message translates to:
  /// **'Grid'**
  String get sectionGrid;

  /// No description provided for @chartsTab.
  ///
  /// In en, this message translates to:
  /// **'Music Theory Studio'**
  String get chartsTab;

  /// No description provided for @chartsTitle.
  ///
  /// In en, this message translates to:
  /// **'Music Theory Studio'**
  String get chartsTitle;

  /// No description provided for @chartsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search chord (e.g. C, F#m7, D/F#, G7#9)'**
  String get chartsSearchHint;

  /// No description provided for @chartsClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear chord search'**
  String get chartsClearSearch;

  /// No description provided for @chartsInstrumentGuitar.
  ///
  /// In en, this message translates to:
  /// **'Guitar'**
  String get chartsInstrumentGuitar;

  /// No description provided for @chartsInstrumentBass.
  ///
  /// In en, this message translates to:
  /// **'Bass Guitar'**
  String get chartsInstrumentBass;

  /// No description provided for @chartsInstrumentUkulele.
  ///
  /// In en, this message translates to:
  /// **'Ukulele'**
  String get chartsInstrumentUkulele;

  /// No description provided for @chartsAspectAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get chartsAspectAll;

  /// No description provided for @chartsAspectDiagrams.
  ///
  /// In en, this message translates to:
  /// **'Diagrams'**
  String get chartsAspectDiagrams;

  /// No description provided for @chartsAspectVoicings.
  ///
  /// In en, this message translates to:
  /// **'Voicings'**
  String get chartsAspectVoicings;

  /// No description provided for @chartsAspectFingerings.
  ///
  /// In en, this message translates to:
  /// **'Fingerings'**
  String get chartsAspectFingerings;

  /// No description provided for @chartsFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get chartsFavorites;

  /// No description provided for @chartsFavoritesCount.
  ///
  /// In en, this message translates to:
  /// **'Favorites ({count})'**
  String chartsFavoritesCount(int count);

  /// No description provided for @chartsSaveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Save to favorites'**
  String get chartsSaveFavorite;

  /// No description provided for @chartsRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get chartsRemoveFavorite;

  /// No description provided for @chartsSourceBuiltIn.
  ///
  /// In en, this message translates to:
  /// **'Built-in'**
  String get chartsSourceBuiltIn;

  /// No description provided for @chartsSourceGenerated.
  ///
  /// In en, this message translates to:
  /// **'Generated'**
  String get chartsSourceGenerated;

  /// No description provided for @chartsDifficultyEasy.
  ///
  /// In en, this message translates to:
  /// **'Easy'**
  String get chartsDifficultyEasy;

  /// No description provided for @chartsDifficultyIntermediate.
  ///
  /// In en, this message translates to:
  /// **'Intermediate'**
  String get chartsDifficultyIntermediate;

  /// No description provided for @chartsDifficultyAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get chartsDifficultyAdvanced;

  /// No description provided for @chartsConfidence.
  ///
  /// In en, this message translates to:
  /// **'{percent}% match'**
  String chartsConfidence(int percent);

  /// No description provided for @chartsVoicingNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get chartsVoicingNotes;

  /// No description provided for @chartsVoicingIntervals.
  ///
  /// In en, this message translates to:
  /// **'Intervals'**
  String get chartsVoicingIntervals;

  /// No description provided for @chartsFretsLabel.
  ///
  /// In en, this message translates to:
  /// **'Frets'**
  String get chartsFretsLabel;

  /// No description provided for @chartsFingersLabel.
  ///
  /// In en, this message translates to:
  /// **'Fingers'**
  String get chartsFingersLabel;

  /// No description provided for @chartsBaseFretLabel.
  ///
  /// In en, this message translates to:
  /// **'Fret {fret}'**
  String chartsBaseFretLabel(int fret);

  /// No description provided for @chartsCopyChordPro.
  ///
  /// In en, this message translates to:
  /// **'Copy ChordPro define'**
  String get chartsCopyChordPro;

  /// No description provided for @chartsCopiedChordPro.
  ///
  /// In en, this message translates to:
  /// **'Copied ChordPro definition.'**
  String get chartsCopiedChordPro;

  /// No description provided for @chartsStarterHeading.
  ///
  /// In en, this message translates to:
  /// **'Popular chords'**
  String get chartsStarterHeading;

  /// No description provided for @chartsResultsSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} chart(s) for {chord}'**
  String chartsResultsSummary(int count, String chord);

  /// No description provided for @chartsInvalidQuery.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid chord name such as C, F#m7, D/F#, or G7#9.'**
  String get chartsInvalidQuery;

  /// No description provided for @chartsNoResults.
  ///
  /// In en, this message translates to:
  /// **'No playable charts found for \"{chord}\" on {instrument}.'**
  String chartsNoResults(String chord, String instrument);

  /// No description provided for @chartsNoFavorites.
  ///
  /// In en, this message translates to:
  /// **'No favorite charts saved for {instrument} yet.'**
  String chartsNoFavorites(String instrument);

  /// No description provided for @chartsStringTuning.
  ///
  /// In en, this message translates to:
  /// **'Tuning: {tuning}'**
  String chartsStringTuning(String tuning);

  /// No description provided for @chartsBarreLabel.
  ///
  /// In en, this message translates to:
  /// **'Barre fret {fret}'**
  String chartsBarreLabel(int fret);

  /// No description provided for @chartsFretSpanLabel.
  ///
  /// In en, this message translates to:
  /// **'Span: {span} fret(s)'**
  String chartsFretSpanLabel(int span);

  /// No description provided for @chartsLeftHanded.
  ///
  /// In en, this message translates to:
  /// **'Left-handed'**
  String get chartsLeftHanded;

  /// No description provided for @chartsAllInstruments.
  ///
  /// In en, this message translates to:
  /// **'All instruments'**
  String get chartsAllInstruments;

  /// No description provided for @chartsShowAllVoicings.
  ///
  /// In en, this message translates to:
  /// **'All voicings'**
  String get chartsShowAllVoicings;

  /// No description provided for @chartsInsertDefine.
  ///
  /// In en, this message translates to:
  /// **'Insert ChordPro define'**
  String get chartsInsertDefine;

  /// No description provided for @chartsLoadFavoritesError.
  ///
  /// In en, this message translates to:
  /// **'Unable to load saved favorite charts.'**
  String get chartsLoadFavoritesError;

  /// No description provided for @chartsSaveFavoriteError.
  ///
  /// In en, this message translates to:
  /// **'Unable to update favorite chart.'**
  String get chartsSaveFavoriteError;

  /// No description provided for @chartsOpenPicker.
  ///
  /// In en, this message translates to:
  /// **'Chord charts'**
  String get chartsOpenPicker;

  /// No description provided for @chartsClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get chartsClose;

  /// No description provided for @chartsVoicingOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get chartsVoicingOpen;

  /// No description provided for @chartsVoicingOpenRock.
  ///
  /// In en, this message translates to:
  /// **'Open rock'**
  String get chartsVoicingOpenRock;

  /// No description provided for @chartsVoicingOpenSlash.
  ///
  /// In en, this message translates to:
  /// **'Open slash'**
  String get chartsVoicingOpenSlash;

  /// No description provided for @chartsVoicingCompactOpen.
  ///
  /// In en, this message translates to:
  /// **'Compact open'**
  String get chartsVoicingCompactOpen;

  /// No description provided for @chartsVoicingBarre.
  ///
  /// In en, this message translates to:
  /// **'Barre'**
  String get chartsVoicingBarre;

  /// No description provided for @chartsVoicingBarreAtFret.
  ///
  /// In en, this message translates to:
  /// **'Barre (fret {fret})'**
  String chartsVoicingBarreAtFret(int fret);

  /// No description provided for @chartsVoicingSlashAtFret.
  ///
  /// In en, this message translates to:
  /// **'Slash voicing (fret {fret})'**
  String chartsVoicingSlashAtFret(int fret);

  /// No description provided for @chartsVoicingInversionAtFret.
  ///
  /// In en, this message translates to:
  /// **'Inversion (fret {fret})'**
  String chartsVoicingInversionAtFret(int fret);

  /// No description provided for @chartsVoicingOpenVoicing.
  ///
  /// In en, this message translates to:
  /// **'Open voicing'**
  String get chartsVoicingOpenVoicing;

  /// No description provided for @chartsVoicingPosition.
  ///
  /// In en, this message translates to:
  /// **'Position {fret}'**
  String chartsVoicingPosition(int fret);

  /// No description provided for @chartsVoicingWithFret.
  ///
  /// In en, this message translates to:
  /// **'{label} (fret {fret})'**
  String chartsVoicingWithFret(String label, int fret);

  /// No description provided for @relinkBrokenLinkLabel.
  ///
  /// In en, this message translates to:
  /// **'Current broken link:\n{path}'**
  String relinkBrokenLinkLabel(String path);

  /// No description provided for @relinkTargetPathLabel.
  ///
  /// In en, this message translates to:
  /// **'Target Song Relative Path'**
  String get relinkTargetPathLabel;

  /// No description provided for @relinkSelectFromLibrary.
  ///
  /// In en, this message translates to:
  /// **'Or select from current library:'**
  String get relinkSelectFromLibrary;

  /// No description provided for @libraryScanWarnings.
  ///
  /// In en, this message translates to:
  /// **'Some library paths could not be read ({count}).'**
  String libraryScanWarnings(int count);

  /// No description provided for @metadataTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Metadata'**
  String get metadataTitle;

  /// No description provided for @metadataOpenAction.
  ///
  /// In en, this message translates to:
  /// **'Import metadata'**
  String get metadataOpenAction;

  /// No description provided for @metadataSearchSection.
  ///
  /// In en, this message translates to:
  /// **'MusicBrainz Search'**
  String get metadataSearchSection;

  /// No description provided for @metadataReviewSection.
  ///
  /// In en, this message translates to:
  /// **'Review Changes'**
  String get metadataReviewSection;

  /// No description provided for @metadataSearchTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Song title'**
  String get metadataSearchTitleLabel;

  /// No description provided for @metadataSearchArtistLabel.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get metadataSearchArtistLabel;

  /// No description provided for @metadataSearchReleaseLabel.
  ///
  /// In en, this message translates to:
  /// **'Release / album (optional)'**
  String get metadataSearchReleaseLabel;

  /// No description provided for @metadataSearchButton.
  ///
  /// In en, this message translates to:
  /// **'Search MusicBrainz'**
  String get metadataSearchButton;

  /// No description provided for @metadataRefreshButton.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get metadataRefreshButton;

  /// No description provided for @metadataUseFilenameButton.
  ///
  /// In en, this message translates to:
  /// **'Fill from filename'**
  String get metadataUseFilenameButton;

  /// No description provided for @metadataAttribution.
  ///
  /// In en, this message translates to:
  /// **'Metadata provided by MusicBrainz (musicbrainz.org).'**
  String get metadataAttribution;

  /// No description provided for @metadataCachedNotice.
  ///
  /// In en, this message translates to:
  /// **'Loaded from local offline cache.'**
  String get metadataCachedNotice;

  /// No description provided for @metadataOfflineNotice.
  ///
  /// In en, this message translates to:
  /// **'You appear to be offline or MusicBrainz is unreachable. Core workflows remain available.'**
  String get metadataOfflineNotice;

  /// No description provided for @metadataLookupError.
  ///
  /// In en, this message translates to:
  /// **'Metadata lookup failed: {error}'**
  String metadataLookupError(String error);

  /// No description provided for @metadataNoMatchMessage.
  ///
  /// In en, this message translates to:
  /// **'No confident MusicBrainz match was found.'**
  String get metadataNoMatchMessage;

  /// No description provided for @metadataNoMatchManualHint.
  ///
  /// In en, this message translates to:
  /// **'You can still enter or edit metadata fields manually below before applying.'**
  String get metadataNoMatchManualHint;

  /// No description provided for @metadataNoMatchDisabledHint.
  ///
  /// In en, this message translates to:
  /// **'Manual editing on no-match is disabled in Metadata Preferences.'**
  String get metadataNoMatchDisabledHint;

  /// No description provided for @metadataCandidatesHeading.
  ///
  /// In en, this message translates to:
  /// **'Matches ({count})'**
  String metadataCandidatesHeading(int count);

  /// No description provided for @metadataMatchScore.
  ///
  /// In en, this message translates to:
  /// **'{score}% score'**
  String metadataMatchScore(int score);

  /// No description provided for @metadataReleaseLabel.
  ///
  /// In en, this message translates to:
  /// **'Release'**
  String get metadataReleaseLabel;

  /// No description provided for @metadataCurrentValue.
  ///
  /// In en, this message translates to:
  /// **'Current: {value}'**
  String metadataCurrentValue(String value);

  /// No description provided for @metadataCurrentMissing.
  ///
  /// In en, this message translates to:
  /// **'Current: (missing)'**
  String get metadataCurrentMissing;

  /// No description provided for @metadataOverwriteBadge.
  ///
  /// In en, this message translates to:
  /// **'Overwrite existing'**
  String get metadataOverwriteBadge;

  /// No description provided for @metadataFillMissingBadge.
  ///
  /// In en, this message translates to:
  /// **'Fill missing'**
  String get metadataFillMissingBadge;

  /// No description provided for @metadataOverwriteAllToggle.
  ///
  /// In en, this message translates to:
  /// **'Allow overwriting existing fields'**
  String get metadataOverwriteAllToggle;

  /// No description provided for @metadataSelectMissingOnly.
  ///
  /// In en, this message translates to:
  /// **'Missing fields only'**
  String get metadataSelectMissingOnly;

  /// No description provided for @metadataMultiValueHint.
  ///
  /// In en, this message translates to:
  /// **'Separate multiple names with commas or new lines (saved as repeated directives).'**
  String get metadataMultiValueHint;

  /// No description provided for @metadataApplyButton.
  ///
  /// In en, this message translates to:
  /// **'Apply Selected Metadata'**
  String get metadataApplyButton;

  /// No description provided for @metadataAppliedMessage.
  ///
  /// In en, this message translates to:
  /// **'Applied {count} metadata field(s).'**
  String metadataAppliedMessage(int count);

  /// No description provided for @metadataNoFieldsSelected.
  ///
  /// In en, this message translates to:
  /// **'Select at least one metadata field to apply.'**
  String get metadataNoFieldsSelected;

  /// No description provided for @metadataFieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get metadataFieldTitle;

  /// No description provided for @metadataPrefsHeading.
  ///
  /// In en, this message translates to:
  /// **'Metadata Lookup (MusicBrainz)'**
  String get metadataPrefsHeading;

  /// No description provided for @metadataPrefsFilenameMatching.
  ///
  /// In en, this message translates to:
  /// **'Filename matching'**
  String get metadataPrefsFilenameMatching;

  /// No description provided for @metadataPrefsFilenameMatchingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pre-fill search terms from the song filename.'**
  String get metadataPrefsFilenameMatchingSubtitle;

  /// No description provided for @metadataPrefsAutomaticLookup.
  ///
  /// In en, this message translates to:
  /// **'Automatic lookup'**
  String get metadataPrefsAutomaticLookup;

  /// No description provided for @metadataPrefsAutomaticLookupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Automatically query MusicBrainz when opening metadata import.'**
  String get metadataPrefsAutomaticLookupSubtitle;

  /// No description provided for @metadataPrefsReleaseSelection.
  ///
  /// In en, this message translates to:
  /// **'Multiple release selection'**
  String get metadataPrefsReleaseSelection;

  /// No description provided for @metadataPrefsReleaseAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask me (show release selector)'**
  String get metadataPrefsReleaseAsk;

  /// No description provided for @metadataPrefsReleaseEarliest.
  ///
  /// In en, this message translates to:
  /// **'Automatically pick earliest release'**
  String get metadataPrefsReleaseEarliest;

  /// No description provided for @metadataPrefsReleaseBest.
  ///
  /// In en, this message translates to:
  /// **'Automatically pick best official match'**
  String get metadataPrefsReleaseBest;

  /// No description provided for @metadataPrefsNoMatchBehavior.
  ///
  /// In en, this message translates to:
  /// **'When no confident match is found'**
  String get metadataPrefsNoMatchBehavior;

  /// No description provided for @metadataPrefsNoMatchManual.
  ///
  /// In en, this message translates to:
  /// **'Allow manual editing in review'**
  String get metadataPrefsNoMatchManual;

  /// No description provided for @metadataPrefsNoMatchMessageOnly.
  ///
  /// In en, this message translates to:
  /// **'Show no-match message only'**
  String get metadataPrefsNoMatchMessageOnly;

  /// No description provided for @metadataPrefsClearCache.
  ///
  /// In en, this message translates to:
  /// **'Clear metadata cache'**
  String get metadataPrefsClearCache;

  /// No description provided for @metadataPrefsCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Metadata lookup cache cleared.'**
  String get metadataPrefsCacheCleared;

  /// No description provided for @themePreferencesHeading.
  ///
  /// In en, this message translates to:
  /// **'Appearance Theme'**
  String get themePreferencesHeading;

  /// No description provided for @themeGreenLight.
  ///
  /// In en, this message translates to:
  /// **'Green Light'**
  String get themeGreenLight;

  /// No description provided for @themeGreenDark.
  ///
  /// In en, this message translates to:
  /// **'Green Dark'**
  String get themeGreenDark;

  /// No description provided for @themeBlueLight.
  ///
  /// In en, this message translates to:
  /// **'Blue Light'**
  String get themeBlueLight;

  /// No description provided for @themeBlueDark.
  ///
  /// In en, this message translates to:
  /// **'Blue Dark'**
  String get themeBlueDark;

  /// No description provided for @gigStartTimeHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 19:30'**
  String get gigStartTimeHint;

  /// No description provided for @metadataDirectivePreview.
  ///
  /// In en, this message translates to:
  /// **'ChordPro directives to write'**
  String get metadataDirectivePreview;

  /// No description provided for @dataTransferTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup & Restore'**
  String get dataTransferTitle;

  /// No description provided for @dataTransferPrefsHeading.
  ///
  /// In en, this message translates to:
  /// **'Backup & Restore (Import / Export)'**
  String get dataTransferPrefsHeading;

  /// No description provided for @dataTransferOpenButton.
  ///
  /// In en, this message translates to:
  /// **'Import or Export Data'**
  String get dataTransferOpenButton;

  /// No description provided for @dataTransferOpenSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Export or restore gigs, favorites, custom directives, settings, and songs as a portable ZIP archive.'**
  String get dataTransferOpenSubtitle;

  /// No description provided for @dataTransferExportTab.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get dataTransferExportTab;

  /// No description provided for @dataTransferImportTab.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get dataTransferImportTab;

  /// No description provided for @dataTransferSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get dataTransferSelectAll;

  /// No description provided for @dataTransferClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get dataTransferClearAll;

  /// No description provided for @dataTransferCategoryGigs.
  ///
  /// In en, this message translates to:
  /// **'Gigs & Sets'**
  String get dataTransferCategoryGigs;

  /// No description provided for @dataTransferCategoryFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorite Chord Charts'**
  String get dataTransferCategoryFavorites;

  /// No description provided for @dataTransferCategoryDirectives.
  ///
  /// In en, this message translates to:
  /// **'Custom Directives'**
  String get dataTransferCategoryDirectives;

  /// No description provided for @dataTransferCategorySettings.
  ///
  /// In en, this message translates to:
  /// **'Settings & Preferences'**
  String get dataTransferCategorySettings;

  /// No description provided for @dataTransferCategorySongs.
  ///
  /// In en, this message translates to:
  /// **'Song Files'**
  String get dataTransferCategorySongs;

  /// No description provided for @dataTransferNoItems.
  ///
  /// In en, this message translates to:
  /// **'No items available.'**
  String get dataTransferNoItems;

  /// No description provided for @dataTransferExportButton.
  ///
  /// In en, this message translates to:
  /// **'Export to ZIP'**
  String get dataTransferExportButton;

  /// No description provided for @dataTransferExportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Backup exported to {path}.'**
  String dataTransferExportSuccess(String path);

  /// No description provided for @dataTransferExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed: {error}'**
  String dataTransferExportFailed(String error);

  /// No description provided for @dataTransferPickArchiveButton.
  ///
  /// In en, this message translates to:
  /// **'Choose ZIP Archive'**
  String get dataTransferPickArchiveButton;

  /// No description provided for @dataTransferImportButton.
  ///
  /// In en, this message translates to:
  /// **'Import Selected'**
  String get dataTransferImportButton;

  /// No description provided for @dataTransferArchiveLoaded.
  ///
  /// In en, this message translates to:
  /// **'Loaded {fileName} (schema v{version}).'**
  String dataTransferArchiveLoaded(String fileName, int version);

  /// No description provided for @dataTransferArchiveInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid backup archive: {error}'**
  String dataTransferArchiveInvalid(String error);

  /// No description provided for @dataTransferImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed and all changes were rolled back: {error}'**
  String dataTransferImportFailed(String error);

  /// No description provided for @dataTransferImportCancelled.
  ///
  /// In en, this message translates to:
  /// **'Import cancelled. No changes were made.'**
  String get dataTransferImportCancelled;

  /// No description provided for @dataTransferConflictTitle.
  ///
  /// In en, this message translates to:
  /// **'Overwrite existing item?'**
  String get dataTransferConflictTitle;

  /// No description provided for @dataTransferConflictBody.
  ///
  /// In en, this message translates to:
  /// **'\"{label}\" already exists locally and differs from the archive.'**
  String dataTransferConflictBody(String label);

  /// No description provided for @dataTransferConflictExisting.
  ///
  /// In en, this message translates to:
  /// **'Local: {summary}'**
  String dataTransferConflictExisting(String summary);

  /// No description provided for @dataTransferConflictIncoming.
  ///
  /// In en, this message translates to:
  /// **'Archive: {summary}'**
  String dataTransferConflictIncoming(String summary);

  /// No description provided for @dataTransferActionOverwrite.
  ///
  /// In en, this message translates to:
  /// **'Overwrite'**
  String get dataTransferActionOverwrite;

  /// No description provided for @dataTransferActionSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get dataTransferActionSkip;

  /// No description provided for @dataTransferActionOverwriteAll.
  ///
  /// In en, this message translates to:
  /// **'Overwrite All'**
  String get dataTransferActionOverwriteAll;

  /// No description provided for @dataTransferActionSkipAll.
  ///
  /// In en, this message translates to:
  /// **'Skip All'**
  String get dataTransferActionSkipAll;

  /// No description provided for @dataTransferSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Complete'**
  String get dataTransferSummaryTitle;

  /// No description provided for @dataTransferSummaryCounts.
  ///
  /// In en, this message translates to:
  /// **'Imported: {imported} · Overwritten: {overwritten} · Skipped: {skipped}'**
  String dataTransferSummaryCounts(int imported, int overwritten, int skipped);

  /// No description provided for @dataTransferSummaryIdenticalSongs.
  ///
  /// In en, this message translates to:
  /// **'Identical local songs retained without prompting: {count}'**
  String dataTransferSummaryIdenticalSongs(int count);

  /// No description provided for @dataTransferWarningsHeading.
  ///
  /// In en, this message translates to:
  /// **'Archive warnings ({count})'**
  String dataTransferWarningsHeading(int count);

  /// No description provided for @dataTransferNoLibraryWarning.
  ///
  /// In en, this message translates to:
  /// **'No song library folder is configured; song files cannot be exported or extracted until a folder is chosen.'**
  String get dataTransferNoLibraryWarning;

  /// No description provided for @dataTransferExportDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Export BandMole Backup'**
  String get dataTransferExportDialogTitle;

  /// No description provided for @dataTransferSetCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 set} other{{count} sets}}'**
  String dataTransferSetCount(int count);

  /// No description provided for @dataTransferByteCount.
  ///
  /// In en, this message translates to:
  /// **'{count} bytes'**
  String dataTransferByteCount(int count);

  /// No description provided for @dataTransferSettingTheme.
  ///
  /// In en, this message translates to:
  /// **'Appearance theme'**
  String get dataTransferSettingTheme;

  /// No description provided for @dataTransferSettingChartInstrument.
  ///
  /// In en, this message translates to:
  /// **'Active chart instrument'**
  String get dataTransferSettingChartInstrument;

  /// No description provided for @dataTransferSettingLeftHanded.
  ///
  /// In en, this message translates to:
  /// **'Left-handed chord diagrams'**
  String get dataTransferSettingLeftHanded;

  /// No description provided for @dataTransferSettingDefaultFontSize.
  ///
  /// In en, this message translates to:
  /// **'Default lyrics font size'**
  String get dataTransferSettingDefaultFontSize;

  /// No description provided for @dataTransferSettingEditorHintDismissed.
  ///
  /// In en, this message translates to:
  /// **'ChordPro editor hint dismissed'**
  String get dataTransferSettingEditorHintDismissed;

  /// No description provided for @dataTransferSettingMetadataPrefs.
  ///
  /// In en, this message translates to:
  /// **'Metadata lookup preferences'**
  String get dataTransferSettingMetadataPrefs;

  /// No description provided for @dataTransferSettingEditorChords.
  ///
  /// In en, this message translates to:
  /// **'Custom editor chord palette'**
  String get dataTransferSettingEditorChords;

  /// No description provided for @dataTransferValueEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get dataTransferValueEnabled;

  /// No description provided for @dataTransferValueDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get dataTransferValueDisabled;

  /// No description provided for @dataTransferValueCustomConfig.
  ///
  /// In en, this message translates to:
  /// **'Custom configuration'**
  String get dataTransferValueCustomConfig;

  /// No description provided for @dataTransferErrorCorruptedZip.
  ///
  /// In en, this message translates to:
  /// **'The selected file is not a valid or readable BandMole ZIP archive.'**
  String get dataTransferErrorCorruptedZip;

  /// No description provided for @dataTransferErrorMissingManifest.
  ///
  /// In en, this message translates to:
  /// **'The backup archive is missing manifest.json.'**
  String get dataTransferErrorMissingManifest;

  /// No description provided for @dataTransferErrorUnsupportedVersion.
  ///
  /// In en, this message translates to:
  /// **'This backup archive uses an unsupported schema version.'**
  String get dataTransferErrorUnsupportedVersion;

  /// No description provided for @dataTransferErrorInvalidSchema.
  ///
  /// In en, this message translates to:
  /// **'The backup archive contains invalid or incomplete data.'**
  String get dataTransferErrorInvalidSchema;

  /// No description provided for @dataTransferErrorUnsafePath.
  ///
  /// In en, this message translates to:
  /// **'The backup archive contains an invalid or unsafe song path.'**
  String get dataTransferErrorUnsafePath;

  /// No description provided for @switchToLightMode.
  ///
  /// In en, this message translates to:
  /// **'Switch to light mode'**
  String get switchToLightMode;

  /// No description provided for @switchToDarkMode.
  ///
  /// In en, this message translates to:
  /// **'Switch to dark mode'**
  String get switchToDarkMode;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @prefDarkModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Dark mode'**
  String get prefDarkModeTitle;

  /// No description provided for @prefDarkModeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Low-glare dark appearance for stage use.'**
  String get prefDarkModeSubtitle;

  /// No description provided for @moreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get moreActions;

  /// No description provided for @songCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 song} other{{count} songs}}'**
  String songCount(int count);

  /// No description provided for @noLibraryEmptyGuidance.
  ///
  /// In en, this message translates to:
  /// **'Choose a folder containing your ChordPro or text music files.'**
  String get noLibraryEmptyGuidance;

  /// No description provided for @songControlsText.
  ///
  /// In en, this message translates to:
  /// **'TEXT'**
  String get songControlsText;

  /// No description provided for @songControlsKey.
  ///
  /// In en, this message translates to:
  /// **'KEY'**
  String get songControlsKey;

  /// No description provided for @songControlsScroll.
  ///
  /// In en, this message translates to:
  /// **'SCROLL'**
  String get songControlsScroll;

  /// No description provided for @songControlsSpeed.
  ///
  /// In en, this message translates to:
  /// **'SPEED'**
  String get songControlsSpeed;

  /// No description provided for @webSessionOnlyLibraryHint.
  ///
  /// In en, this message translates to:
  /// **'Browser session only — edits stay in memory until you export a backup or switch to Chrome/Edge for direct folder writes.'**
  String get webSessionOnlyLibraryHint;

  /// No description provided for @charCheckAction.
  ///
  /// In en, this message translates to:
  /// **'Check characters'**
  String get charCheckAction;

  /// No description provided for @charCheckInspectAndFix.
  ///
  /// In en, this message translates to:
  /// **'Inspect & Fix Characters'**
  String get charCheckInspectAndFix;

  /// No description provided for @charCheckBannerSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 character compatibility issue detected in this song.} other{{count} character compatibility issues detected in this song.}}'**
  String charCheckBannerSummary(int count);

  /// No description provided for @charCheckDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Character Compatibility Check'**
  String get charCheckDialogTitle;

  /// No description provided for @charCheckNoIssues.
  ///
  /// In en, this message translates to:
  /// **'No character compatibility issues found. This file is clean across platforms.'**
  String get charCheckNoIssues;

  /// No description provided for @charCheckSelectAllSafe.
  ///
  /// In en, this message translates to:
  /// **'Select all safe fixes'**
  String get charCheckSelectAllSafe;

  /// No description provided for @charCheckClearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear selection'**
  String get charCheckClearSelection;

  /// No description provided for @charCheckApplySelected.
  ///
  /// In en, this message translates to:
  /// **'Apply selected ({count})'**
  String charCheckApplySelected(int count);

  /// No description provided for @charCheckAppliedMessage.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Applied 1 character fix. Review and save when ready.} other{Applied {count} character fixes. Review and save when ready.}}'**
  String charCheckAppliedMessage(int count);

  /// No description provided for @charCheckReadOnlyPlainTextNote.
  ///
  /// In en, this message translates to:
  /// **'Applying fixes repairs the text buffer so you can save this plain-text file directly, or click Convert to ChordPro to save a separate .chopro copy.'**
  String get charCheckReadOnlyPlainTextNote;

  /// No description provided for @charCheckPlainTextRepairedNotice.
  ///
  /// In en, this message translates to:
  /// **'Character fixes applied. Save to update this text file, or choose Convert to ChordPro to save a separate .chopro file.'**
  String get charCheckPlainTextRepairedNotice;

  /// No description provided for @charCheckCategoryEncoding.
  ///
  /// In en, this message translates to:
  /// **'Encoding & Corrupt Bytes'**
  String get charCheckCategoryEncoding;

  /// No description provided for @charCheckCategorySyntax.
  ///
  /// In en, this message translates to:
  /// **'Syntax-Breaking & Invisible Characters'**
  String get charCheckCategorySyntax;

  /// No description provided for @charCheckCategoryTypography.
  ///
  /// In en, this message translates to:
  /// **'Typography & Font Portability'**
  String get charCheckCategoryTypography;

  /// No description provided for @charCheckCategoryLineEndings.
  ///
  /// In en, this message translates to:
  /// **'Line Endings'**
  String get charCheckCategoryLineEndings;

  /// No description provided for @charCheckLineCol.
  ///
  /// In en, this message translates to:
  /// **'Line {line}, Col {col} · {codePoint}'**
  String charCheckLineCol(int line, int col, String codePoint);

  /// No description provided for @charCheckReplaceWith.
  ///
  /// In en, this message translates to:
  /// **'Replace with: {replacement}'**
  String charCheckReplaceWith(String replacement);

  /// No description provided for @charCheckRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove character'**
  String get charCheckRemove;

  /// No description provided for @charCheckDescInvalidUtf8.
  ///
  /// In en, this message translates to:
  /// **'Invalid UTF-8 byte (likely Windows-1252 / Latin-1) that may display as a replacement symbol.'**
  String get charCheckDescInvalidUtf8;

  /// No description provided for @charCheckDescReplacementChar.
  ///
  /// In en, this message translates to:
  /// **'Replacement character (U+FFFD) indicating previously lost encoding data.'**
  String get charCheckDescReplacementChar;

  /// No description provided for @charCheckDescZeroWidth.
  ///
  /// In en, this message translates to:
  /// **'Invisible zero-width or mid-file BOM character that can break search or formatting.'**
  String get charCheckDescZeroWidth;

  /// No description provided for @charCheckDescControlChar.
  ///
  /// In en, this message translates to:
  /// **'Non-printable control character that may render inconsistently across platforms.'**
  String get charCheckDescControlChar;

  /// No description provided for @charCheckDescNbsp.
  ///
  /// In en, this message translates to:
  /// **'Non-breaking space that can disrupt word wrapping or ChordPro directive parsing.'**
  String get charCheckDescNbsp;

  /// No description provided for @charCheckDescFullWidth.
  ///
  /// In en, this message translates to:
  /// **'Full-width delimiter that prevents ChordPro chords or directives from being recognized.'**
  String get charCheckDescFullWidth;

  /// No description provided for @charCheckDescSmartQuote.
  ///
  /// In en, this message translates to:
  /// **'Curly/smart quote that may render inconsistently in monospace or legacy fonts.'**
  String get charCheckDescSmartQuote;

  /// No description provided for @charCheckDescTypographicDash.
  ///
  /// In en, this message translates to:
  /// **'Typographic dash (en/em dash) that can be normalized to a standard hyphen.'**
  String get charCheckDescTypographicDash;

  /// No description provided for @charCheckDescEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Single-character ellipsis that can be normalized to three standard periods.'**
  String get charCheckDescEllipsis;

  /// No description provided for @charCheckDescUnicodeAccidental.
  ///
  /// In en, this message translates to:
  /// **'Unicode sharp/flat inside a chord or key directive; ASCII #/b is universally supported.'**
  String get charCheckDescUnicodeAccidental;

  /// No description provided for @charCheckDescLineEnding.
  ///
  /// In en, this message translates to:
  /// **'Legacy or mixed line ending that can cause inconsistent display across operating systems.'**
  String get charCheckDescLineEnding;

  /// No description provided for @charCheckDescUtf16.
  ///
  /// In en, this message translates to:
  /// **'File is UTF-16 encoded instead of UTF-8. Converting to UTF-8 restores readable text across all platforms.'**
  String get charCheckDescUtf16;

  /// No description provided for @charCheckConvertUtf16.
  ///
  /// In en, this message translates to:
  /// **'Convert file from {encoding} to UTF-8'**
  String charCheckConvertUtf16(String encoding);

  /// No description provided for @charCheckJumpToLine.
  ///
  /// In en, this message translates to:
  /// **'Jump to line {line}'**
  String charCheckJumpToLine(int line);

  /// No description provided for @charCheckCustomReplacementHint.
  ///
  /// In en, this message translates to:
  /// **'Replacement text (optional)'**
  String get charCheckCustomReplacementHint;

  /// No description provided for @charCheckToggleCategory.
  ///
  /// In en, this message translates to:
  /// **'Toggle all in category'**
  String get charCheckToggleCategory;

  /// No description provided for @paletteChordsTab.
  ///
  /// In en, this message translates to:
  /// **'Chords'**
  String get paletteChordsTab;

  /// No description provided for @paletteDirectivesTab.
  ///
  /// In en, this message translates to:
  /// **'Directives'**
  String get paletteDirectivesTab;

  /// No description provided for @paletteToggleShow.
  ///
  /// In en, this message translates to:
  /// **'Show palette'**
  String get paletteToggleShow;

  /// No description provided for @paletteToggleHide.
  ///
  /// In en, this message translates to:
  /// **'Hide palette'**
  String get paletteToggleHide;

  /// No description provided for @paletteInThisSong.
  ///
  /// In en, this message translates to:
  /// **'In this song'**
  String get paletteInThisSong;

  /// No description provided for @paletteKeyChords.
  ///
  /// In en, this message translates to:
  /// **'Key of {key}'**
  String paletteKeyChords(String key);

  /// No description provided for @paletteFavoritesAndCustom.
  ///
  /// In en, this message translates to:
  /// **'Palette'**
  String get paletteFavoritesAndCustom;

  /// No description provided for @paletteSearchChord.
  ///
  /// In en, this message translates to:
  /// **'Search chord...'**
  String get paletteSearchChord;

  /// No description provided for @paletteRecentDirectives.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get paletteRecentDirectives;

  /// No description provided for @paletteFilterDirectivesHint.
  ///
  /// In en, this message translates to:
  /// **'Filter directives (name, alias, hint)...'**
  String get paletteFilterDirectivesHint;

  /// No description provided for @paletteCategoryAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get paletteCategoryAll;

  /// No description provided for @paletteCategoryMetadata.
  ///
  /// In en, this message translates to:
  /// **'Metadata'**
  String get paletteCategoryMetadata;

  /// No description provided for @paletteCategorySections.
  ///
  /// In en, this message translates to:
  /// **'Sections'**
  String get paletteCategorySections;

  /// No description provided for @paletteCategoryFormatting.
  ///
  /// In en, this message translates to:
  /// **'Formatting'**
  String get paletteCategoryFormatting;

  /// No description provided for @paletteCategoryChords.
  ///
  /// In en, this message translates to:
  /// **'Chords & Diagrams'**
  String get paletteCategoryChords;

  /// No description provided for @paletteCategoryStyling.
  ///
  /// In en, this message translates to:
  /// **'Styling & Layout'**
  String get paletteCategoryStyling;

  /// No description provided for @paletteCategoryDelegated.
  ///
  /// In en, this message translates to:
  /// **'Delegated'**
  String get paletteCategoryDelegated;

  /// No description provided for @paletteCategoryCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get paletteCategoryCustom;

  /// No description provided for @paletteFavoriteChords.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get paletteFavoriteChords;

  /// No description provided for @chartsInsertInlineChord.
  ///
  /// In en, this message translates to:
  /// **'Insert [chord]'**
  String get chartsInsertInlineChord;

  /// No description provided for @dataTransferSettingRecentDirectives.
  ///
  /// In en, this message translates to:
  /// **'Recent editor directives'**
  String get dataTransferSettingRecentDirectives;

  /// No description provided for @dataTransferSettingPaletteCollapsed.
  ///
  /// In en, this message translates to:
  /// **'Editor palette collapsed'**
  String get dataTransferSettingPaletteCollapsed;

  /// No description provided for @conversionPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Convert to ChordPro'**
  String get conversionPreviewTitle;

  /// No description provided for @conversionPreviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Review detected elements before converting. Your original .txt file remains untouched on disk.'**
  String get conversionPreviewSubtitle;

  /// No description provided for @conversionCategoryMetadata.
  ///
  /// In en, this message translates to:
  /// **'Metadata headers ({count})'**
  String conversionCategoryMetadata(int count);

  /// No description provided for @conversionCategoryChordDefs.
  ///
  /// In en, this message translates to:
  /// **'Chord definitions ({count})'**
  String conversionCategoryChordDefs(int count);

  /// No description provided for @conversionCategorySections.
  ///
  /// In en, this message translates to:
  /// **'Sections wrapped ({count})'**
  String conversionCategorySections(int count);

  /// No description provided for @conversionCategoryTablature.
  ///
  /// In en, this message translates to:
  /// **'Tablature blocks ({count})'**
  String conversionCategoryTablature(int count);

  /// No description provided for @conversionCategoryChords.
  ///
  /// In en, this message translates to:
  /// **'Chords & grids ({count})'**
  String conversionCategoryChords(int count);

  /// No description provided for @conversionAmbiguousNotice.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 ambiguous line left unchanged (line {lines})} other{{count} ambiguous lines left unchanged (lines {lines})}}'**
  String conversionAmbiguousNotice(int count, String lines);

  /// No description provided for @conversionNoChangesDetected.
  ///
  /// In en, this message translates to:
  /// **'No structural changes detected; applying unlocks ChordPro editing.'**
  String get conversionNoChangesDetected;

  /// No description provided for @conversionTabBefore.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get conversionTabBefore;

  /// No description provided for @conversionTabAfter.
  ///
  /// In en, this message translates to:
  /// **'Converted ChordPro'**
  String get conversionTabAfter;

  /// No description provided for @conversionApplyAction.
  ///
  /// In en, this message translates to:
  /// **'Apply Conversion'**
  String get conversionApplyAction;

  /// No description provided for @outlineSongsInFile.
  ///
  /// In en, this message translates to:
  /// **'Songs in file'**
  String get outlineSongsInFile;

  /// No description provided for @chartsInstrumentGuitar7.
  ///
  /// In en, this message translates to:
  /// **'Guitar (7-string)'**
  String get chartsInstrumentGuitar7;

  /// No description provided for @chartsInstrumentBass5.
  ///
  /// In en, this message translates to:
  /// **'Bass Guitar (5-string)'**
  String get chartsInstrumentBass5;

  /// No description provided for @chartsInstrumentBaritoneUkulele.
  ///
  /// In en, this message translates to:
  /// **'Baritone Ukulele'**
  String get chartsInstrumentBaritoneUkulele;

  /// No description provided for @chartsInstrumentMandolin.
  ///
  /// In en, this message translates to:
  /// **'Mandolin'**
  String get chartsInstrumentMandolin;

  /// No description provided for @chartsInstrumentBanjo5.
  ///
  /// In en, this message translates to:
  /// **'Banjo (5-string)'**
  String get chartsInstrumentBanjo5;

  /// No description provided for @chartsInstrumentBanjoTenor.
  ///
  /// In en, this message translates to:
  /// **'Banjo (4-string Tenor)'**
  String get chartsInstrumentBanjoTenor;

  /// No description provided for @chartsInstrumentCavaquinho.
  ///
  /// In en, this message translates to:
  /// **'Cavaquinho / Cavaco'**
  String get chartsInstrumentCavaquinho;

  /// No description provided for @chartsInstrumentBouzouki.
  ///
  /// In en, this message translates to:
  /// **'Irish Bouzouki'**
  String get chartsInstrumentBouzouki;

  /// No description provided for @chartsInstrumentPiano.
  ///
  /// In en, this message translates to:
  /// **'Piano / Keyboard'**
  String get chartsInstrumentPiano;

  /// No description provided for @chartsGroupGuitar.
  ///
  /// In en, this message translates to:
  /// **'Guitars'**
  String get chartsGroupGuitar;

  /// No description provided for @chartsGroupBass.
  ///
  /// In en, this message translates to:
  /// **'Bass'**
  String get chartsGroupBass;

  /// No description provided for @chartsGroupUkulele.
  ///
  /// In en, this message translates to:
  /// **'Ukuleles'**
  String get chartsGroupUkulele;

  /// No description provided for @chartsGroupFolkAndWorld.
  ///
  /// In en, this message translates to:
  /// **'Folk & World'**
  String get chartsGroupFolkAndWorld;

  /// No description provided for @chartsGroupKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Keyboard'**
  String get chartsGroupKeyboard;

  /// No description provided for @chartsSelectInstrumentTitle.
  ///
  /// In en, this message translates to:
  /// **'Select Instrument'**
  String get chartsSelectInstrumentTitle;

  /// No description provided for @chartsFilterInstrumentsHint.
  ///
  /// In en, this message translates to:
  /// **'Filter instruments...'**
  String get chartsFilterInstrumentsHint;

  /// No description provided for @chartsTuningLabel.
  ///
  /// In en, this message translates to:
  /// **'Tuning'**
  String get chartsTuningLabel;

  /// No description provided for @chartsKeyboardTuning.
  ///
  /// In en, this message translates to:
  /// **'Standard Keyboard'**
  String get chartsKeyboardTuning;

  /// No description provided for @chartsManageCustomTunings.
  ///
  /// In en, this message translates to:
  /// **'Manage custom tunings'**
  String get chartsManageCustomTunings;

  /// No description provided for @chartsCustomTuningsTitle.
  ///
  /// In en, this message translates to:
  /// **'Custom Tunings'**
  String get chartsCustomTuningsTitle;

  /// No description provided for @chartsAddCustomTuning.
  ///
  /// In en, this message translates to:
  /// **'Add Custom Tuning'**
  String get chartsAddCustomTuning;

  /// No description provided for @chartsEditCustomTuning.
  ///
  /// In en, this message translates to:
  /// **'Edit Custom Tuning'**
  String get chartsEditCustomTuning;

  /// No description provided for @chartsCustomTuningNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Tuning name'**
  String get chartsCustomTuningNameLabel;

  /// No description provided for @chartsCustomTuningNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Open B, Drop C#'**
  String get chartsCustomTuningNameHint;

  /// No description provided for @chartsCustomTuningStringsLabel.
  ///
  /// In en, this message translates to:
  /// **'Strings'**
  String get chartsCustomTuningStringsLabel;

  /// No description provided for @chartsCustomTuningStringIndex.
  ///
  /// In en, this message translates to:
  /// **'String {index}'**
  String chartsCustomTuningStringIndex(int index);

  /// No description provided for @chartsCustomTuningPreview.
  ///
  /// In en, this message translates to:
  /// **'Notes: {notes}'**
  String chartsCustomTuningPreview(String notes);

  /// No description provided for @chartsCustomTuningSave.
  ///
  /// In en, this message translates to:
  /// **'Save Tuning'**
  String get chartsCustomTuningSave;

  /// No description provided for @chartsCustomTuningDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get chartsCustomTuningDelete;

  /// No description provided for @chartsCustomTuningEmpty.
  ///
  /// In en, this message translates to:
  /// **'No custom tunings saved for this instrument yet.'**
  String get chartsCustomTuningEmpty;

  /// No description provided for @chartsCustomTuningNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a tuning name.'**
  String get chartsCustomTuningNameRequired;

  /// No description provided for @chartsCustomTuningDuplicateName.
  ///
  /// In en, this message translates to:
  /// **'A tuning with this name already exists.'**
  String get chartsCustomTuningDuplicateName;

  /// No description provided for @chartsCustomTuningSaveError.
  ///
  /// In en, this message translates to:
  /// **'Unable to save custom tuning changes.'**
  String get chartsCustomTuningSaveError;

  /// No description provided for @chartsCustomTuningCancelEdit.
  ///
  /// In en, this message translates to:
  /// **'Cancel edit'**
  String get chartsCustomTuningCancelEdit;

  /// No description provided for @chartsKeysLabel.
  ///
  /// In en, this message translates to:
  /// **'Keys'**
  String get chartsKeysLabel;

  /// No description provided for @songTuningSuggestion.
  ///
  /// In en, this message translates to:
  /// **'Song tuning: {tuning}'**
  String songTuningSuggestion(String tuning);

  /// No description provided for @songTuningSwitchAction.
  ///
  /// In en, this message translates to:
  /// **'Switch Charts'**
  String get songTuningSwitchAction;

  /// No description provided for @songTuningDismissTooltip.
  ///
  /// In en, this message translates to:
  /// **'Dismiss tuning suggestion'**
  String get songTuningDismissTooltip;

  /// No description provided for @dataTransferCategoryCustomTunings.
  ///
  /// In en, this message translates to:
  /// **'Custom Tunings'**
  String get dataTransferCategoryCustomTunings;

  /// No description provided for @dataTransferSettingSelectedTunings.
  ///
  /// In en, this message translates to:
  /// **'Selected instrument tunings'**
  String get dataTransferSettingSelectedTunings;

  /// No description provided for @chartsBrowseChordsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Browse chord catalog'**
  String get chartsBrowseChordsTooltip;

  /// No description provided for @chartsShorthandHelpTooltip.
  ///
  /// In en, this message translates to:
  /// **'Chord notation help'**
  String get chartsShorthandHelpTooltip;

  /// No description provided for @chartsShorthandHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Chord Notation & Shorthand Help'**
  String get chartsShorthandHelpTitle;

  /// No description provided for @chartsShorthandFilterHint.
  ///
  /// In en, this message translates to:
  /// **'Filter by name, shorthand, alias, or example...'**
  String get chartsShorthandFilterHint;

  /// No description provided for @chartsShorthandCopyTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy chord example'**
  String get chartsShorthandCopyTooltip;

  /// No description provided for @chartsShorthandCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied {symbol} to clipboard.'**
  String chartsShorthandCopied(String symbol);

  /// No description provided for @chartsShorthandTryAction.
  ///
  /// In en, this message translates to:
  /// **'Try'**
  String get chartsShorthandTryAction;

  /// No description provided for @chartsShorthandInsertAction.
  ///
  /// In en, this message translates to:
  /// **'Insert'**
  String get chartsShorthandInsertAction;

  /// No description provided for @chartsShorthandAliasesLabel.
  ///
  /// In en, this message translates to:
  /// **'Aliases: {aliases}'**
  String chartsShorthandAliasesLabel(String aliases);

  /// No description provided for @chartsShorthandIntervalsLabel.
  ///
  /// In en, this message translates to:
  /// **'Intervals: {intervals}'**
  String chartsShorthandIntervalsLabel(String intervals);

  /// No description provided for @chartsShorthandNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No chord shorthand entries match your filter.'**
  String get chartsShorthandNoMatches;

  /// No description provided for @chartsCategoryAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get chartsCategoryAll;

  /// No description provided for @chartsCategoryTriads.
  ///
  /// In en, this message translates to:
  /// **'Triads'**
  String get chartsCategoryTriads;

  /// No description provided for @chartsCategoryDiminished.
  ///
  /// In en, this message translates to:
  /// **'Diminished & Half-Dim'**
  String get chartsCategoryDiminished;

  /// No description provided for @chartsCategoryAugmentedAltered.
  ///
  /// In en, this message translates to:
  /// **'Augmented & Altered 5ths'**
  String get chartsCategoryAugmentedAltered;

  /// No description provided for @chartsCategorySeventhsSixths.
  ///
  /// In en, this message translates to:
  /// **'Sevenths & Sixths'**
  String get chartsCategorySeventhsSixths;

  /// No description provided for @chartsCategoryExtended.
  ///
  /// In en, this message translates to:
  /// **'Extended (9, 11, 13)'**
  String get chartsCategoryExtended;

  /// No description provided for @chartsCategorySuspendedAdded.
  ///
  /// In en, this message translates to:
  /// **'Suspended & Added'**
  String get chartsCategorySuspendedAdded;

  /// No description provided for @chartsCategoryInversionsSlash.
  ///
  /// In en, this message translates to:
  /// **'Inversions & Slash'**
  String get chartsCategoryInversionsSlash;

  /// No description provided for @chartsCategoryPolychords.
  ///
  /// In en, this message translates to:
  /// **'Polychords'**
  String get chartsCategoryPolychords;

  /// No description provided for @chartsInversionLabel.
  ///
  /// In en, this message translates to:
  /// **'Inversion'**
  String get chartsInversionLabel;

  /// No description provided for @chartsInversionAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get chartsInversionAll;

  /// No description provided for @chartsInversionRoot.
  ///
  /// In en, this message translates to:
  /// **'Root'**
  String get chartsInversionRoot;

  /// No description provided for @chartsInversionFirst.
  ///
  /// In en, this message translates to:
  /// **'1st'**
  String get chartsInversionFirst;

  /// No description provided for @chartsInversionSecond.
  ///
  /// In en, this message translates to:
  /// **'2nd'**
  String get chartsInversionSecond;

  /// No description provided for @chartsInversionThird.
  ///
  /// In en, this message translates to:
  /// **'3rd'**
  String get chartsInversionThird;

  /// No description provided for @chartsPolychordUpperLabel.
  ///
  /// In en, this message translates to:
  /// **'Upper'**
  String get chartsPolychordUpperLabel;

  /// No description provided for @chartsPolychordLowerLabel.
  ///
  /// In en, this message translates to:
  /// **'Lower'**
  String get chartsPolychordLowerLabel;

  /// No description provided for @chartsVoicingPolychord.
  ///
  /// In en, this message translates to:
  /// **'Polychord'**
  String get chartsVoicingPolychord;

  /// No description provided for @chartsVoicingPolychordAtFret.
  ///
  /// In en, this message translates to:
  /// **'Polychord (fret {fret})'**
  String chartsVoicingPolychordAtFret(int fret);

  /// No description provided for @chartsSelectCatalogSuggestion.
  ///
  /// In en, this message translates to:
  /// **'Select a matching chord from the list or press Enter.'**
  String get chartsSelectCatalogSuggestion;

  /// No description provided for @dataTransferCategoryCustomLicks.
  ///
  /// In en, this message translates to:
  /// **'Custom Guitar Licks'**
  String get dataTransferCategoryCustomLicks;

  /// No description provided for @chartsModeChords.
  ///
  /// In en, this message translates to:
  /// **'Chords'**
  String get chartsModeChords;

  /// No description provided for @chartsModeScales.
  ///
  /// In en, this message translates to:
  /// **'Scales & Modes'**
  String get chartsModeScales;

  /// No description provided for @chartsModeCircle.
  ///
  /// In en, this message translates to:
  /// **'Circle of Fifths'**
  String get chartsModeCircle;

  /// No description provided for @chartsModeLicks.
  ///
  /// In en, this message translates to:
  /// **'Licks'**
  String get chartsModeLicks;

  /// No description provided for @theoryRootLabel.
  ///
  /// In en, this message translates to:
  /// **'Root'**
  String get theoryRootLabel;

  /// No description provided for @theoryPreferFlats.
  ///
  /// In en, this message translates to:
  /// **'Flats (♭)'**
  String get theoryPreferFlats;

  /// No description provided for @theoryScaleSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search scales & modes...'**
  String get theoryScaleSearchHint;

  /// No description provided for @theoryFamilyAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get theoryFamilyAll;

  /// No description provided for @theoryFamilyDiatonic.
  ///
  /// In en, this message translates to:
  /// **'Diatonic & Core'**
  String get theoryFamilyDiatonic;

  /// No description provided for @theoryFamilyModes.
  ///
  /// In en, this message translates to:
  /// **'Modes'**
  String get theoryFamilyModes;

  /// No description provided for @theoryFamilySynthetic.
  ///
  /// In en, this message translates to:
  /// **'Synthetic & World'**
  String get theoryFamilySynthetic;

  /// No description provided for @theoryCompareParallel.
  ///
  /// In en, this message translates to:
  /// **'Parallel'**
  String get theoryCompareParallel;

  /// No description provided for @theoryCompareRelative.
  ///
  /// In en, this message translates to:
  /// **'Relative'**
  String get theoryCompareRelative;

  /// No description provided for @theoryParentKey.
  ///
  /// In en, this message translates to:
  /// **'Parent key: {parent}'**
  String theoryParentKey(String parent);

  /// No description provided for @theoryCharacteristicIntervals.
  ///
  /// In en, this message translates to:
  /// **'Signature tones'**
  String get theoryCharacteristicIntervals;

  /// No description provided for @theoryDisplayNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get theoryDisplayNotes;

  /// No description provided for @theoryDisplayDegrees.
  ///
  /// In en, this message translates to:
  /// **'Degrees'**
  String get theoryDisplayDegrees;

  /// No description provided for @theoryPositionLabel.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get theoryPositionLabel;

  /// No description provided for @theoryPositionFullNeck.
  ///
  /// In en, this message translates to:
  /// **'Full Neck'**
  String get theoryPositionFullNeck;

  /// No description provided for @theoryPositionBox.
  ///
  /// In en, this message translates to:
  /// **'Box {number}'**
  String theoryPositionBox(int number);

  /// No description provided for @theoryDiatonicChordsHeading.
  ///
  /// In en, this message translates to:
  /// **'Diatonic Chords (tap to view in Chords)'**
  String get theoryDiatonicChordsHeading;

  /// No description provided for @theoryShowSevenths.
  ///
  /// In en, this message translates to:
  /// **'7th chords'**
  String get theoryShowSevenths;

  /// No description provided for @circleSyncWithSong.
  ///
  /// In en, this message translates to:
  /// **'Sync with Open Song ({key})'**
  String circleSyncWithSong(String key);

  /// No description provided for @circleKeySignatureLabel.
  ///
  /// In en, this message translates to:
  /// **'Key signature'**
  String get circleKeySignatureLabel;

  /// No description provided for @circleAccidentalsLabel.
  ///
  /// In en, this message translates to:
  /// **'Accidentals: {accidentals}'**
  String circleAccidentalsLabel(String accidentals);

  /// No description provided for @circleRelatedKeysHeading.
  ///
  /// In en, this message translates to:
  /// **'Closely Related Keys'**
  String get circleRelatedKeysHeading;

  /// No description provided for @circleProgressionsHeading.
  ///
  /// In en, this message translates to:
  /// **'Common Progressions'**
  String get circleProgressionsHeading;

  /// No description provided for @circleDiatonicChordsHeading.
  ///
  /// In en, this message translates to:
  /// **'Diatonic Chords'**
  String get circleDiatonicChordsHeading;

  /// No description provided for @circleMajorRing.
  ///
  /// In en, this message translates to:
  /// **'Major'**
  String get circleMajorRing;

  /// No description provided for @circleMinorRing.
  ///
  /// In en, this message translates to:
  /// **'Relative Minor'**
  String get circleMinorRing;

  /// No description provided for @licksSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search licks by title, scale, or chord...'**
  String get licksSearchHint;

  /// No description provided for @licksTransposeLabel.
  ///
  /// In en, this message translates to:
  /// **'Transpose'**
  String get licksTransposeLabel;

  /// No description provided for @licksResetTranspose.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get licksResetTranspose;

  /// No description provided for @licksAddCustom.
  ///
  /// In en, this message translates to:
  /// **'Add Custom Lick'**
  String get licksAddCustom;

  /// No description provided for @licksEditCustom.
  ///
  /// In en, this message translates to:
  /// **'Edit Custom Lick'**
  String get licksEditCustom;

  /// No description provided for @licksCopyTab.
  ///
  /// In en, this message translates to:
  /// **'Copy as ChordPro TAB'**
  String get licksCopyTab;

  /// No description provided for @licksCopiedTab.
  ///
  /// In en, this message translates to:
  /// **'Copied {title} as ChordPro TAB.'**
  String licksCopiedTab(String title);

  /// No description provided for @licksOpenScale.
  ///
  /// In en, this message translates to:
  /// **'View scale'**
  String get licksOpenScale;

  /// No description provided for @licksTechniqueLegend.
  ///
  /// In en, this message translates to:
  /// **'Techniques: h hammer-on · p pull-off · b bend · r release · / \\ slide · ~ vibrato'**
  String get licksTechniqueLegend;

  /// No description provided for @licksLeftHandedNotice.
  ///
  /// In en, this message translates to:
  /// **'Left-handed mode active (mirror neck orientation when reading TAB)'**
  String get licksLeftHandedNotice;

  /// No description provided for @licksNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No guitar licks match your current filters.'**
  String get licksNoMatches;

  /// No description provided for @licksStyleAll.
  ///
  /// In en, this message translates to:
  /// **'All Styles'**
  String get licksStyleAll;

  /// No description provided for @licksStyleRock.
  ///
  /// In en, this message translates to:
  /// **'Rock'**
  String get licksStyleRock;

  /// No description provided for @licksStyleBlues.
  ///
  /// In en, this message translates to:
  /// **'Blues'**
  String get licksStyleBlues;

  /// No description provided for @licksStyleJazz.
  ///
  /// In en, this message translates to:
  /// **'Jazz'**
  String get licksStyleJazz;

  /// No description provided for @licksStyleCountry.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get licksStyleCountry;

  /// No description provided for @licksStyleFunk.
  ///
  /// In en, this message translates to:
  /// **'Funk'**
  String get licksStyleFunk;

  /// No description provided for @licksStyleAcousticFolk.
  ///
  /// In en, this message translates to:
  /// **'Acoustic / Folk'**
  String get licksStyleAcousticFolk;

  /// No description provided for @licksStyleMetalHardRock.
  ///
  /// In en, this message translates to:
  /// **'Metal / Hard Rock'**
  String get licksStyleMetalHardRock;

  /// No description provided for @licksDifficultyAll.
  ///
  /// In en, this message translates to:
  /// **'All Levels'**
  String get licksDifficultyAll;

  /// No description provided for @licksDifficultyBeginner.
  ///
  /// In en, this message translates to:
  /// **'Beginner'**
  String get licksDifficultyBeginner;

  /// No description provided for @licksDifficultyIntermediate.
  ///
  /// In en, this message translates to:
  /// **'Intermediate'**
  String get licksDifficultyIntermediate;

  /// No description provided for @licksDifficultyAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get licksDifficultyAdvanced;

  /// No description provided for @licksFieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get licksFieldTitle;

  /// No description provided for @licksFieldStyle.
  ///
  /// In en, this message translates to:
  /// **'Style'**
  String get licksFieldStyle;

  /// No description provided for @licksFieldDifficulty.
  ///
  /// In en, this message translates to:
  /// **'Difficulty'**
  String get licksFieldDifficulty;

  /// No description provided for @licksFieldKey.
  ///
  /// In en, this message translates to:
  /// **'Key'**
  String get licksFieldKey;

  /// No description provided for @licksFieldTempo.
  ///
  /// In en, this message translates to:
  /// **'Tempo (BPM)'**
  String get licksFieldTempo;

  /// No description provided for @licksFieldScale.
  ///
  /// In en, this message translates to:
  /// **'Scale / Mode'**
  String get licksFieldScale;

  /// No description provided for @licksFieldChords.
  ///
  /// In en, this message translates to:
  /// **'Chord context'**
  String get licksFieldChords;

  /// No description provided for @licksFieldDescription.
  ///
  /// In en, this message translates to:
  /// **'Notes / feel'**
  String get licksFieldDescription;

  /// No description provided for @licksFieldTabNotation.
  ///
  /// In en, this message translates to:
  /// **'TAB events (string:fret[tech], e.g. 4:5h 4:7 3:5 2:8b)'**
  String get licksFieldTabNotation;

  /// No description provided for @licksFieldTabInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter valid TAB events like 4:5h 4:7 3:5+2:5 (strings 1–6, frets 0–24).'**
  String get licksFieldTabInvalid;

  /// No description provided for @licksFieldTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a lick title.'**
  String get licksFieldTitleRequired;

  /// No description provided for @licksSaveAction.
  ///
  /// In en, this message translates to:
  /// **'Save Lick'**
  String get licksSaveAction;

  /// No description provided for @licksDeleteAction.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get licksDeleteAction;

  /// No description provided for @licksCustomBadge.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get licksCustomBadge;

  /// No description provided for @licksTabHelpTooltip.
  ///
  /// In en, this message translates to:
  /// **'TAB symbols & technique help'**
  String get licksTabHelpTooltip;

  /// No description provided for @licksTabHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Guitar TAB Symbols & Techniques'**
  String get licksTabHelpTitle;

  /// No description provided for @licksTabHelpIntro.
  ///
  /// In en, this message translates to:
  /// **'Characters immediately after a fret number (such as 15p, 7/, or 8r) describe how to play that note. Strings are shown from high e (top, string 1) down to low E (bottom, string 6).'**
  String get licksTabHelpIntro;

  /// No description provided for @licksTabHelpExampleLabel.
  ///
  /// In en, this message translates to:
  /// **'Example'**
  String get licksTabHelpExampleLabel;

  /// No description provided for @licksTabHelpHammerOnTitle.
  ///
  /// In en, this message translates to:
  /// **'Hammer-on'**
  String get licksTabHelpHammerOnTitle;

  /// No description provided for @licksTabHelpHammerOnDesc.
  ///
  /// In en, this message translates to:
  /// **'Pick the first fret, then firmly tap a higher fret on the same string with another finger without picking again.'**
  String get licksTabHelpHammerOnDesc;

  /// No description provided for @licksTabHelpPullOffTitle.
  ///
  /// In en, this message translates to:
  /// **'Pull-off'**
  String get licksTabHelpPullOffTitle;

  /// No description provided for @licksTabHelpPullOffDesc.
  ///
  /// In en, this message translates to:
  /// **'Pick the higher fret (e.g. 15), then snap your finger off the string to sound the next lower fretted or open note without picking again.'**
  String get licksTabHelpPullOffDesc;

  /// No description provided for @licksTabHelpBendTitle.
  ///
  /// In en, this message translates to:
  /// **'Bend'**
  String get licksTabHelpBendTitle;

  /// No description provided for @licksTabHelpBendDesc.
  ///
  /// In en, this message translates to:
  /// **'Pick the note and push or pull the string across the fretboard to raise its pitch (typically a half step or whole step).'**
  String get licksTabHelpBendDesc;

  /// No description provided for @licksTabHelpReleaseTitle.
  ///
  /// In en, this message translates to:
  /// **'Release bend'**
  String get licksTabHelpReleaseTitle;

  /// No description provided for @licksTabHelpReleaseDesc.
  ///
  /// In en, this message translates to:
  /// **'After bending a string up, smoothly let it return back down toward its natural unbent pitch.'**
  String get licksTabHelpReleaseDesc;

  /// No description provided for @licksTabHelpSlideUpTitle.
  ///
  /// In en, this message translates to:
  /// **'Slide up'**
  String get licksTabHelpSlideUpTitle;

  /// No description provided for @licksTabHelpSlideUpDesc.
  ///
  /// In en, this message translates to:
  /// **'Pick the note and keep pressure on the string as you glide your finger up the neck (toward the guitar body) to a higher fret.'**
  String get licksTabHelpSlideUpDesc;

  /// No description provided for @licksTabHelpSlideDownTitle.
  ///
  /// In en, this message translates to:
  /// **'Slide down'**
  String get licksTabHelpSlideDownTitle;

  /// No description provided for @licksTabHelpSlideDownDesc.
  ///
  /// In en, this message translates to:
  /// **'Pick the note and glide your finger down the neck (toward the headstock/nut) to a lower fret.'**
  String get licksTabHelpSlideDownDesc;

  /// No description provided for @licksTabHelpVibratoTitle.
  ///
  /// In en, this message translates to:
  /// **'Vibrato'**
  String get licksTabHelpVibratoTitle;

  /// No description provided for @licksTabHelpVibratoDesc.
  ///
  /// In en, this message translates to:
  /// **'Sustain the note while gently oscillating your fretting finger to create a vocal pitch shimmer.'**
  String get licksTabHelpVibratoDesc;

  /// No description provided for @licksTabHelpOpenStringTitle.
  ///
  /// In en, this message translates to:
  /// **'Open string'**
  String get licksTabHelpOpenStringTitle;

  /// No description provided for @licksTabHelpOpenStringDesc.
  ///
  /// In en, this message translates to:
  /// **'Play the string without pressing down any fret.'**
  String get licksTabHelpOpenStringDesc;

  /// No description provided for @licksTabHelpDoubleStopTitle.
  ///
  /// In en, this message translates to:
  /// **'Simultaneous notes (double-stop / chord)'**
  String get licksTabHelpDoubleStopTitle;

  /// No description provided for @licksTabHelpDoubleStopDesc.
  ///
  /// In en, this message translates to:
  /// **'Frets stacked vertically in TAB are played together. When authoring custom licks, join simultaneous notes with + (e.g. 3:5+2:5).'**
  String get licksTabHelpDoubleStopDesc;

  /// No description provided for @circleEnharmonicSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch to {keyName}'**
  String circleEnharmonicSwitch(String keyName);

  /// No description provided for @circleKeyMajor.
  ///
  /// In en, this message translates to:
  /// **'{keyName} Major'**
  String circleKeyMajor(String keyName);

  /// No description provided for @circleKeyMinor.
  ///
  /// In en, this message translates to:
  /// **'{keyName} (Minor)'**
  String circleKeyMinor(String keyName);

  /// No description provided for @circleSignatureNone.
  ///
  /// In en, this message translates to:
  /// **'0 sharps / 0 flats'**
  String get circleSignatureNone;

  /// No description provided for @circleSignatureSharps.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 sharp} other{{count} sharps}}'**
  String circleSignatureSharps(int count);

  /// No description provided for @circleSignatureFlats.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 flat} other{{count} flats}}'**
  String circleSignatureFlats(int count);

  /// No description provided for @circleRoleDominant.
  ///
  /// In en, this message translates to:
  /// **'Dominant'**
  String get circleRoleDominant;

  /// No description provided for @circleRoleSubdominant.
  ///
  /// In en, this message translates to:
  /// **'Subdominant'**
  String get circleRoleSubdominant;

  /// No description provided for @circleRoleRelativeMajor.
  ///
  /// In en, this message translates to:
  /// **'Relative Major'**
  String get circleRoleRelativeMajor;

  /// No description provided for @circleRoleRelativeMinor.
  ///
  /// In en, this message translates to:
  /// **'Relative Minor'**
  String get circleRoleRelativeMinor;

  /// No description provided for @circleRoleParallelMajor.
  ///
  /// In en, this message translates to:
  /// **'Parallel Major'**
  String get circleRoleParallelMajor;

  /// No description provided for @circleRoleParallelMinor.
  ///
  /// In en, this message translates to:
  /// **'Parallel Minor'**
  String get circleRoleParallelMinor;

  /// No description provided for @circleProgPopAxis.
  ///
  /// In en, this message translates to:
  /// **'Pop / Axis'**
  String get circleProgPopAxis;

  /// No description provided for @circleProgJazzTurnaround.
  ///
  /// In en, this message translates to:
  /// **'Jazz Turnaround'**
  String get circleProgJazzTurnaround;

  /// No description provided for @circleProgClassicRockFolk.
  ///
  /// In en, this message translates to:
  /// **'Classic Rock / Folk'**
  String get circleProgClassicRockFolk;

  /// No description provided for @circleProgDooWop.
  ///
  /// In en, this message translates to:
  /// **'50s Doo-Wop'**
  String get circleProgDooWop;

  /// No description provided for @circleProgAndalusianMinor.
  ///
  /// In en, this message translates to:
  /// **'Andalusian / Pop Minor'**
  String get circleProgAndalusianMinor;

  /// No description provided for @circleProgMinorCadence.
  ///
  /// In en, this message translates to:
  /// **'Minor Cadence'**
  String get circleProgMinorCadence;

  /// No description provided for @circleProgMinorJazzTurnaround.
  ///
  /// In en, this message translates to:
  /// **'Minor Jazz Turnaround'**
  String get circleProgMinorJazzTurnaround;

  /// No description provided for @circleProgRockMinor.
  ///
  /// In en, this message translates to:
  /// **'Rock Minor'**
  String get circleProgRockMinor;

  /// No description provided for @licksKeyBadge.
  ///
  /// In en, this message translates to:
  /// **'Key: {keyName}'**
  String licksKeyBadge(String keyName);

  /// No description provided for @licksTempoBadge.
  ///
  /// In en, this message translates to:
  /// **'{bpm} BPM'**
  String licksTempoBadge(int bpm);

  /// No description provided for @licksLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load saved guitar licks; showing built-in catalog.'**
  String get licksLoadError;

  /// No description provided for @licksSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save guitar lick changes.'**
  String get licksSaveError;

  /// No description provided for @licksStandardGuitarNotice.
  ///
  /// In en, this message translates to:
  /// **'Standard 6-string guitar TAB (EADGBE)'**
  String get licksStandardGuitarNotice;

  /// No description provided for @discoverMenuLabel.
  ///
  /// In en, this message translates to:
  /// **'Find songs online'**
  String get discoverMenuLabel;

  /// No description provided for @discoverTitle.
  ///
  /// In en, this message translates to:
  /// **'Find ChordPro Songs Online'**
  String get discoverTitle;

  /// No description provided for @discoverKeywordHint.
  ///
  /// In en, this message translates to:
  /// **'Song title or keyword...'**
  String get discoverKeywordHint;

  /// No description provided for @discoverArtistHint.
  ///
  /// In en, this message translates to:
  /// **'Artist (optional)'**
  String get discoverArtistHint;

  /// No description provided for @discoverInstrumentLabel.
  ///
  /// In en, this message translates to:
  /// **'Instrument'**
  String get discoverInstrumentLabel;

  /// No description provided for @discoverInstrumentAny.
  ///
  /// In en, this message translates to:
  /// **'Any Instrument'**
  String get discoverInstrumentAny;

  /// No description provided for @discoverSourceLabel.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get discoverSourceLabel;

  /// No description provided for @discoverSourceAll.
  ///
  /// In en, this message translates to:
  /// **'All Sources'**
  String get discoverSourceAll;

  /// No description provided for @discoverSourceOzbcoz.
  ///
  /// In en, this message translates to:
  /// **'OzBCoz'**
  String get discoverSourceOzbcoz;

  /// No description provided for @discoverSourceGithub.
  ///
  /// In en, this message translates to:
  /// **'Public Domain / GitHub'**
  String get discoverSourceGithub;

  /// No description provided for @discoverSourceCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom Catalogs'**
  String get discoverSourceCustom;

  /// No description provided for @discoverSearchAction.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get discoverSearchAction;

  /// No description provided for @discoverRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh catalogs from online sources'**
  String get discoverRefreshTooltip;

  /// No description provided for @discoverImportUrlAction.
  ///
  /// In en, this message translates to:
  /// **'Import URL'**
  String get discoverImportUrlAction;

  /// No description provided for @discoverImportUrlDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Import ChordPro from URL'**
  String get discoverImportUrlDialogTitle;

  /// No description provided for @discoverImportUrlHint.
  ///
  /// In en, this message translates to:
  /// **'https://example.com/song.pro'**
  String get discoverImportUrlHint;

  /// No description provided for @discoverFetchAction.
  ///
  /// In en, this message translates to:
  /// **'Load Preview'**
  String get discoverFetchAction;

  /// No description provided for @discoverOfflineCacheNotice.
  ///
  /// In en, this message translates to:
  /// **'Offline or source unavailable — showing cached catalog entries.'**
  String get discoverOfflineCacheNotice;

  /// No description provided for @discoverWebCorsNotice.
  ///
  /// In en, this message translates to:
  /// **'Some external sites block direct browser requests (CORS). Open the site in a browser tab or paste a direct CORS-enabled URL.'**
  String get discoverWebCorsNotice;

  /// No description provided for @discoverEmptyPrompt.
  ///
  /// In en, this message translates to:
  /// **'Search by song title, artist, or instrument, or click Import URL to preview a direct ChordPro link.'**
  String get discoverEmptyPrompt;

  /// No description provided for @discoverNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching ChordPro files found.'**
  String get discoverNoResults;

  /// No description provided for @discoverCandidatesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} candidate(s)'**
  String discoverCandidatesCount(int count);

  /// No description provided for @discoverSelectCandidatePrompt.
  ///
  /// In en, this message translates to:
  /// **'Select a song from the list to preview and import.'**
  String get discoverSelectCandidatePrompt;

  /// No description provided for @discoverBackToResults.
  ///
  /// In en, this message translates to:
  /// **'Back to results'**
  String get discoverBackToResults;

  /// No description provided for @discoverPreviewFormatted.
  ///
  /// In en, this message translates to:
  /// **'Formatted'**
  String get discoverPreviewFormatted;

  /// No description provided for @discoverPreviewRaw.
  ///
  /// In en, this message translates to:
  /// **'Raw Source'**
  String get discoverPreviewRaw;

  /// No description provided for @discoverSourceAttribution.
  ///
  /// In en, this message translates to:
  /// **'Source: {sourceName}'**
  String discoverSourceAttribution(String sourceName);

  /// No description provided for @discoverCopySourceUrl.
  ///
  /// In en, this message translates to:
  /// **'Copy source URL'**
  String get discoverCopySourceUrl;

  /// No description provided for @discoverCopiedSourceUrl.
  ///
  /// In en, this message translates to:
  /// **'Copied source URL.'**
  String get discoverCopiedSourceUrl;

  /// No description provided for @discoverPortabilityIssuesFound.
  ///
  /// In en, this message translates to:
  /// **'{count} character portability issue(s) detected'**
  String discoverPortabilityIssuesFound(int count);

  /// No description provided for @discoverCleanOnImport.
  ///
  /// In en, this message translates to:
  /// **'Clean portability issues on import'**
  String get discoverCleanOnImport;

  /// No description provided for @discoverNoLibraryNotice.
  ///
  /// In en, this message translates to:
  /// **'Select a song library folder in the main screen before importing songs.'**
  String get discoverNoLibraryNotice;

  /// No description provided for @discoverDestinationFolder.
  ///
  /// In en, this message translates to:
  /// **'Destination folder'**
  String get discoverDestinationFolder;

  /// No description provided for @discoverLibraryRootOption.
  ///
  /// In en, this message translates to:
  /// **'(Library root)'**
  String get discoverLibraryRootOption;

  /// No description provided for @discoverNewSubfolderOption.
  ///
  /// In en, this message translates to:
  /// **'+ Create new subfolder...'**
  String get discoverNewSubfolderOption;

  /// No description provided for @discoverNewSubfolderLabel.
  ///
  /// In en, this message translates to:
  /// **'New subfolder path (e.g. rock/classic)'**
  String get discoverNewSubfolderLabel;

  /// No description provided for @discoverFilenameLabel.
  ///
  /// In en, this message translates to:
  /// **'Filename (saved as .chopro)'**
  String get discoverFilenameLabel;

  /// No description provided for @discoverImportButton.
  ///
  /// In en, this message translates to:
  /// **'Import to Library'**
  String get discoverImportButton;

  /// No description provided for @discoverOverwriteTitle.
  ///
  /// In en, this message translates to:
  /// **'File already exists'**
  String get discoverOverwriteTitle;

  /// No description provided for @discoverOverwriteMessage.
  ///
  /// In en, this message translates to:
  /// **'A song named \"{target}\" already exists in your library. Overwrite it, rename your file, or cancel?'**
  String discoverOverwriteMessage(String target);

  /// No description provided for @discoverOverwriteAction.
  ///
  /// In en, this message translates to:
  /// **'Overwrite'**
  String get discoverOverwriteAction;

  /// No description provided for @discoverRenameAction.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get discoverRenameAction;

  /// No description provided for @discoverImportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Imported \"{name}\" to your song library.'**
  String discoverImportSuccess(String name);

  /// No description provided for @discoverOpenSongAction.
  ///
  /// In en, this message translates to:
  /// **'Open Song'**
  String get discoverOpenSongAction;

  /// No description provided for @discoverOpenEditorAction.
  ///
  /// In en, this message translates to:
  /// **'Open in Editor'**
  String get discoverOpenEditorAction;

  /// No description provided for @discoverErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Could not load online songs: {detail}'**
  String discoverErrorGeneric(String detail);

  /// No description provided for @discoverImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed: {detail}'**
  String discoverImportFailed(String detail);

  /// No description provided for @discoverPrefsHeading.
  ///
  /// In en, this message translates to:
  /// **'Online Song Discovery'**
  String get discoverPrefsHeading;

  /// No description provided for @discoverPrefsCustomSourcesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add custom JSON catalog URLs or public GitHub repositories (owner/repo).'**
  String get discoverPrefsCustomSourcesSubtitle;

  /// No description provided for @discoverPrefsAddSource.
  ///
  /// In en, this message translates to:
  /// **'Add Source'**
  String get discoverPrefsAddSource;

  /// No description provided for @discoverPrefsSourceName.
  ///
  /// In en, this message translates to:
  /// **'Source name'**
  String get discoverPrefsSourceName;

  /// No description provided for @discoverPrefsSourceUrl.
  ///
  /// In en, this message translates to:
  /// **'Catalog JSON URL or GitHub owner/repo'**
  String get discoverPrefsSourceUrl;

  /// No description provided for @discoverPrefsSourceKindJson.
  ///
  /// In en, this message translates to:
  /// **'JSON Catalog URL'**
  String get discoverPrefsSourceKindJson;

  /// No description provided for @discoverPrefsSourceKindGithub.
  ///
  /// In en, this message translates to:
  /// **'GitHub Repository'**
  String get discoverPrefsSourceKindGithub;

  /// No description provided for @discoverPrefsNoCustomSources.
  ///
  /// In en, this message translates to:
  /// **'No custom discovery sources configured.'**
  String get discoverPrefsNoCustomSources;

  /// No description provided for @discoverPrefsClearCache.
  ///
  /// In en, this message translates to:
  /// **'Clear discovery catalog cache'**
  String get discoverPrefsClearCache;

  /// No description provided for @discoverPrefsCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Discovery catalog cache cleared.'**
  String get discoverPrefsCacheCleared;

  /// No description provided for @discoverPrefsDeleteSourceTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete source'**
  String get discoverPrefsDeleteSourceTooltip;

  /// No description provided for @discoverPrefsValidationNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a source name.'**
  String get discoverPrefsValidationNameRequired;

  /// No description provided for @discoverPrefsValidationUrlRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a catalog URL or GitHub owner/repo.'**
  String get discoverPrefsValidationUrlRequired;

  /// No description provided for @discoverPrefsValidationInvalidJsonUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid http:// or https:// catalog URL.'**
  String get discoverPrefsValidationInvalidJsonUrl;

  /// No description provided for @discoverPrefsValidationInvalidGithubRepo.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid GitHub repository (owner/repo or https://github.com/owner/repo).'**
  String get discoverPrefsValidationInvalidGithubRepo;

  /// No description provided for @discoverPrefsActionError.
  ///
  /// In en, this message translates to:
  /// **'Could not update discovery sources.'**
  String get discoverPrefsActionError;

  /// No description provided for @discoverErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network error while contacting online source.'**
  String get discoverErrorNetwork;

  /// No description provided for @discoverErrorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Online source is rate-limiting requests. Try again shortly.'**
  String get discoverErrorRateLimited;

  /// No description provided for @discoverErrorNotFound.
  ///
  /// In en, this message translates to:
  /// **'Requested song or catalog was not found (404).'**
  String get discoverErrorNotFound;

  /// No description provided for @discoverErrorCors.
  ///
  /// In en, this message translates to:
  /// **'Blocked by browser CORS policy. Open the URL directly or paste a CORS-enabled link.'**
  String get discoverErrorCors;

  /// No description provided for @discoverErrorInvalidPayload.
  ///
  /// In en, this message translates to:
  /// **'Online source returned an unrecognized catalog format.'**
  String get discoverErrorInvalidPayload;

  /// No description provided for @discoverErrorInvalidUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid http:// or https:// URL.'**
  String get discoverErrorInvalidUrl;

  /// No description provided for @discoverErrorFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Online file exceeded the maximum safe download size.'**
  String get discoverErrorFileTooLarge;

  /// No description provided for @dataTransferCategoryDiscoverySources.
  ///
  /// In en, this message translates to:
  /// **'Online Discovery Sources'**
  String get dataTransferCategoryDiscoverySources;

  /// No description provided for @charCheckDescTrailingWhitespace.
  ///
  /// In en, this message translates to:
  /// **'Trailing whitespace at end of line'**
  String get charCheckDescTrailingWhitespace;

  /// No description provided for @editorChangeKeyAction.
  ///
  /// In en, this message translates to:
  /// **'Change key'**
  String get editorChangeKeyAction;

  /// No description provided for @editorChangeKeyTitle.
  ///
  /// In en, this message translates to:
  /// **'Change Song Key'**
  String get editorChangeKeyTitle;

  /// No description provided for @editorChangeKeyCurrentLabel.
  ///
  /// In en, this message translates to:
  /// **'Current key: {key}'**
  String editorChangeKeyCurrentLabel(String key);

  /// No description provided for @editorChangeKeyTargetLabel.
  ///
  /// In en, this message translates to:
  /// **'New key'**
  String get editorChangeKeyTargetLabel;

  /// No description provided for @editorChangeKeySemitoneShift.
  ///
  /// In en, this message translates to:
  /// **'Transposition: {shift} semitone(s)'**
  String editorChangeKeySemitoneShift(String shift);

  /// No description provided for @editorChangeKeyNoShiftHint.
  ///
  /// In en, this message translates to:
  /// **'Same pitch — only enharmonic spelling will be updated if changed.'**
  String get editorChangeKeyNoShiftHint;

  /// No description provided for @editorChangeKeyPreviewSummary.
  ///
  /// In en, this message translates to:
  /// **'Updates key to {targetKey}, transposing {chordCount} inline chord(s) and {defineCount} chord definition(s).'**
  String editorChangeKeyPreviewSummary(
    String targetKey,
    int chordCount,
    int defineCount,
  );

  /// No description provided for @editorChangeKeyApply.
  ///
  /// In en, this message translates to:
  /// **'Change Key'**
  String get editorChangeKeyApply;

  /// No description provided for @editorChangeKeyMissingTitle.
  ///
  /// In en, this message translates to:
  /// **'Song Key Required'**
  String get editorChangeKeyMissingTitle;

  /// No description provided for @editorChangeKeyMissingBody.
  ///
  /// In en, this message translates to:
  /// **'Specify a valid key directive (for example, key: Bb or key: Am) before changing the song key.'**
  String get editorChangeKeyMissingBody;

  /// No description provided for @editorChangeKeyInsertDirective.
  ///
  /// In en, this message translates to:
  /// **'Insert key directive'**
  String get editorChangeKeyInsertDirective;

  /// No description provided for @editorChangeKeySuccess.
  ///
  /// In en, this message translates to:
  /// **'Changed key from {fromKey} to {toKey}.'**
  String editorChangeKeySuccess(String fromKey, String toKey);

  /// No description provided for @scalesHelpTooltip.
  ///
  /// In en, this message translates to:
  /// **'Scales & Modes help'**
  String get scalesHelpTooltip;

  /// No description provided for @scalesHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Scales & Modes Guide'**
  String get scalesHelpTitle;

  /// No description provided for @scalesHelpFilterHint.
  ///
  /// In en, this message translates to:
  /// **'Filter topics (e.g. diatonic, modes, relative, box)...'**
  String get scalesHelpFilterHint;

  /// No description provided for @scalesHelpNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No guide topics match your filter.'**
  String get scalesHelpNoMatches;

  /// No description provided for @scalesHelpCategoryAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get scalesHelpCategoryAll;

  /// No description provided for @scalesHelpCategoryFamilies.
  ///
  /// In en, this message translates to:
  /// **'Scale Families'**
  String get scalesHelpCategoryFamilies;

  /// No description provided for @scalesHelpCategoryRelationships.
  ///
  /// In en, this message translates to:
  /// **'Relationships'**
  String get scalesHelpCategoryRelationships;

  /// No description provided for @scalesHelpCategoryDiagram.
  ///
  /// In en, this message translates to:
  /// **'Fretboard & Chords'**
  String get scalesHelpCategoryDiagram;

  /// No description provided for @scalesHelpDiatonicTitle.
  ///
  /// In en, this message translates to:
  /// **'Diatonic & Core'**
  String get scalesHelpDiatonicTitle;

  /// No description provided for @scalesHelpDiatonicDesc.
  ///
  /// In en, this message translates to:
  /// **'Foundational Western scales including Major (Ionian), Natural, Harmonic, and Melodic Minor, Major & Minor Pentatonic, and the Blues scale.'**
  String get scalesHelpDiatonicDesc;

  /// No description provided for @scalesHelpModesTitle.
  ///
  /// In en, this message translates to:
  /// **'Modes'**
  String get scalesHelpModesTitle;

  /// No description provided for @scalesHelpModesDesc.
  ///
  /// In en, this message translates to:
  /// **'The seven church modes (Ionian, Dorian, Phrygian, Lydian, Mixolydian, Aeolian, Locrian) formed by starting a major scale on different scale degrees, each giving a distinct harmonic color.'**
  String get scalesHelpModesDesc;

  /// No description provided for @scalesHelpSyntheticTitle.
  ///
  /// In en, this message translates to:
  /// **'Synthetic & World'**
  String get scalesHelpSyntheticTitle;

  /// No description provided for @scalesHelpSyntheticDesc.
  ///
  /// In en, this message translates to:
  /// **'Symmetrical, altered, and traditional world scales (Whole Tone, Diminished, Altered, Hijaz / Phrygian Dominant, Double Harmonic, Hungarian Minor, Japanese Hirajoshi & In-Sen) for jazz tension and global styles.'**
  String get scalesHelpSyntheticDesc;

  /// No description provided for @scalesHelpParallelTitle.
  ///
  /// In en, this message translates to:
  /// **'Parallel Comparison'**
  String get scalesHelpParallelTitle;

  /// No description provided for @scalesHelpParallelDesc.
  ///
  /// In en, this message translates to:
  /// **'Compares scales that share the same root note (e.g., C Major vs. C Dorian). Keeping the tonic fixed highlights how changed intervals alter the mood.'**
  String get scalesHelpParallelDesc;

  /// No description provided for @scalesHelpRelativeTitle.
  ///
  /// In en, this message translates to:
  /// **'Relative Comparison & Parent Key'**
  String get scalesHelpRelativeTitle;

  /// No description provided for @scalesHelpRelativeDesc.
  ///
  /// In en, this message translates to:
  /// **'Shows the parent Major key that shares the exact same notes and key signature as a mode (e.g., D Dorian uses the exact same notes as C Major).'**
  String get scalesHelpRelativeDesc;

  /// No description provided for @scalesHelpCharacteristicTitle.
  ///
  /// In en, this message translates to:
  /// **'Characteristic Intervals'**
  String get scalesHelpCharacteristicTitle;

  /// No description provided for @scalesHelpCharacteristicDesc.
  ///
  /// In en, this message translates to:
  /// **'Signature scale degrees (such as ♮6 in Dorian, #4 in Lydian, or b7 in Mixolydian) that distinguish a mode or synthetic scale from standard Major or Minor.'**
  String get scalesHelpCharacteristicDesc;

  /// No description provided for @scalesHelpNotesDegreesTitle.
  ///
  /// In en, this message translates to:
  /// **'Notes vs. Degrees'**
  String get scalesHelpNotesDegreesTitle;

  /// No description provided for @scalesHelpNotesDegreesDesc.
  ///
  /// In en, this message translates to:
  /// **'Switch diagram markers between pitch names (C, D, E) and scale degrees (1, 2, b3, 5) to learn movable patterns across any key.'**
  String get scalesHelpNotesDegreesDesc;

  /// No description provided for @scalesHelpPositionBoxesTitle.
  ///
  /// In en, this message translates to:
  /// **'Position Boxes (1–5) & Full Neck'**
  String get scalesHelpPositionBoxesTitle;

  /// No description provided for @scalesHelpPositionBoxesDesc.
  ///
  /// In en, this message translates to:
  /// **'Focus on one of five CAGED-style fret-range boxes for practicing fingerings, or view the Full Neck across every fret (synchronized with your active instrument and tuning).'**
  String get scalesHelpPositionBoxesDesc;

  /// No description provided for @scalesHelpPreferFlatsTitle.
  ///
  /// In en, this message translates to:
  /// **'Flats (♭) Spelling'**
  String get scalesHelpPreferFlatsTitle;

  /// No description provided for @scalesHelpPreferFlatsDesc.
  ///
  /// In en, this message translates to:
  /// **'Switches enharmonic note labels between sharp spellings (F#, C#) and flat spellings (Gb, Db) to match your song or key signature.'**
  String get scalesHelpPreferFlatsDesc;

  /// No description provided for @scalesHelpDiatonicChordsTitle.
  ///
  /// In en, this message translates to:
  /// **'Diatonic Chords (Triads & 7ths)'**
  String get scalesHelpDiatonicChordsTitle;

  /// No description provided for @scalesHelpDiatonicChordsDesc.
  ///
  /// In en, this message translates to:
  /// **'Lists the chords built naturally from each degree of the active scale. Toggle 7th chords and tap any chord chip to jump straight to its voicings in Chords mode.'**
  String get scalesHelpDiatonicChordsDesc;

  /// No description provided for @circleHelpTooltip.
  ///
  /// In en, this message translates to:
  /// **'Circle of Fifths help'**
  String get circleHelpTooltip;

  /// No description provided for @circleHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Circle of Fifths Guide'**
  String get circleHelpTitle;

  /// No description provided for @circleHelpFilterHint.
  ///
  /// In en, this message translates to:
  /// **'Filter topics (e.g. dominant, relative minor, enharmonic)...'**
  String get circleHelpFilterHint;

  /// No description provided for @circleHelpNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No guide topics match your filter.'**
  String get circleHelpNoMatches;

  /// No description provided for @circleHelpCategoryAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get circleHelpCategoryAll;

  /// No description provided for @circleHelpCategoryWheel.
  ///
  /// In en, this message translates to:
  /// **'Wheel & Signatures'**
  String get circleHelpCategoryWheel;

  /// No description provided for @circleHelpCategoryRelationships.
  ///
  /// In en, this message translates to:
  /// **'Key Relationships'**
  String get circleHelpCategoryRelationships;

  /// No description provided for @circleHelpCategoryWorkflow.
  ///
  /// In en, this message translates to:
  /// **'Chords & Workflow'**
  String get circleHelpCategoryWorkflow;

  /// No description provided for @circleHelpWheelTitle.
  ///
  /// In en, this message translates to:
  /// **'Circle of Fifths (Clockwise & Counter-Clockwise)'**
  String get circleHelpWheelTitle;

  /// No description provided for @circleHelpWheelDesc.
  ///
  /// In en, this message translates to:
  /// **'Moving clockwise ascends by a perfect fifth, adding one sharp (or removing one flat): C → G → D → A. Moving counter-clockwise ascends by a perfect fourth, adding one flat: C → F → Bb → Eb.'**
  String get circleHelpWheelDesc;

  /// No description provided for @circleHelpKeySignatureTitle.
  ///
  /// In en, this message translates to:
  /// **'Key Signatures & Treble Staff'**
  String get circleHelpKeySignatureTitle;

  /// No description provided for @circleHelpKeySignatureDesc.
  ///
  /// In en, this message translates to:
  /// **'Displays the exact sharps (F#, C#, G#, D#, A#, E#, B#) or flats (Bb, Eb, Ab, Db, Gb, Cb, Fb) in the selected key on a treble staff.'**
  String get circleHelpKeySignatureDesc;

  /// No description provided for @circleHelpRingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Major (Outer Ring) & Relative Minor (Inner Ring)'**
  String get circleHelpRingsTitle;

  /// No description provided for @circleHelpRingsDesc.
  ///
  /// In en, this message translates to:
  /// **'The outer ring shows Major keys and the inner ring shows their Relative Minor keys, which share the exact same key signature and set of notes (for example, C Major and A Minor).'**
  String get circleHelpRingsDesc;

  /// No description provided for @circleHelpDominantTitle.
  ///
  /// In en, this message translates to:
  /// **'Dominant (V — +1 Clockwise)'**
  String get circleHelpDominantTitle;

  /// No description provided for @circleHelpDominantDesc.
  ///
  /// In en, this message translates to:
  /// **'The key one step clockwise (a perfect fifth above the tonic). Dominant harmony builds tension that pulls strongly back toward the home key (e.g., G is the dominant of C).'**
  String get circleHelpDominantDesc;

  /// No description provided for @circleHelpSubdominantTitle.
  ///
  /// In en, this message translates to:
  /// **'Subdominant (IV — −1 Counter-Clockwise)'**
  String get circleHelpSubdominantTitle;

  /// No description provided for @circleHelpSubdominantDesc.
  ///
  /// In en, this message translates to:
  /// **'The key one step counter-clockwise (a perfect fourth above the tonic). Subdominant harmony opens the progression away from home before moving to the dominant or returning to the tonic (e.g., F in C Major).'**
  String get circleHelpSubdominantDesc;

  /// No description provided for @circleHelpRelativeTitle.
  ///
  /// In en, this message translates to:
  /// **'Relative Major & Relative Minor'**
  String get circleHelpRelativeTitle;

  /// No description provided for @circleHelpRelativeDesc.
  ///
  /// In en, this message translates to:
  /// **'Pairs a Major key and Minor key that share the exact same notes and key signature (3 semitones apart, e.g., C Major ↔ A Minor), enabling smooth mood shifts.'**
  String get circleHelpRelativeDesc;

  /// No description provided for @circleHelpParallelTitle.
  ///
  /// In en, this message translates to:
  /// **'Parallel Major & Parallel Minor'**
  String get circleHelpParallelTitle;

  /// No description provided for @circleHelpParallelDesc.
  ///
  /// In en, this message translates to:
  /// **'Pairs a Major key and Minor key sharing the same tonic note (3 steps apart on the wheel, e.g., C Major ↔ C Minor), useful for modal interchange and borrowed chords.'**
  String get circleHelpParallelDesc;

  /// No description provided for @circleHelpEnharmonicTitle.
  ///
  /// In en, this message translates to:
  /// **'Enharmonic Keys (B/Cb, F#/Gb, Db/C#)'**
  String get circleHelpEnharmonicTitle;

  /// No description provided for @circleHelpEnharmonicDesc.
  ///
  /// In en, this message translates to:
  /// **'Three positions at the bottom of the wheel can be written using either sharps or flats for the same pitches (e.g., F# Major = Gb Major). Tap the enharmonic chip to switch spellings.'**
  String get circleHelpEnharmonicDesc;

  /// No description provided for @circleHelpDiatonicTitle.
  ///
  /// In en, this message translates to:
  /// **'Diatonic Chords & Roman Numerals'**
  String get circleHelpDiatonicTitle;

  /// No description provided for @circleHelpDiatonicDesc.
  ///
  /// In en, this message translates to:
  /// **'Shows the seven chords native to the active key. Uppercase numerals (I, IV, V) are major, lowercase (ii, iii, vi) are minor, and ° (vii° or ii°) marks diminished chords. Tap any chord to view its chart.'**
  String get circleHelpDiatonicDesc;

  /// No description provided for @circleHelpProgressionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Common Progressions'**
  String get circleHelpProgressionsTitle;

  /// No description provided for @circleHelpProgressionsDesc.
  ///
  /// In en, this message translates to:
  /// **'Lists genre-standard chord progressions realized in the active key (such as Pop Axis I–V–vi–IV or Jazz Turnaround ii–V–I) for songwriting, ear training, and transposition.'**
  String get circleHelpProgressionsDesc;

  /// No description provided for @circleHelpSyncSongTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync with Open Song'**
  String get circleHelpSyncSongTitle;

  /// No description provided for @circleHelpSyncSongDesc.
  ///
  /// In en, this message translates to:
  /// **'When the currently open ChordPro song specifies a key directive, tap Sync with Open Song to jump the wheel directly to the song\'s active (transposed) key.'**
  String get circleHelpSyncSongDesc;

  /// No description provided for @capoButtonTooltip.
  ///
  /// In en, this message translates to:
  /// **'Capo calculator'**
  String get capoButtonTooltip;

  /// No description provided for @capoBadge.
  ///
  /// In en, this message translates to:
  /// **'Capo {fret}'**
  String capoBadge(int fret);

  /// No description provided for @capoDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Capo Calculator'**
  String get capoDialogTitle;

  /// No description provided for @capoSoundingSummary.
  ///
  /// In en, this message translates to:
  /// **'Sounding {soundingKey} → Capo {capo}, play {playedKey} shapes'**
  String capoSoundingSummary(String soundingKey, int capo, String playedKey);

  /// No description provided for @capoOpenSummary.
  ///
  /// In en, this message translates to:
  /// **'Sounding {soundingKey} — No capo (open position)'**
  String capoOpenSummary(String soundingKey);

  /// No description provided for @capoFretLabel.
  ///
  /// In en, this message translates to:
  /// **'Capo fret'**
  String get capoFretLabel;

  /// No description provided for @capoNoCapoOption.
  ///
  /// In en, this message translates to:
  /// **'No capo (0)'**
  String get capoNoCapoOption;

  /// No description provided for @capoFretOption.
  ///
  /// In en, this message translates to:
  /// **'Fret {fret}'**
  String capoFretOption(int fret);

  /// No description provided for @capoSuggestedHeading.
  ///
  /// In en, this message translates to:
  /// **'Best open-chord capo positions'**
  String get capoSuggestedHeading;

  /// No description provided for @capoSuggestedOpenRatio.
  ///
  /// In en, this message translates to:
  /// **'{openCount}/{totalCount} open'**
  String capoSuggestedOpenRatio(int openCount, int totalCount);

  /// No description provided for @capoMappingHeading.
  ///
  /// In en, this message translates to:
  /// **'Chord shapes (Sounding → Played)'**
  String get capoMappingHeading;

  /// No description provided for @capoApplyPlayedShapes.
  ///
  /// In en, this message translates to:
  /// **'Display played shapes'**
  String get capoApplyPlayedShapes;

  /// No description provided for @capoResetSounding.
  ///
  /// In en, this message translates to:
  /// **'Reset to sounding pitch'**
  String get capoResetSounding;

  /// No description provided for @capoNoChordsHint.
  ///
  /// In en, this message translates to:
  /// **'Open a ChordPro song with chords to calculate capo shapes.'**
  String get capoNoChordsHint;

  /// No description provided for @capoDirectiveHint.
  ///
  /// In en, this message translates to:
  /// **'Song specifies capo {fret}.'**
  String capoDirectiveHint(int fret);

  /// No description provided for @metronomeToggleTooltip.
  ///
  /// In en, this message translates to:
  /// **'Stage metronome'**
  String get metronomeToggleTooltip;

  /// No description provided for @metronomeStart.
  ///
  /// In en, this message translates to:
  /// **'Start metronome'**
  String get metronomeStart;

  /// No description provided for @metronomeStop.
  ///
  /// In en, this message translates to:
  /// **'Stop metronome'**
  String get metronomeStop;

  /// No description provided for @metronomeBpmLabel.
  ///
  /// In en, this message translates to:
  /// **'{bpm} BPM'**
  String metronomeBpmLabel(int bpm);

  /// No description provided for @metronomeTapTempo.
  ///
  /// In en, this message translates to:
  /// **'Tap'**
  String get metronomeTapTempo;

  /// No description provided for @metronomeClickOn.
  ///
  /// In en, this message translates to:
  /// **'Click on'**
  String get metronomeClickOn;

  /// No description provided for @metronomeClickSilent.
  ///
  /// In en, this message translates to:
  /// **'Silent'**
  String get metronomeClickSilent;

  /// No description provided for @metronomeClickUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Audio click unavailable on this device'**
  String get metronomeClickUnavailable;

  /// No description provided for @metronomeDecreaseBpm.
  ///
  /// In en, this message translates to:
  /// **'Decrease BPM'**
  String get metronomeDecreaseBpm;

  /// No description provided for @metronomeIncreaseBpm.
  ///
  /// In en, this message translates to:
  /// **'Increase BPM'**
  String get metronomeIncreaseBpm;

  /// No description provided for @metronomeTimeSignature.
  ///
  /// In en, this message translates to:
  /// **'Time signature'**
  String get metronomeTimeSignature;

  /// No description provided for @pedalPrefsHeading.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth Stage Foot-Pedal'**
  String get pedalPrefsHeading;

  /// No description provided for @pedalPrefsEnableTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable foot-pedal shortcuts'**
  String get pedalPrefsEnableTitle;

  /// No description provided for @pedalPrefsEnableSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use HID Bluetooth pedals (AirTurn, PageFlip, Donner) for hands-free scrolling and setlist navigation.'**
  String get pedalPrefsEnableSubtitle;

  /// No description provided for @pedalPrefsPresetsLabel.
  ///
  /// In en, this message translates to:
  /// **'Quick presets'**
  String get pedalPrefsPresetsLabel;

  /// No description provided for @pedalPresetAirTurn.
  ///
  /// In en, this message translates to:
  /// **'AirTurn / PageFlip'**
  String get pedalPresetAirTurn;

  /// No description provided for @pedalPresetSetlistArrows.
  ///
  /// In en, this message translates to:
  /// **'Setlist Arrows'**
  String get pedalPresetSetlistArrows;

  /// No description provided for @pedalPresetReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get pedalPresetReset;

  /// No description provided for @pedalActionToggleScroll.
  ///
  /// In en, this message translates to:
  /// **'Start / stop scrolling'**
  String get pedalActionToggleScroll;

  /// No description provided for @pedalActionNextSong.
  ///
  /// In en, this message translates to:
  /// **'Next gig song'**
  String get pedalActionNextSong;

  /// No description provided for @pedalActionPreviousSong.
  ///
  /// In en, this message translates to:
  /// **'Previous gig song'**
  String get pedalActionPreviousSong;

  /// No description provided for @pedalActionPageDown.
  ///
  /// In en, this message translates to:
  /// **'Scroll page down'**
  String get pedalActionPageDown;

  /// No description provided for @pedalActionPageUp.
  ///
  /// In en, this message translates to:
  /// **'Scroll page up'**
  String get pedalActionPageUp;

  /// No description provided for @pedalKeyNone.
  ///
  /// In en, this message translates to:
  /// **'Unassigned'**
  String get pedalKeyNone;

  /// No description provided for @dataTransferSettingPedalBindings.
  ///
  /// In en, this message translates to:
  /// **'Stage foot-pedal bindings'**
  String get dataTransferSettingPedalBindings;

  /// No description provided for @audioPlayChordTooltip.
  ///
  /// In en, this message translates to:
  /// **'Play chord preview'**
  String get audioPlayChordTooltip;

  /// No description provided for @audioPlayScaleTooltip.
  ///
  /// In en, this message translates to:
  /// **'Play scale preview'**
  String get audioPlayScaleTooltip;

  /// No description provided for @audioPlayLickTooltip.
  ///
  /// In en, this message translates to:
  /// **'Play lick preview'**
  String get audioPlayLickTooltip;

  /// No description provided for @audioUnavailableTooltip.
  ///
  /// In en, this message translates to:
  /// **'Offline audio playback is unavailable on this platform'**
  String get audioUnavailableTooltip;

  /// No description provided for @audioStopTooltip.
  ///
  /// In en, this message translates to:
  /// **'Stop audio preview'**
  String get audioStopTooltip;

  /// No description provided for @pdfExportSongAction.
  ///
  /// In en, this message translates to:
  /// **'Export song PDF'**
  String get pdfExportSongAction;

  /// No description provided for @pdfExportGigAction.
  ///
  /// In en, this message translates to:
  /// **'Export setlist PDF'**
  String get pdfExportGigAction;

  /// No description provided for @pdfExportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Exported PDF to {path}.'**
  String pdfExportSuccess(String path);

  /// No description provided for @pdfExportWebSuccess.
  ///
  /// In en, this message translates to:
  /// **'Downloaded {filename}.'**
  String pdfExportWebSuccess(String filename);

  /// No description provided for @pdfExportFailed.
  ///
  /// In en, this message translates to:
  /// **'PDF export failed: {error}'**
  String pdfExportFailed(String error);

  /// No description provided for @pdfExportNoSongsInGig.
  ///
  /// In en, this message translates to:
  /// **'Add at least one available song before exporting a setlist PDF.'**
  String get pdfExportNoSongsInGig;

  /// No description provided for @songDeleteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete song'**
  String get songDeleteTooltip;

  /// No description provided for @songDeleteDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete song file?'**
  String get songDeleteDialogTitle;

  /// No description provided for @songDeleteDialogMessage.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete \"{name}\" from your song library? Any gigs referencing this song will keep it visible as a broken link for manual relinking.'**
  String songDeleteDialogMessage(String name);

  /// No description provided for @songDeleteConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Delete file'**
  String get songDeleteConfirmAction;

  /// No description provided for @songDeletedMessage.
  ///
  /// In en, this message translates to:
  /// **'Deleted \"{name}\".'**
  String songDeletedMessage(String name);

  /// No description provided for @songDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to delete song: {error}'**
  String songDeleteFailed(String error);

  /// No description provided for @relinkSuggestedHeading.
  ///
  /// In en, this message translates to:
  /// **'Suggested matches'**
  String get relinkSuggestedHeading;

  /// No description provided for @relinkAllLibraryHeading.
  ///
  /// In en, this message translates to:
  /// **'All library songs'**
  String get relinkAllLibraryHeading;

  /// No description provided for @relinkMatchScore.
  ///
  /// In en, this message translates to:
  /// **'{percent}% match'**
  String relinkMatchScore(int percent);

  /// No description provided for @relinkReasonMoved.
  ///
  /// In en, this message translates to:
  /// **'Same filename in another folder'**
  String get relinkReasonMoved;

  /// No description provided for @relinkReasonConverted.
  ///
  /// In en, this message translates to:
  /// **'Matching title with different extension'**
  String get relinkReasonConverted;

  /// No description provided for @relinkReasonSimilar.
  ///
  /// In en, this message translates to:
  /// **'Similar filename'**
  String get relinkReasonSimilar;

  /// No description provided for @splashTagline.
  ///
  /// In en, this message translates to:
  /// **'Song Library · Setlists · Theory Studio'**
  String get splashTagline;

  /// No description provided for @splashSkipHint.
  ///
  /// In en, this message translates to:
  /// **'Tap or press any key to continue'**
  String get splashSkipHint;

  /// No description provided for @editorScanSongChords.
  ///
  /// In en, this message translates to:
  /// **'Scan song chords ({count})'**
  String editorScanSongChords(int count);

  /// No description provided for @editorScanChordsDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Chord Charts from Song'**
  String get editorScanChordsDialogTitle;

  /// No description provided for @editorScanChordsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Scanned {count} unique chords for {instrument} ({tuning}). Select the chord charts to insert as ChordPro definitions.'**
  String editorScanChordsSubtitle(int count, String instrument, String tuning);

  /// No description provided for @editorScanChordsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No inline [Chord] tokens were found in this song yet.'**
  String get editorScanChordsEmpty;

  /// No description provided for @editorScanChordsSelectMissing.
  ///
  /// In en, this message translates to:
  /// **'Select missing'**
  String get editorScanChordsSelectMissing;

  /// No description provided for @editorScanChordsSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get editorScanChordsSelectAll;

  /// No description provided for @editorScanChordsClearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get editorScanChordsClearSelection;

  /// No description provided for @editorScanChordsAlreadyDefined.
  ///
  /// In en, this message translates to:
  /// **'Already defined'**
  String get editorScanChordsAlreadyDefined;

  /// No description provided for @editorScanChordsNoChartFound.
  ///
  /// In en, this message translates to:
  /// **'No chart available for this token'**
  String get editorScanChordsNoChartFound;

  /// No description provided for @editorScanChordsAddSelected.
  ///
  /// In en, this message translates to:
  /// **'Add {count} chord charts'**
  String editorScanChordsAddSelected(int count);

  /// No description provided for @editorScanChordsAddedMessage.
  ///
  /// In en, this message translates to:
  /// **'Added {count} chord charts to the song.'**
  String editorScanChordsAddedMessage(int count);

  /// No description provided for @editorScanChordsPrevVoicing.
  ///
  /// In en, this message translates to:
  /// **'Previous voicing'**
  String get editorScanChordsPrevVoicing;

  /// No description provided for @editorScanChordsNextVoicing.
  ///
  /// In en, this message translates to:
  /// **'Next voicing'**
  String get editorScanChordsNextVoicing;

  /// No description provided for @songLinkOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to open link: {url}'**
  String songLinkOpenFailed(String url);

  /// No description provided for @aboutBandMoleHeading.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutBandMoleHeading;

  /// No description provided for @aboutBandMoleVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String aboutBandMoleVersion(String version);

  /// No description provided for @aboutBandMoleSummary.
  ///
  /// In en, this message translates to:
  /// **'Offline-first song library, setlist manager, ChordPro editor, and Music Theory Studio for musicians.'**
  String get aboutBandMoleSummary;

  /// No description provided for @aboutBandMoleLicense.
  ///
  /// In en, this message translates to:
  /// **'License: GNU AGPL-3.0-or-later — Copyright (C) 2026 Daniel De Leonardis'**
  String get aboutBandMoleLicense;

  /// No description provided for @aboutBandMoleLegalese.
  ///
  /// In en, this message translates to:
  /// **'Copyright (C) 2026 Daniel De Leonardis\nLicensed under the GNU Affero General Public License v3.0 or later (AGPL-3.0-or-later).'**
  String get aboutBandMoleLegalese;

  /// No description provided for @aboutBandMoleAttribution.
  ///
  /// In en, this message translates to:
  /// **'Metadata lookup powered by MusicBrainz. Supports ChordPro 6.101 directives.'**
  String get aboutBandMoleAttribution;

  /// No description provided for @aboutBandMoleLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get aboutBandMoleLicenses;

  /// No description provided for @capoOpenChoice.
  ///
  /// In en, this message translates to:
  /// **'Open ({key})'**
  String capoOpenChoice(String key);

  /// No description provided for @capoLegendOpen.
  ///
  /// In en, this message translates to:
  /// **'Open-friendly'**
  String get capoLegendOpen;

  /// No description provided for @capoLegendBarre.
  ///
  /// In en, this message translates to:
  /// **'Barre / moved'**
  String get capoLegendBarre;

  /// No description provided for @pedalActiveBadge.
  ///
  /// In en, this message translates to:
  /// **'Pedal'**
  String get pedalActiveBadge;

  /// No description provided for @gigProgressLabel.
  ///
  /// In en, this message translates to:
  /// **'Song {current} of {total}'**
  String gigProgressLabel(int current, int total);

  /// No description provided for @editorUnsavedBadge.
  ///
  /// In en, this message translates to:
  /// **'Unsaved'**
  String get editorUnsavedBadge;

  /// No description provided for @editorStatusPosition.
  ///
  /// In en, this message translates to:
  /// **'Ln {line}, Col {column}'**
  String editorStatusPosition(int line, int column);

  /// No description provided for @editorStatusChords.
  ///
  /// In en, this message translates to:
  /// **'{count} chords'**
  String editorStatusChords(int count);

  /// No description provided for @editorPreviewHeader.
  ///
  /// In en, this message translates to:
  /// **'Live Preview'**
  String get editorPreviewHeader;

  /// No description provided for @gigsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No gigs yet'**
  String get gigsEmptyTitle;

  /// No description provided for @gigsEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create a gig to organize sets, reorder songs, and perform hands-free.'**
  String get gigsEmptySubtitle;

  /// No description provided for @licksShowingCount.
  ///
  /// In en, this message translates to:
  /// **'Showing {shown} of {total} licks'**
  String licksShowingCount(int shown, int total);

  /// No description provided for @licksResetFilters.
  ///
  /// In en, this message translates to:
  /// **'Reset filters'**
  String get licksResetFilters;

  /// No description provided for @chartsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Try another chord symbol, inversion filter, or browse the chord catalog.'**
  String get chartsEmptyHint;

  /// No description provided for @relinkSearchLibraryHint.
  ///
  /// In en, this message translates to:
  /// **'Filter library songs...'**
  String get relinkSearchLibraryHint;

  /// No description provided for @dataTransferImportHeroTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore from a BandMole backup'**
  String get dataTransferImportHeroTitle;

  /// No description provided for @dataTransferImportHeroSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a .zip archive exported from BandMole to preview and restore gigs, charts, tunings, licks, settings, and songs.'**
  String get dataTransferImportHeroSubtitle;

  /// No description provided for @dataTransferSelectedSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} items selected'**
  String dataTransferSelectedSummary(int count);

  /// No description provided for @metadataLoadingStatus.
  ///
  /// In en, this message translates to:
  /// **'Querying MusicBrainz for recordings and credits...'**
  String get metadataLoadingStatus;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
