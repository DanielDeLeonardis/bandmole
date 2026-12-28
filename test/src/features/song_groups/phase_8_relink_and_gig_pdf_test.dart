import 'dart:typed_data';

import 'package:bandmole/src/core/data/pdf_file_saver.dart';
import 'package:bandmole/src/core/providers/pdf_file_saver_provider.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_repository.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_relink_matcher.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
import 'package:bandmole/src/features/song_groups/presentation/providers/gig_repository_provider.dart';
import 'package:bandmole/src/features/song_groups/presentation/views/gigs_panel_view.dart';
import 'package:bandmole/src/features/song_groups/presentation/widgets/song_relink_dialog.dart';
import 'package:bandmole/src/features/song_loader/domain/song.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_repository.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_repository_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

class _FakeSongRepo implements SongRepository {
  _FakeSongRepo(this.contents);
  final Map<String, String> contents;

  @override
  Future<Song> loadSong(SongFile file) async =>
      Song(file: file, text: contents[file.path], isMalformed: false);

  @override
  Future<SongFile?> pickSongFile() async => null;
}

class _FakePdfSaver implements PdfFileSaver {
  _FakePdfSaver({this.error});
  final Object? error;
  Uint8List? savedBytes;
  String? suggestedName;

  @override
  Future<PdfSaveResult?> savePdf({
    required Uint8List bytes,
    required String suggestedFileName,
    required String dialogTitle,
  }) async {
    if (error != null) throw error!;
    savedBytes = bytes;
    suggestedName = suggestedFileName;
    return PdfSaveResult(
      fileName: suggestedFileName,
      savedPath: '/tmp/$suggestedFileName',
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SongRelinkMatcher', () {
    const songs = [
      SongFile(path: '/lib/classics/yesterday.chopro', displayPath: 'classics/yesterday.chopro'),
      SongFile(path: '/lib/rock/blackbird.chopro', displayPath: 'rock/blackbird.chopro'),
      SongFile(path: '/lib/02 - Blackbird Acoustic.chopro', displayPath: '02 - Blackbird Acoustic.chopro'),
      SongFile(path: '/lib/unrelated.txt', displayPath: 'unrelated.txt'),
    ];

    test('ranks moved files, converted extensions, and similar filenames cleanly', () {
      final moved = SongRelinkMatcher.suggest(
        brokenRelativePath: 'old/yesterday.chopro',
        availableSongs: songs,
        rootDirectory: '/lib',
      );
      expect(moved, hasLength(1));
      expect(moved.first.relativePath, 'classics/yesterday.chopro');
      expect(moved.first.reason, SongRelinkMatchReason.movedToAnotherFolder);
      expect(moved.first.score, 96);
      expect(
        SongRelinkMatcher.singleHighConfidenceMatch(moved)?.relativePath,
        'classics/yesterday.chopro',
      );

      final converted = SongRelinkMatcher.suggest(
        brokenRelativePath: 'blackbird.txt',
        availableSongs: songs,
        rootDirectory: '/lib',
      );
      expect(converted.first.relativePath, 'rock/blackbird.chopro');
      expect(converted.first.reason, SongRelinkMatchReason.convertedExtension);
      expect(converted.first.score, 92);
      expect(converted[1].reason, SongRelinkMatchReason.similarFilename);

      // Ambiguous tie returns null from singleHighConfidenceMatch
      final tied = SongRelinkMatcher.suggest(
        brokenRelativePath: 'dup.chopro',
        availableSongs: const [
          SongFile(path: '/lib/a/dup.chopro', displayPath: 'a/dup.chopro'),
          SongFile(path: '/lib/b/dup.chopro', displayPath: 'b/dup.chopro'),
        ],
        rootDirectory: '/lib',
      );
      expect(tied, hasLength(2));
      expect(SongRelinkMatcher.singleHighConfidenceMatch(tied), isNull);

      expect(
        SongRelinkMatcher.suggest(brokenRelativePath: '', availableSongs: songs),
        isEmpty,
      );
    });
  });

  testWidgets('SongRelinkDialog shows suggested matches and pre-fills unambiguous match for confirmation', (
    tester,
  ) async {
    String? chosen;
    await tester.pumpWidget(
      buildTestApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                chosen = await showDialog<String>(
                  context: context,
                  builder: (_) => const SongRelinkDialog(
                    song: GigSong(id: 'g1', relativePath: 'old/yesterday.chopro'),
                    rootDirectory: '/lib',
                    availableSongs: [
                      SongFile(
                        path: '/lib/classics/yesterday.chopro',
                        displayPath: 'classics/yesterday.chopro',
                      ),
                      SongFile(
                        path: '/lib/other.txt',
                        displayPath: 'other.txt',
                      ),
                    ],
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('relink_suggested_heading')),
      findsOneWidget,
    );
    expect(find.text('96% match'), findsOneWidget);
    expect(find.text('Same filename in another folder'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('relink_suggestion_0')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(chosen, 'classics/yesterday.chopro');
  });

  testWidgets('GigsPanelView exports gig setlist PDF and handles empty-gig notice and saver errors', (
    tester,
  ) async {
    const songFile = SongFile(
      path: '/lib/opener.chopro',
      displayPath: 'opener.chopro',
    );
    final gig = Gig(
      id: 'gig-pdf',
      title: 'Saturday Show',
      sets: const [
        SongSet(
          id: 'set-1',
          title: 'Set 1',
          songs: [GigSong(id: 's1', relativePath: 'opener.chopro')],
        ),
      ],
    );

    final saver = _FakePdfSaver();
    await tester.pumpWidget(
      buildTestApp(
        overrides: [
          gigRepositoryProvider.overrideWithValue(_InMemoryGigRepo([gig])),
          songRepositoryProvider.overrideWithValue(
            _FakeSongRepo(const {'/lib/opener.chopro': '{title: Opener}\n[G]Hi'}),
          ),
          pdfFileSaverProvider.overrideWithValue(saver),
        ],
        home: const Scaffold(
          body: GigsPanelView(
            rootDirectory: '/lib',
            librarySongs: [songFile],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('gig_export_pdf_button')),
    );
    await tester.pumpAndSettle();
    expect(saver.savedBytes, isNotNull);
    expect(saver.suggestedName, 'Saturday_Show.pdf');
    expect(find.textContaining('Exported PDF to'), findsOneWidget);

    // Empty library songs shows empty-setlist warning
    await tester.pumpWidget(
      buildTestApp(
        overrides: [
          gigRepositoryProvider.overrideWithValue(_InMemoryGigRepo([gig])),
          songRepositoryProvider.overrideWithValue(_FakeSongRepo(const {})),
          pdfFileSaverProvider.overrideWithValue(_FakePdfSaver(error: StateError('disk full'))),
        ],
        home: const Scaffold(
          body: GigsPanelView(
            rootDirectory: '/lib',
            librarySongs: [],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('gig_export_pdf_button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Add at least one available song before exporting a setlist PDF.'),
      findsOneWidget,
    );
  });
}
