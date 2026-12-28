import 'dart:io';

import 'package:bandmole/src/core/data/pdf_file_saver.dart';
import 'package:bandmole/src/core/providers/pdf_file_saver_provider.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
import 'package:bandmole/src/features/song_groups/presentation/providers/gig_repository_provider.dart';
import 'package:bandmole/src/features/song_loader/data/android_saf_library.dart';
import 'package:bandmole/src/features/song_loader/data/song_file_deleter_io.dart' as io_del;
import 'package:bandmole/src/features/song_loader/data/song_file_deleter_stub.dart' as stub_del;
import 'package:bandmole/src/features/song_loader/data/song_file_deleter_web.dart' as web_del;
import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';
import 'package:bandmole/src/features/song_loader/domain/song.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file_deleter.dart';
import 'package:bandmole/src/features/song_loader/domain/song_library_scanner.dart';
import 'package:bandmole/src/features/song_loader/domain/song_repository.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_file_deleter_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_library_scanner_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_repository_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/views/main_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/async_test_helpers.dart';
import '../../../helpers/test_app.dart';

class _InMemoryGigRepo implements GigRepository {
  _InMemoryGigRepo(this.gigs);
  List<Gig> gigs;

  @override
  Future<List<Gig>> loadGigs() async => gigs;

  @override
  Future<void> saveGig(Gig gig) async {
    gigs = [...gigs.where((g) => g.id != gig.id), gig];
  }

  @override
  Future<void> deleteGig(String gigId) async {
    gigs = gigs.where((g) => g.id != gigId).toList();
  }
}

class _RecordingPdfSaver implements PdfFileSaver {
  bool isWebDownload = false;
  Object? error;
  bool returnNull = false;
  Uint8List? savedBytes;
  String? suggestedName;

  @override
  Future<PdfSaveResult?> savePdf({
    required Uint8List bytes,
    required String suggestedFileName,
    required String dialogTitle,
  }) async {
    if (error != null) throw error!;
    if (returnNull) return null;
    savedBytes = bytes;
    suggestedName = suggestedFileName;
    return PdfSaveResult(
      fileName: suggestedFileName,
      savedPath: isWebDownload ? null : '/exports/$suggestedFileName',
      isWebDownload: isWebDownload,
    );
  }
}

class _FakeSafLibrary extends AndroidSafLibrary {
  const _FakeSafLibrary(this.result);
  final bool result;

  @override
  Future<bool> deleteDocument(String uri) async => result;
}

class _InstantSongRepository implements SongRepository {
  @override
  Future<Song> loadSong(SongFile file) async {
    final text = File(file.path).readAsStringSync();
    return Song(file: file, text: text, isMalformed: false);
  }

  @override
  Future<SongFile?> pickSongFile() async => null;
}

class _InstantSongFileDeleter implements SongFileDeleter {
  bool throwOnDelete = false;

  @override
  Future<void> deleteSong({
    required String rootDirectory,
    required SongFile file,
  }) async {
    if (throwOnDelete) {
      throw StateError('Permission denied');
    }
    final target = File(file.path);
    if (target.existsSync()) {
      target.deleteSync();
    }
  }
}

