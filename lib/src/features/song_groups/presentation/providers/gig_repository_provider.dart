import 'package:bandmole/src/core/providers/bandmole_database_provider.dart';
import 'package:bandmole/src/features/song_groups/data/sqlite_gig_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final gigRepositoryProvider = Provider<GigRepository>((ref) {
  final database = ref.watch(bandMoleDatabaseProvider);
  if (database == null) {
    return _InMemoryGigRepository();
  }
  return SqliteGigRepository.shared(openDatabase: () => database.database);
});

class _InMemoryGigRepository implements GigRepository {
  final Map<String, Gig> _gigs = <String, Gig>{};

  @override
  Future<List<Gig>> loadGigs() async => List<Gig>.unmodifiable(_gigs.values);

  @override
  Future<void> saveGig(Gig gig) async => _gigs[gig.id] = gig;

  @override
  Future<void> deleteGig(String gigId) async => _gigs.remove(gigId);
}
