import 'package:bandmole/src/features/song_loader/data/android_saf_library.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('bandmole/android_library');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('passes the previous tree URI to the root picker', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'pickRoot');
      expect(call.arguments, {'initialUri': 'content://library/root'});
      return 'content://library/new-root';
    });

    expect(
      await const AndroidSafLibrary().pickRoot(
        initialUri: 'content://library/root',
      ),
      'content://library/new-root',
    );
  });

  test('returns no scanned songs when the platform returns null', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => null);

    expect(await const AndroidSafLibrary().scan('content://library/root'), isEmpty);
    expect(await const AndroidSafLibrary().readBytes('content://song/one'), isEmpty);
  });

  test('maps scanned documents to SongFile paths', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'scan');
      return [
        {
          'uri': 'content://library/document/one',
          'displayPath': 'Setlist/one.cho',
        },
      ];
    });

    final songs = await const AndroidSafLibrary().scan('content://library/root');

    expect(songs, hasLength(1));
    expect(songs.single.path, 'content://library/document/one');
    expect(songs.single.displayPath, 'Setlist/one.cho');
  });

  test('writes songs through SAF channel and validates returned URI', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'writeSong');
      expect(call.arguments, {
        'uri': null,
        'treeUri': 'content://library/root',
        'relativePath': 'song.chopro',
        'text': '[C]Hello',
        'overwrite': true,
        'createSubfolders': false,
      });
      return 'content://library/document/saved';
    });

    expect(
      await const AndroidSafLibrary().writeSong(
        treeUri: 'content://library/root',
        relativePath: 'song.chopro',
        text: '[C]Hello',
        overwrite: true,
      ),
      'content://library/document/saved',
    );

    messenger.setMockMethodCallHandler(channel, (call) async => null);
    await expectLater(
      () => const AndroidSafLibrary().writeSong(
        uri: 'content://library/document/one',
        text: '[C]Hello',
      ),
      throwsA(isA<StateError>()),
    );

    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'deleteDocument');
      expect(call.arguments, {'uri': 'content://library/document/one'});
      return true;
    });
    expect(
      await const AndroidSafLibrary().deleteDocument(
        'content://library/document/one',
      ),
      isTrue,
    );
  });

  test('scanWithWarnings handles map payload with warnings and writeBytes validates URI', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'scan') {
        return {
          'songs': [
            {
              'uri': 'content://library/document/two',
              'displayPath': 'Encore/two.chopro',
            },
          ],
          'warnings': ['Could not read Restricted/'],
        };
      }
      if (call.method == 'writeBytes') {
        expect(call.arguments, {
          'uri': null,
          'treeUri': 'content://library/root',
          'relativePath': 'Encore/two.chopro',
          'bytes': Uint8List.fromList([0xEF, 0xBB, 0xBF, 65]),
          'overwrite': true,
          'createSubfolders': true,
        });
        return 'content://library/document/written-bytes';
      }
      return null;
    });

    final scanResult = await const AndroidSafLibrary().scanWithWarnings(
      'content://library/root',
    );
    expect(scanResult.songs.single.displayPath, 'Encore/two.chopro');
    expect(scanResult.warnings, ['Could not read Restricted/']);

    final savedUri = await const AndroidSafLibrary().writeBytes(
      treeUri: 'content://library/root',
      relativePath: 'Encore/two.chopro',
      bytes: Uint8List.fromList([0xEF, 0xBB, 0xBF, 65]),
      overwrite: true,
      createSubfolders: true,
    );
    expect(savedUri, 'content://library/document/written-bytes');

    messenger.setMockMethodCallHandler(channel, (call) async => null);
    await expectLater(
      () => const AndroidSafLibrary().writeBytes(
        uri: 'content://library/document/two',
        bytes: Uint8List.fromList([65]),
      ),
      throwsA(isA<StateError>()),
    );
  });
}