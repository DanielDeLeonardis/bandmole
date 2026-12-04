import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'bandmole_database_provider_stub.dart'
    if (dart.library.io) 'bandmole_database_provider_io.dart'
    as impl;

final Provider<BandMoleDatabase?> bandMoleDatabaseProvider =
    impl.bandMoleDatabaseProvider;
