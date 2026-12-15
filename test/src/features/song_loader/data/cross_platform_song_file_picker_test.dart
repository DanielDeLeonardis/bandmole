import 'package:bandmole/src/features/song_loader/data/cross_platform_song_file_picker.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_library_directory_picker_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CrossPlatformSongFilePicker returns SongFile when a path is chosen', () async {
    final picker = CrossPlatformSongFilePicker(
      pickPath: () async => '/home/musician/songs/opening.chopro',
    );
    final file = await picker.pickSongFile();
    expect(file, isNotNull);
    expect(file!.path, '/home/musician/songs/opening.chopro');
  });

  test('CrossPlatformSongFilePicker returns null when cancelled or empty', () async {
    final cancelled = CrossPlatformSongFilePicker(pickPath: () async => null);
    expect(await cancelled.pickSongFile(), isNull);

    final empty = CrossPlatformSongFilePicker(pickPath: () async => '');
    expect(await empty.pickSongFile(), isNull);
  });

  test('songLibraryDirectoryPickerProvider exposes a platform directory picker callback', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final callback = container.read(songLibraryDirectoryPickerProvider);
    expect(callback, isA<PlatformDirectoryPickerCallback>());
  });
}
