import 'dart:typed_data';

import 'package:bandmole/src/features/song_discovery/domain/discovery_models.dart';

/// Result returned by a single discovery adapter when fetching a catalog index.
class DiscoveryAdapterCatalogResult {
  const DiscoveryAdapterCatalogResult({
    required this.candidates,
    this.usedOfflineCache = false,
    this.warning,
    this.corsBlocked = false,
  });

  final List<DiscoveryCandidate> candidates;
  final bool usedOfflineCache;
  final String? warning;
  final bool corsBlocked;
}

/// Pluggable contract for online free ChordPro discovery sources
/// (e.g. OzBCoz, public-domain GitHub repositories, custom JSON catalogs).
abstract interface class ChordProDiscoverySource {
  DiscoverySourceType get sourceType;
  String get displayName;

  Future<DiscoveryAdapterCatalogResult> fetchCatalog({
    String? instrument,
    String? keyword,
    bool forceRefresh = false,
  });

  Future<({String text, Uint8List bytes})> fetchSongContent(
    DiscoveryCandidate candidate,
  );
}
