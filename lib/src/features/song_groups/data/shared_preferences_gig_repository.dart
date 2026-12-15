import 'dart:convert';

import 'package:bandmole/src/core/domain/app_settings_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_repository.dart';

typedef StorageQuotaExceededCallback = Future<void> Function();

/// Persists gigs and sets as JSON via [AppSettingsRepository] (`SharedPreferences`
/// / browser `localStorage`) on non-SQLite platforms such as Web.
class SharedPreferencesGigRepository implements GigRepository {
  SharedPreferencesGigRepository(
    this._settings, {
    this.onStorageQuotaExceeded,
  });

  static const String storageKey = 'bandmole_gigs_v1';

  final AppSettingsRepository _settings;
  final StorageQuotaExceededCallback? onStorageQuotaExceeded;

  @override
  Future<List<Gig>> loadGigs() async {
    final raw = await _settings.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return const <Gig>[];
    }
    try {
      final decoded = jsonDecode(raw) as List<Object?>;
      return decoded
          .whereType<Map<String, Object?>>()
          .map(Gig.fromJson)
          .toList(growable: false);
    } catch (_) {
      return const <Gig>[];
    }
  }

  @override
  Future<void> saveGig(Gig gig) async {
    final current = List<Gig>.of(await loadGigs());
    final index = current.indexWhere((existing) => existing.id == gig.id);
    if (index >= 0) {
      current[index] = gig;
    } else {
      current.add(gig);
    }
    await _persist(current);
  }

  @override
  Future<void> deleteGig(String gigId) async {
    final current = (await loadGigs())
        .where((gig) => gig.id != gigId)
        .toList(growable: false);
    await _persist(current);
  }

  Future<void> _persist(List<Gig> gigs) async {
    final payload = jsonEncode(gigs.map((g) => g.toJson()).toList());
    try {
      await _settings.setString(storageKey, payload);
    } catch (error) {
      final onQuota = onStorageQuotaExceeded;
      if (onQuota != null && _looksLikeQuotaError(error)) {
        await onQuota();
        await _settings.setString(storageKey, payload);
        return;
      }
      rethrow;
    }
  }

  static bool _looksLikeQuotaError(Object error) {
    final text = error.toString().toLowerCase();
    return text.contains('quota') || text.contains('storage');
  }
}
