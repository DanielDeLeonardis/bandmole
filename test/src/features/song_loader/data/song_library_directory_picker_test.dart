import 'dart:io';

import 'package:bandmole/src/features/song_loader/data/song_library_directory_picker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SongLibraryDirectoryPickerHelper.resolveInitialDirectory', () {
    test('normalizes separators and returns existing Windows directory', () {
      final resolved = SongLibraryDirectoryPickerHelper.resolveInitialDirectory(
        'C:/Users/Musician/Songs',
        fallbackDirectory: r'C:\Fallback',
        normalizeWindowsSeparators: true,
        directoryExists: (path) => path == r'C:\Users\Musician\Songs',
      );

      expect(resolved, r'C:\Users\Musician\Songs');
    });

    test('walks up to nearest existing parent directory on Windows', () {
      final resolved = SongLibraryDirectoryPickerHelper.resolveInitialDirectory(
        r'C:\Users\Musician\DeletedFolder\Nested\',
        fallbackDirectory: r'C:\Fallback',
        normalizeWindowsSeparators: true,
        directoryExists: (path) => path == r'C:\Users\Musician',
      );

      expect(resolved, r'C:\Users\Musician');
    });

    test('walks up to drive root when only drive root exists', () {
      final resolved = SongLibraryDirectoryPickerHelper.resolveInitialDirectory(
        r'D:\MissingSongs',
        fallbackDirectory: r'C:\Fallback',
        normalizeWindowsSeparators: true,
        directoryExists: (path) => path == r'D:\',
      );

      expect(resolved, r'D:\');
    });

    test('falls back to fallbackDirectory when preferred drive is missing', () {
      final probed = <String>[];
      final resolved = SongLibraryDirectoryPickerHelper.resolveInitialDirectory(
        r'Z:\DisconnectedDrive\Songs',
        fallbackDirectory: r'C:\Workspace',
        normalizeWindowsSeparators: true,
        directoryExists: (path) {
          probed.add(path);
          return path == r'C:\Workspace';
        },
      );

      expect(resolved, r'C:\Workspace');
      expect(
        probed,
        containsAllInOrder([
          r'Z:\DisconnectedDrive\Songs',
          r'Z:\DisconnectedDrive',
          r'Z:\',
          r'C:\Workspace',
        ]),
      );
    });

    test('returns null when neither preferred nor fallback directory exists', () {
      final resolved = SongLibraryDirectoryPickerHelper.resolveInitialDirectory(
        r'Z:\Missing\Songs',
        fallbackDirectory: r'Y:\AlsoMissing',
        normalizeWindowsSeparators: true,
        directoryExists: (_) => false,
      );

      expect(resolved, isNull);
    });

    test('ignores null, blank, and content:// URIs', () {
      expect(
        SongLibraryDirectoryPickerHelper.resolveInitialDirectory(
          null,
          fallbackDirectory: '   ',
          normalizeWindowsSeparators: true,
          directoryExists: (_) => true,
        ),
        isNull,
      );

      expect(
        SongLibraryDirectoryPickerHelper.resolveInitialDirectory(
          'content://com.android.externalstorage.documents/tree/primary%3ASongs',
          fallbackDirectory: r'C:\ValidFallback',
          normalizeWindowsSeparators: true,
          directoryExists: (path) => path == r'C:\ValidFallback',
        ),
        r'C:\ValidFallback',
      );
    });

    test('handles UNC paths without probing invalid server-only roots', () {
      final probed = <String>[];
      final resolved = SongLibraryDirectoryPickerHelper.resolveInitialDirectory(
        r'\\nas\bandmole\missing',
        normalizeWindowsSeparators: true,
        directoryExists: (path) {
          probed.add(path);
          return false;
        },
      );

      expect(resolved, isNull);
      expect(probed, [r'\\nas\bandmole\missing', r'\\nas\bandmole']);
    });

    test('handles POSIX paths and separator-less paths', () {
      final resolvedPosix =
          SongLibraryDirectoryPickerHelper.resolveInitialDirectory(
            '/home/musician/deleted/nested/',
            normalizeWindowsSeparators: false,
            directoryExists: (path) => path == '/',
          );
      expect(resolvedPosix, '/');

      final resolvedRelative =
          SongLibraryDirectoryPickerHelper.resolveInitialDirectory(
            'relative_missing_folder',
            normalizeWindowsSeparators: false,
            directoryExists: (_) => false,
          );
      expect(resolvedRelative, isNull);
    });

    test('uses real filesystem checks by default', () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'bandmole_picker_helper_test',
      );
      addTearDown(() => tempDir.delete(recursive: true));

      final missingChild =
          '${tempDir.path}${Platform.pathSeparator}deleted_subfolder';
      final resolved = SongLibraryDirectoryPickerHelper.resolveInitialDirectory(
        missingChild,
      );
      expect(
        resolved,
        Platform.isWindows ? tempDir.path.replaceAll('/', '\\') : tempDir.path,
      );
    });
  });

  group('SongLibraryDirectoryPickerHelper.pickWindowsDirectory', () {
    test('passes validated initial directory to dialog runner', () {
      final calls = <(String, String?)>[];
      final picked = SongLibraryDirectoryPickerHelper.pickWindowsDirectory(
        title: 'Select song library folder',
        initialDirectory: 'C:/Songs/Missing',
        fallbackDirectory: r'C:\Fallback',
        directoryExists: (path) => path == r'C:\Songs',
        dialogRunner: (title, initialDir) {
          calls.add((title, initialDir));
          return r'C:\ChosenSongs';
        },
      );

      expect(picked, r'C:\ChosenSongs');
      expect(calls, [('Select song library folder', r'C:\Songs')]);
    });

    test(
      'retries once without initialDirectory when Windows shell throws',
      () {
        final calls = <(String, String?)>[];
        final picked = SongLibraryDirectoryPickerHelper.pickWindowsDirectory(
          title: 'Select song library folder',
          initialDirectory: r'C:\Songs',
          directoryExists: (path) => path == r'C:\Songs',
          dialogRunner: (title, initialDir) {
            calls.add((title, initialDir));
            if (initialDir != null) {
              throw StateError(
                'WindowsException HRESULT(0x80070002): The system cannot find the file specified.',
              );
            }
            return r'D:\RecoveredSongs';
          },
        );

        expect(picked, r'D:\RecoveredSongs');
        expect(calls, [
          ('Select song library folder', r'C:\Songs'),
          ('Select song library folder', null),
        ]);
      },
    );

    test('rethrows when dialog runner still fails with null initialDirectory', () {
      final calls = <String?>[];
      expect(
        () => SongLibraryDirectoryPickerHelper.pickWindowsDirectory(
          title: 'Select song library folder',
          initialDirectory: r'Z:\Missing',
          fallbackDirectory: r'Y:\Missing',
          directoryExists: (_) => false,
          dialogRunner: (_, initialDir) {
            calls.add(initialDir);
            throw StateError('Dialog unavailable');
          },
        ),
        throwsStateError,
      );
      expect(calls, [null]);
    });
  });
}