class _InstantLibraryScanner implements SongLibraryScanner {
  @override
  Future<SongLibraryScanResult> scan(String rootDirectory) async {
    final dir = Directory(rootDirectory);
    if (!dir.existsSync()) {
      return const SongLibraryScanResult(songs: [], rootUnavailable: true);
    }
    final songs = dir
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => SongFile(path: f.path))
        .where((s) => s.isSupportedExtension)
        .toList(growable: false);
    return SongLibraryScanResult(songs: songs);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SongFileDeleter implementations', () {
    test('IoSongFileDeleter deletes inside library, blocks outside library, and delegates SAF', () async {
      final tempDir = await Directory.systemTemp.createTemp('bandmole_del_t');
      addTearDown(() => tempDir.delete(recursive: true));
      final songFile = File('${tempDir.path}${Platform.pathSeparator}one.chopro')
        ..writeAsStringSync('{title: One}\n[C]Hi');

      const deleter = io_del.IoSongFileDeleter();
      await deleter.deleteSong(
        rootDirectory: tempDir.path,
        file: SongFile(path: songFile.path),
      );
      expect(await songFile.exists(), isFalse);

      // Refuses deletion outside root directory.
      await expectLater(
        deleter.deleteSong(
          rootDirectory: tempDir.path,
          file: const SongFile(path: '/outside/evil.chopro'),
        ),
        throwsStateError,
      );

      // SAF delegation
      const safOk = io_del.IoSongFileDeleter(safLibrary: _FakeSafLibrary(true));
      await safOk.deleteSong(
        rootDirectory: 'content://tree/root',
        file: const SongFile(path: 'content://doc/1', displayPath: 'a.chopro'),
      );
      const safFail = io_del.IoSongFileDeleter(safLibrary: _FakeSafLibrary(false));
      await expectLater(
        safFail.deleteSong(
          rootDirectory: 'content://tree/root',
          file: const SongFile(path: 'content://doc/1', displayPath: 'a.chopro'),
        ),
        throwsStateError,
      );

      // WebSongFileDeleter
      final webStore = WebSongLibraryStore()
        ..mountDirectory(
          rootId: 'web://root',
          files: {'a.chopro': Uint8List.fromList([1, 2, 3])},
        );
      final webDeleter = web_del.WebSongFileDeleter(store: webStore);
      await webDeleter.deleteSong(
        rootDirectory: 'web://root',
        file: webStore.songFileFor('web://root', 'a.chopro'),
      );
      expect(webStore.containsFile('web://root', 'a.chopro'), isFalse);

      // StubSongFileDeleter & platform factory helpers
      const stubDeleter = stub_del.StubSongFileDeleter();
      await expectLater(
        stubDeleter.deleteSong(
          rootDirectory: '/lib',
          file: const SongFile(path: '/lib/a.chopro'),
        ),
        throwsUnsupportedError,
      );
      expect(io_del.createPlatformSongFileDeleter(), isA<SongFileDeleter>());
      expect(web_del.createPlatformSongFileDeleter(), isA<SongFileDeleter>());
      expect(stub_del.createPlatformSongFileDeleter(), isA<SongFileDeleter>());
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(songFileDeleterProvider), isA<SongFileDeleter>());
    });
  });

  testWidgets('MainView exports open song PDF and deletes song with confirmation leaving gig broken link', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final tempDir = await tester.runAsync(
      () => Directory.systemTemp.createTemp('bandmole_main_del'),
    );
    addTearDown(() => tester.runAsync(() => tempDir!.delete(recursive: true)));
    final songFile = File('${tempDir!.path}${Platform.pathSeparator}demo.chopro');
    await tester.runAsync(
      () => songFile.writeAsString('{title: Demo Song}\n[G]Hello world\n'),
    );

    SharedPreferences.setMockInitialValues({
      'song_root_directory': tempDir.path,
    });
    final gigRepo = _InMemoryGigRepo([
      Gig(
        id: 'g1',
        title: 'Club Gig',
        sets: const [
          SongSet(
            id: 's1',
            title: 'Set 1',
            songs: [GigSong(id: 'gs1', relativePath: 'demo.chopro')],
          ),
        ],
      ),
    ]);
    final pdfSaver = _RecordingPdfSaver();
    final deleter = _InstantSongFileDeleter();

    await tester.pumpWidget(
      buildTestApp(
        overrides: [
          gigRepositoryProvider.overrideWithValue(gigRepo),
          songLibraryScannerProvider.overrideWithValue(_InstantLibraryScanner()),
          songRepositoryProvider.overrideWithValue(_InstantSongRepository()),
          songFileDeleterProvider.overrideWithValue(deleter),
          pdfFileSaverProvider.overrideWithValue(pdfSaver),
        ],
        home: const MainView(),
      ),
    );
    await tester.pumpAndSettle();

    // Open song and export PDF from top toolbar (desktop, web download, cancel, error, and narrow menu)
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, find.text('demo.chopro'));
    await tester.tap(find.text('demo.chopro'));
    await tester.pumpAndSettle();
    await pumpUntilFound(
      tester,
      find.byKey(const ValueKey<String>('song_view_active')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('toolbar_export_pdf_button')),
    );
    await tester.pumpAndSettle();
    expect(pdfSaver.savedBytes, isNotNull);
    expect(pdfSaver.suggestedName, 'demo.pdf');

    // Web download SnackBar path
    pdfSaver.isWebDownload = true;
    await tester.tap(
      find.byKey(const ValueKey<String>('toolbar_export_pdf_button')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Downloaded demo.pdf.'), findsOneWidget);

    // Cancelled save returns cleanly
    pdfSaver.returnNull = true;
    await tester.tap(
      find.byKey(const ValueKey<String>('toolbar_export_pdf_button')),
    );
    await tester.pumpAndSettle();

    // Error SnackBar path via narrow overflow menu
    pdfSaver
      ..returnNull = false
      ..isWebDownload = false
      ..error = StateError('disk full');
    await tester.binding.setSurfaceSize(const Size(480, 800));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('main_toolbar_overflow_menu')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export song PDF'));
    await tester.pumpAndSettle();
    expect(find.textContaining('PDF export failed:'), findsOneWidget);

    await tester.binding.setSurfaceSize(const Size(1280, 800));
    await tester.pumpAndSettle();

    // Delete error surfaces SnackBar safely without removing file
    deleter.throwOnDelete = true;
    await tester.tap(
      find.byKey(ValueKey<String>('delete_song_btn_${songFile.path}')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('delete_song_confirm_button')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Unable to delete song:'), findsOneWidget);
    deleter.throwOnDelete = false;

    // Click Delete -> Cancel keeps file intact
    await tester.tap(
      find.byKey(ValueKey<String>('delete_song_btn_${songFile.path}')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('delete_song_confirm_dialog')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('delete_song_cancel_button')),
    );
    await tester.pumpAndSettle();
    expect(await tester.runAsync(() => songFile.exists()), isTrue);

    // Click Delete -> Confirm deletes file and leaves gig reference as broken link
    await tester.tap(
      find.byKey(ValueKey<String>('delete_song_btn_${songFile.path}')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('delete_song_confirm_button')),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(await tester.runAsync(() => songFile.exists()), isFalse);
    expect(find.text('demo.chopro'), findsNothing);

    // Switch to Gigs tab -> song reference remains visible as a broken link!
    await tester.tap(find.byKey(const ValueKey<String>('gigs_tab')));
    await tester.pumpAndSettle();
    expect(find.textContaining('demo.chopro'), findsWidgets);
    expect(find.byTooltip('Re-link Song'), findsOneWidget);
  });
}
