import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';

String localizedInstrumentName(
  AppLocalizations l10n,
  ChordInstrument instrument,
) {
  switch (instrument) {
    case ChordInstrument.guitar:
      return l10n.chartsInstrumentGuitar;
    case ChordInstrument.guitar7:
      return l10n.chartsInstrumentGuitar7;
    case ChordInstrument.bass:
      return l10n.chartsInstrumentBass;
    case ChordInstrument.bass5:
      return l10n.chartsInstrumentBass5;
    case ChordInstrument.ukulele:
      return l10n.chartsInstrumentUkulele;
    case ChordInstrument.baritoneUkulele:
      return l10n.chartsInstrumentBaritoneUkulele;
    case ChordInstrument.mandolin:
      return l10n.chartsInstrumentMandolin;
    case ChordInstrument.banjo5:
      return l10n.chartsInstrumentBanjo5;
    case ChordInstrument.banjoTenor:
      return l10n.chartsInstrumentBanjoTenor;
    case ChordInstrument.cavaquinho:
      return l10n.chartsInstrumentCavaquinho;
    case ChordInstrument.bouzouki:
      return l10n.chartsInstrumentBouzouki;
    case ChordInstrument.piano:
      return l10n.chartsInstrumentPiano;
  }
}

String localizedInstrumentGroupName(
  AppLocalizations l10n,
  InstrumentGroup group,
) {
  switch (group) {
    case InstrumentGroup.guitar:
      return l10n.chartsGroupGuitar;
    case InstrumentGroup.bass:
      return l10n.chartsGroupBass;
    case InstrumentGroup.ukulele:
      return l10n.chartsGroupUkulele;
    case InstrumentGroup.folkAndWorld:
      return l10n.chartsGroupFolkAndWorld;
    case InstrumentGroup.keyboard:
      return l10n.chartsGroupKeyboard;
  }
}
