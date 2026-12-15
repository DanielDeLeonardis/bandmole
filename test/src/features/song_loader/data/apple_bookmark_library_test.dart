import 'dart:io';

import 'package:bandmole/src/features/song_loader/data/apple_bookmark_library.dart';
import 'package:bandmole/src/features/song_loader/data/io_song_library_scanner.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('bandmole/apple_bookmarks');
  const library = AppleBookmarkLibrary();

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('AppleBookmarkLibrary saves, resolves, and stops security-scoped bookmarks', () async {
    final calls = <(String, Object?)>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add((call.method, call.arguments));
          switch (call.method) {
            case 'saveBookmark':
              return true;
            case 'resolveBookmark':
              return '/Users/musician/Songs';
            case 'stopAccessing':
              return null;
            default:
              return null;
          }
        });

    expect(await library.saveBookmark('/Users/musician/Songs'), isTrue);
    expect(
      await library.resolveBookmark('/Users/musician/Songs'),
      '/Users/musician/Songs',
    );
    await library.stopAccessing('/Users/musician/Songs');

    expect(calls.map((c) => c.$1), [
      'saveBookmark',
      'resolveBookmark',
      'stopAccessing',
    ]);

    // Blank paths short-circuit cleanly without invoking native channel.
    expect(await library.saveBookmark('   '), isFalse);
    expect(await library.resolveBookmark('   '), isNull);
    await library.stopAccessing('   ');
    expect(calls, hasLength(3));
  });

  test('AppleBookmarkLibrary degrades safely on MissingPluginException, PlatformException, and blank results', () async {
    // No handler registered -> MissingPluginException handled safely.
    expect(await library.saveBookmark('/Users/musician/Songs'), isFalse);
    expect(await library.resolveBookmark('/Users/musician/Songs'), isNull);
    await library.stopAccessing('/Users/musician/Songs');

    // PlatformException handled safely.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async {
          throw PlatformException(code: 'DENIED', message: 'No access');
        });
    expect(await library.saveBookmark('/Users/musician/Songs'), isFalse);
    expect(await library.resolveBookmark('/Users/musician/Songs'), isNull);
    await library.stopAccessing('/Users/musician/Songs');

    // Empty / null native replies handled safely.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'resolveBookmark') return '   ';
          return null;
        });
    expect(await library.saveBookmark('/Users/musician/Songs'), isFalse);
    expect(await library.resolveBookmark('/Users/musician/Songs'), isNull);
  });

  test('IoSongLibraryScanner resolves Apple bookmark path before scanning when enabled', () async {
    final dir = await Directory.systemTemp.createTemp('bandmole_apple_bm_test');
    addTearDown(() => dir.delete(recursive: true));
    await File(
      '${dir.path}${Platform.pathSeparator}bookmark_song.chopro',
    ).writeAsString('[G]Hello Apple');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'resolveBookmark') {
            return dir.path;
          }
          return null;
        });

    const scanner = IoSongLibraryScanner(useAppleBookmarks: true);
    final result = await scanner.scan('/stale/moved/folder');
    expect(result.rootUnavailable, isFalse);
    expect(result.songs, hasLength(1));
    expect(result.songs.single.path, endsWith('bookmark_song.chopro'));
  });
}
