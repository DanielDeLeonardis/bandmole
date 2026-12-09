import 'package:bandmole/src/features/data_transfer/data/unsupported_data_transfer_file_gateway.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_file_gateway.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<DataTransferFileGateway> dataTransferFileGatewayProvider =
    Provider<DataTransferFileGateway>(
      (ref) => const UnsupportedDataTransferFileGateway(),
    );
