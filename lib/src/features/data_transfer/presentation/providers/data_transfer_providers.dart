import 'package:bandmole/src/core/providers/app_settings_provider.dart';
import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/providers/chordpro_preferences_provider.dart';
import 'package:bandmole/src/features/data_transfer/data/data_transfer_service.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_file_gateway.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/chord_chart_favorites_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/guitar_lick_repository_provider.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/instrument_tuning_repository_provider.dart';
import 'package:bandmole/src/features/song_discovery/presentation/providers/discovery_cache_provider.dart';
import 'package:bandmole/src/features/song_groups/presentation/providers/gig_repository_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data_transfer_file_gateway_stub.dart'
    if (dart.library.io) 'data_transfer_file_gateway_io.dart'
    as impl;

final Provider<DataTransferFileGateway> dataTransferFileGatewayProvider =
    impl.dataTransferFileGatewayProvider;

class DataTransferImportRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

/// Incremented whenever a Release 6 archive import commits so `MainView` and
/// other screens immediately refresh songs, gigs, and broken-link state.
final NotifierProvider<DataTransferImportRevisionNotifier, int>
dataTransferImportRevisionProvider =
    NotifierProvider<DataTransferImportRevisionNotifier, int>(
      DataTransferImportRevisionNotifier.new,
    );

final Provider<DataTransferService> dataTransferServiceProvider =
    Provider<DataTransferService>((ref) {
      return DataTransferService(
        gigRepository: ref.watch(gigRepositoryProvider),
        favoritesRepository: ref.watch(chordChartFavoritesRepositoryProvider),
        tuningRepository: ref.watch(instrumentTuningRepositoryProvider),
        lickRepository: ref.watch(guitarLickRepositoryProvider),
        chordProPreferencesRepository: ref.watch(
          chordProPreferencesRepositoryProvider,
        ),
        discoveryCacheRepository: ref.watch(discoveryCacheRepositoryProvider),
        appSettingsRepository: ref.watch(appSettingsRepositoryProvider),
        fileGateway: ref.watch(dataTransferFileGatewayProvider),
        unifiedDatabase: ref.watch(bandMoleDatabaseProvider),
      );
    });
