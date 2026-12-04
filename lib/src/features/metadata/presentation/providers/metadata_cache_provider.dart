import 'package:bandmole/src/features/metadata/domain/metadata_cache_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'metadata_cache_provider_stub.dart'
    if (dart.library.io) 'metadata_cache_provider_io.dart'
    as impl;

final Provider<MetadataCacheRepository> metadataCacheRepositoryProvider =
    impl.metadataCacheRepositoryProvider;
