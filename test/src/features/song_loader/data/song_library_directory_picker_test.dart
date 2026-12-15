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
    test('passes validated initial directory to dialog runner', () async {
      final calls = <(String, String?)>[];
      final picked =
          await SongLibraryDirectoryPickerHelper.pickWindowsDirectory(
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
      () async {
        final calls = <(String, String?)>[];
        final picked =
            await SongLibraryDirectoryPickerHelper.pickWindowsDirectory(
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

    test(
      'rethrows when dialog runner still fails with null initialDirectory',
      () async {
        final calls = <String?>[];
        await expectLater(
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
      },
    );
  });

  group('SongLibraryDirectoryPickerHelper.pickLinuxDirectory', () {
    test('returns portal result directly when XDG portal succeeds', () async {
      final portalCalls = <(String, String?)>[];
      var processCalled = false;

      final picked = await SongLibraryDirectoryPickerHelper.pickLinuxDirectory(
        title: 'Select song library folder',
        initialDirectory: '/home/musician/missing',
        directoryExists: (path) => path == '/home/musician',
        portalPicker: (title, initialDir) async {
          portalCalls.add((title, initialDir));
          return '/home/musician/Songs';
        },
        processRunner: (_, _) async {
          processCalled = true;
          return ProcessResult(0, 0, '', '');
        },
      );

      expect(picked, '/home/musician/Songs');
      expect(portalCalls, [('Select song library folder', '/home/musician')]);
      expect(processCalled, isFalse);
    });

    test('falls back to zenity when portal throws and handles selection, empty stdout, and cancel', () async {
      final commands = <(String, List<String>)>[];

      final picked = await SongLibraryDirectoryPickerHelper.pickLinuxDirectory(
        title: 'Select song library folder',
        initialDirectory: '/home/musician/Songs',
        directoryExists: (path) => path == '/home/musician/Songs',
        portalPicker: (_, _) async => throw StateError('No D-Bus portal'),
        processRunner: (exe, args) async {
          commands.add((exe, args));
          return ProcessResult(0, 0, '/home/musician/Songs\n', '');
        },
      );
      expect(picked, '/home/musician/Songs');
      expect(commands.single.$1, 'zenity');
      expect(
        commands.single.$2,
        contains('--filename=/home/musician/Songs/'),
      );

      // Trailing slash preserved & empty stdout returns null.
      final emptyOut =
          await SongLibraryDirectoryPickerHelper.pickLinuxDirectory(
            title: 'Select',
            initialDirectory: '/',
            directoryExists: (path) => path == '/',
            portalPicker: (_, _) async => throw StateError('No portal'),
            processRunner: (exe, args) async {
              expect(args, contains('--filename=/'));
              return ProcessResult(0, 0, '   \n', '');
            },
          );
      expect(emptyOut, isNull);

      // Exit code 1 (cancel) and 5 (timeout) return null without trying kdialog.
      for (final cancelCode in [1, 5]) {
        final seen = <String>[];
        final cancelled =
            await SongLibraryDirectoryPickerHelper.pickLinuxDirectory(
              title: 'Select',
              portalPicker: (_, _) async => throw StateError('No portal'),
              directoryExists: (_) => false,
              processRunner: (exe, _) async {
                seen.add(exe);
                return ProcessResult(0, cancelCode, '', '');
              },
            );
        expect(cancelled, isNull);
        expect(seen, ['zenity']);
      }
    });

    test('falls back to kdialog when zenity is unavailable and handles selection, empty stdout, cancel, and total failure', () async {
      final seen = <(String, List<String>)>[];

      final picked = await SongLibraryDirectoryPickerHelper.pickLinuxDirectory(
        title: 'Select Songs',
        initialDirectory: '/music',
        directoryExists: (path) => path == '/music',
        portalPicker: (_, _) async => throw StateError('No portal'),
        processRunner: (exe, args) async {
          seen.add((exe, args));
          if (exe == 'zenity') {
            throw const ProcessException('zenity', [], 'Not found');
          }
          return ProcessResult(0, 0, '/music/chopro\n', '');
        },
      );
      expect(picked, '/music/chopro');
      expect(seen.map((e) => e.$1), ['zenity', 'kdialog']);
      expect(seen.last.$2, ['--getexistingdirectory', '/music', '--title', 'Select Songs']);

      // kdialog empty stdout -> null.
      final emptyOut =
          await SongLibraryDirectoryPickerHelper.pickLinuxDirectory(
            title: 'Select Songs',
            directoryExists: (_) => false,
            portalPicker: (_, _) async => throw StateError('No portal'),
            processRunner: (exe, args) async {
              if (exe == 'zenity') {
                return ProcessResult(0, 2, '', 'error');
              }
              expect(args[1], '.');
              return ProcessResult(0, 0, ' \n', '');
            },
          );
      expect(emptyOut, isNull);

      // kdialog exit code 1 (cancel) -> null.
      final cancelled =
          await SongLibraryDirectoryPickerHelper.pickLinuxDirectory(
            title: 'Select Songs',
            directoryExists: (_) => false,
            portalPicker: (_, _) async => throw StateError('No portal'),
            processRunner: (exe, _) async {
              if (exe == 'zenity') {
                throw const ProcessException('zenity', [], 'Not found');
              }
              return ProcessResult(0, 1, '', '');
            },
          );
      expect(cancelled, isNull);

      // Portal, zenity, and kdialog all fail -> throws descriptive StateError.
      await expectLater(
        () => SongLibraryDirectoryPickerHelper.pickLinuxDirectory(
          title: 'Select Songs',
          directoryExists: (_) => false,
          portalPicker: (_, _) async => throw StateError('No portal'),
          processRunner: (exe, _) async {
            throw ProcessException(exe, [], 'Not found');
          },
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('xdg-desktop-portal'),
          ),
        ),
      );
    });
  });
}
