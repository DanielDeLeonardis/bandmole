abstract interface class ChordProPreferencesRepository {
  Future<List<String>> loadGlobalCustomDirectives();
  Future<void> addGlobalCustomDirective(String name);
  Future<void> removeGlobalCustomDirective(String name);
  Future<List<String>> loadChordPalette();
  Future<void> addChordToPalette(String chord);
  Future<void> removeChordFromPalette(String chord);
  Future<bool> isHintDismissed();
  Future<void> setHintDismissed(bool dismissed);
}
