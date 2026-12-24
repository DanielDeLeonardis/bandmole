import 'package:bandmole/src/features/song_charts/data/sqlite_guitar_lick_repository.dart';
import 'package:bandmole/src/features/song_charts/domain/guitar_lick.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

GuitarLickRepository createGuitarLickRepository(Ref ref) {
  return SharedPreferencesGuitarLickRepository();
}
