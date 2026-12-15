import 'package:bandmole/src/features/data_transfer/data/web_data_transfer_file_gateway.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_file_gateway.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/web_song_library_store_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<DataTransferFileGateway> dataTransferFileGatewayProvider =
    Provider<DataTransferFileGateway>(
      (ref) => WebDataTransferFileGateway(
        store: ref.watch(webSongLibraryStoreProvider),
      ),
    );
