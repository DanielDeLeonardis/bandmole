import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/chordpro_editor/data/sqlite_chordpro_preferences_repository.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/auto_scrollable_text_provider.dart';
import 'package:bandmole/src/features/metadata/data/shared_preferences_metadata_preferences_repository.dart';
import 'package:bandmole/src/features/preferences/data/preference_service.dart';
import 'package:bandmole/src/features/preferences/domain/app_themes.dart';
import 'package:bandmole/src/features/preferences/presentation/providers/pedal_bindings_provider.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/instrument_l10n.dart';

/// Shared localization helpers for Data Transfer UI items, conflicts, and errors.
class DataTransferL10n {
  const DataTransferL10n._();

  static String settingLabel(String key, AppLocalizations l10n) {
    switch (key) {
      case themePreferenceKey:
        return l10n.dataTransferSettingTheme;
      case SongChartsController.instrumentPrefKey:
        return l10n.dataTransferSettingChartInstrument;
      case SongChartsController.selectedTuningsPrefKey:
        return l10n.dataTransferSettingSelectedTunings;
      case SongChartsController.leftHandedPrefKey:
        return l10n.dataTransferSettingLeftHanded;
      case AutoScrollableTextNotifier.defaultFontSizeSettingKey:
        return l10n.dataTransferSettingDefaultFontSize;
      case SqliteChordProPreferencesRepository.hintDismissedKey:
        return l10n.dataTransferSettingEditorHintDismissed;
      case SqliteChordProPreferencesRepository.recentDirectivesPrefsKey:
        return l10n.dataTransferSettingRecentDirectives;
      case SqliteChordProPreferencesRepository.paletteCollapsedPrefsKey:
        return l10n.dataTransferSettingPaletteCollapsed;
      case SharedPreferencesMetadataPreferencesRepository.storageKey:
        return l10n.dataTransferSettingMetadataPrefs;
      case PedalBindingsController.storageKey:
        return l10n.dataTransferSettingPedalBindings;
      case DataTransferBundle.customEditorChordsSettingKey:
        return l10n.dataTransferSettingEditorChords;
      default:
        return key;
    }
  }

  static String settingValueSummary(
    String key,
    String rawValue,
    AppLocalizations l10n,
  ) {
    switch (key) {
      case themePreferenceKey:
        switch (rawValue) {
          case 'light':
          case 'greenLight':
          case 'blueLight':
            return l10n.themeLight;
          case 'dark':
          case 'greenDark':
          case 'blueDark':
            return l10n.themeDark;
          default:
            for (final theme in AppTheme.values) {
              if (theme.name == rawValue) return rawValue;
            }
            return rawValue;
        }
      case SongChartsController.instrumentPrefKey:
        final parsedInstrument = ChordInstrument.tryFromId(rawValue);
        if (parsedInstrument != null) {
          return localizedInstrumentName(l10n, parsedInstrument);
        }
        return rawValue;
      case SongChartsController.selectedTuningsPrefKey:
        return l10n.dataTransferValueCustomConfig;
      case SongChartsController.leftHandedPrefKey:
      case SqliteChordProPreferencesRepository.hintDismissedKey:
      case SqliteChordProPreferencesRepository.paletteCollapsedPrefsKey:
        return rawValue == 'true'
            ? l10n.dataTransferValueEnabled
            : l10n.dataTransferValueDisabled;
      case SqliteChordProPreferencesRepository.recentDirectivesPrefsKey:
        return l10n.dataTransferValueCustomConfig;
      case SharedPreferencesMetadataPreferencesRepository.storageKey:
      case PedalBindingsController.storageKey:
        return l10n.dataTransferValueCustomConfig;
      default:
        return rawValue;
    }
  }

  static String conflictLabel(ImportConflict conflict, AppLocalizations l10n) {
    if (conflict.category == DataTransferCategory.settings) {
      return settingLabel(conflict.conflictKey, l10n);
    }
    if (conflict.category == DataTransferCategory.favorites ||
        conflict.category == DataTransferCategory.customTunings) {
      final match = RegExp(r'^(.*)\(([^()]+)\)$').firstMatch(
        conflict.displayLabel,
      );
      if (match != null) {
        final instrument = ChordInstrument.tryFromId(match.group(2)!.trim());
        if (instrument != null) {
          return '${match.group(1)!.trim()} (${localizedInstrumentName(l10n, instrument)})';
        }
      }
    }
    return conflict.displayLabel;
  }

  static String conflictExistingSummary(
    ImportConflict conflict,
    AppLocalizations l10n,
  ) {
    if (conflict.existingCount != null) {
      return l10n.dataTransferSetCount(conflict.existingCount!);
    }
    if (conflict.existingBytes != null) {
      return l10n.dataTransferByteCount(conflict.existingBytes!);
    }
    if (conflict.category == DataTransferCategory.settings) {
      return settingValueSummary(
        conflict.conflictKey,
        conflict.existingSummary,
        l10n,
      );
    }
    return conflict.existingSummary;
  }

  static String conflictIncomingSummary(
    ImportConflict conflict,
    AppLocalizations l10n,
  ) {
    if (conflict.incomingCount != null) {
      return l10n.dataTransferSetCount(conflict.incomingCount!);
    }
    if (conflict.incomingBytes != null) {
      return l10n.dataTransferByteCount(conflict.incomingBytes!);
    }
    if (conflict.category == DataTransferCategory.settings) {
      return settingValueSummary(
        conflict.conflictKey,
        conflict.incomingSummary,
        l10n,
      );
    }
    return conflict.incomingSummary;
  }

  static String validationErrorMessage(
    ArchiveValidationException error,
    AppLocalizations l10n,
  ) {
    switch (error.code) {
      case ArchiveValidationErrorCode.corruptedZip:
        return l10n.dataTransferErrorCorruptedZip;
      case ArchiveValidationErrorCode.missingManifest:
        return l10n.dataTransferErrorMissingManifest;
      case ArchiveValidationErrorCode.unsupportedSchemaVersion:
        return l10n.dataTransferErrorUnsupportedVersion;
      case ArchiveValidationErrorCode.invalidJsonSchema:
        return l10n.dataTransferErrorInvalidSchema;
      case ArchiveValidationErrorCode.unsafePath:
        return l10n.dataTransferErrorUnsafePath;
    }
  }
}
