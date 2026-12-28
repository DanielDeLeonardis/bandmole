import 'package:bandmole/src/core/providers/app_settings_provider.dart';
import 'package:bandmole/src/features/preferences/domain/pedal_bindings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PedalBindingsController extends Notifier<PedalBindings> {
  static const String storageKey = 'stage_pedal_bindings_v1';

  Future<void>? _loadFuture;
  int _mutationVersion = 0;

  @override
  PedalBindings build() {
    _loadFuture = null;
    _mutationVersion = 0;
    Future<void>.microtask(load);
    return const PedalBindings();
  }

  Future<void> load() {
    return _loadFuture ??= _performLoad();
  }

  Future<void> _performLoad() async {
    final versionAtStart = _mutationVersion;
    try {
      final raw = await ref
          .read(appSettingsRepositoryProvider)
          .getString(storageKey);
      if (!ref.mounted || _mutationVersion != versionAtStart) return;
      state = PedalBindings.fromJsonString(raw);
    } catch (_) {
      // Keep default bindings if settings storage is unavailable.
    }
  }

  Future<void> _save(PedalBindings next) async {
    _mutationVersion++;
    state = next;
    try {
      await ref
          .read(appSettingsRepositoryProvider)
          .setString(storageKey, next.toJsonString());
    } catch (_) {}
  }

  Future<void> setEnabled(bool enabled) =>
      _save(state.copyWith(enabled: enabled));

  Future<void> setActionKey(PedalAction action, PedalKeyOption key) =>
      _save(state.withActionKey(action, key));

  Future<void> applyPreset(PedalBindings preset) => _save(preset);

  Future<void> resetDefaults() => _save(const PedalBindings());
}

final pedalBindingsProvider =
    NotifierProvider<PedalBindingsController, PedalBindings>(
      PedalBindingsController.new,
    );
