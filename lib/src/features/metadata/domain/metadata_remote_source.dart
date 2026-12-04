import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';

class MetadataOfflineException implements Exception {
  const MetadataOfflineException([this.message = 'Offline or network unavailable']);

  final String message;

  @override
  String toString() => 'MetadataOfflineException: $message';
}

class MetadataRemoteException implements Exception {
  const MetadataRemoteException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => statusCode == null
      ? 'MetadataRemoteException: $message'
      : 'MetadataRemoteException($statusCode): $message';
}

abstract interface class MetadataRemoteSource {
  Future<List<MetadataCandidate>> searchRecordings(
    MetadataQuery query, {
    int limit = 8,
  });

  Future<({List<String> composers, List<String> lyricists})> fetchWorkCredits(
    String recordingId,
  );
}
