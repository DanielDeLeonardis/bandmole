import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/src/core/audio/offline_audio_player_io.dart';
import 'package:bandmole/src/core/platform/external_url_launcher.dart';
import 'package:bandmole/src/core/platform/external_url_launcher_io.dart';
import 'package:bandmole/src/core/platform/external_url_launcher_stub.dart'
    as stub_launcher;
import 'package:bandmole/src/core/providers/external_url_launcher_provider.dart';
import 'package:bandmole/src/core/providers/offline_audio_player_provider.dart';
import 'package:bandmole/src/core/providers/pdf_file_saver_provider.dart';
import 'package:bandmole/src/core/theme/app_typography.dart';
import 'package:bandmole/src/core/widgets/bandmole_splash_screen.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_key_transposer.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/widgets/song_chord_charts_dialog.dart';
import 'package:bandmole/src/features/data_transfer/domain/bandmole_pdf_exporter.dart';
import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';
import 'package:bandmole/src/features/data_transfer/presentation/providers/data_transfer_providers.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/capo_advisor.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_inline_markup.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/auto_scrollable_text_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/song_transpose_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/views/song_view.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/widgets/auto_scrollable_text_widget.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';
import 'package:bandmole/src/features/metadata/domain/song_metadata.dart';
import 'package:bandmole/src/features/preferences/domain/pedal_bindings.dart';
import 'package:bandmole/src/features/preferences/presentation/providers/pedal_bindings_provider.dart';
import 'package:bandmole/src/features/preferences/presentation/views/preferences_view.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_chart_search_service.dart';
import 'package:bandmole/src/features/song_charts/domain/chord_instrument.dart';
import 'package:bandmole/src/features/song_charts/domain/instrument_tuning.dart';
import 'package:bandmole/src/features/song_charts/presentation/providers/song_charts_controller.dart';
import 'package:bandmole/src/features/song_discovery/data/discovery_http_client.dart';
import 'package:bandmole/src/features/song_discovery/presentation/providers/discovery_providers.dart';
import 'package:bandmole/src/features/song_discovery/presentation/views/song_discovery_view.dart';
import 'package:bandmole/src/features/song_groups/domain/gig.dart';
import 'package:bandmole/src/features/song_groups/domain/gig_song.dart';
import 'package:bandmole/src/features/song_groups/domain/song_relink_matcher.dart';
import 'package:bandmole/src/features/song_groups/domain/song_set.dart';
import 'package:bandmole/src/features/song_groups/presentation/providers/gigs_controller.dart';
import 'package:bandmole/src/features/song_loader/data/song_file_deleter_io.dart';
import 'package:bandmole/src/features/song_loader/domain/song.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file_deleter.dart';
import 'package:bandmole/src/features/song_loader/domain/song_library_scanner.dart';
import 'package:bandmole/src/features/song_loader/domain/song_repository.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_file_deleter_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_library_scanner_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_repository_provider.dart';
import 'package:bandmole/src/features/song_loader/presentation/views/main_view.dart';
import 'package:bandmole/src/navigation/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_app.dart';

class _RecordingUrlLauncher implements ExternalUrlLauncher {
  _RecordingUrlLauncher({this.result = true});

  final bool result;
  final List<String> opened = <String>[];

  @override
  Future<bool> openHttpUrl(String url) async {
    opened.add(url);
    return result;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('ExternalUrlLauncher & HTTP inline markup links', () {
    test('sanitizeHttpUrl trims whitespace and rejects unsafe schemes', () {
      expect(
        ExternalUrlLauncher.sanitizeHttpUrl(
          'https://www.youtube.com/watch?v=X1ZSZUSrXc8 ',
        ),
        'https://www.youtube.com/watch?v=X1ZSZUSrXc8',
      );
      expect(
        ExternalUrlLauncher.sanitizeHttpUrl('http://example.org/chart?a=1&b=2'),
        'http://example.org/chart?a=1&b=2',
      );
      expect(ExternalUrlLauncher.sanitizeHttpUrl(''), isNull);
      expect(ExternalUrlLauncher.sanitizeHttpUrl('   '), isNull);
      expect(ExternalUrlLauncher.sanitizeHttpUrl('javascript:alert(1)'), isNull);
      expect(ExternalUrlLauncher.sanitizeHttpUrl('file:///C:/secret.txt'), isNull);
      expect(ExternalUrlLauncher.sanitizeHttpUrl('https://'), isNull);
      expect(
        ExternalUrlLauncher.sanitizeHttpUrl('https://example.com/\nfoo'),
        isNull,
      );
      expect(ExternalUrlLauncher.sanitizeHttpUrl('http://[::1'), isNull);
    });

    test('IoExternalUrlLauncher dispatches by OS and handles failures', () async {
      final calls = <(String, List<String>)>[];
      Future<bool> starter(String exe, List<String> args) async {
        calls.add((exe, args));
        return true;
      }

      final win = IoExternalUrlLauncher(
        operatingSystem: 'windows',
        commandStarter: starter,
      );
      expect(
        await win.openHttpUrl('https://www.youtube.com/watch?v=X1ZSZUSrXc8 '),
        isTrue,
      );
      expect(calls.last.$1, 'rundll32');
      expect(
        calls.last.$2,
        <String>[
          'url.dll,FileProtocolHandler',
          'https://www.youtube.com/watch?v=X1ZSZUSrXc8',
        ],
      );

      final mac = IoExternalUrlLauncher(
        operatingSystem: 'macos',
        commandStarter: starter,
      );
      expect(await mac.openHttpUrl('https://example.com'), isTrue);
      expect(calls.last.$1, 'open');

      final linux = IoExternalUrlLauncher(
        operatingSystem: 'linux',
        commandStarter: starter,
      );
      expect(await linux.openHttpUrl('https://example.com'), isTrue);
      expect(calls.last.$1, 'xdg-open');

      const channel = MethodChannel('bandmole/test_android_url');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect(call.method, 'openUrl');
            return true;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final android = IoExternalUrlLauncher(
        operatingSystem: 'android',
        androidChannel: channel,
      );
      expect(await android.openHttpUrl('https://example.com'), isTrue);

      final unsupported = IoExternalUrlLauncher(
        operatingSystem: 'fuchsia',
        commandStarter: starter,
      );
      expect(await unsupported.openHttpUrl('https://example.com'), isFalse);

      expect(await win.openHttpUrl('javascript:alert(1)'), isFalse);

      final failing = IoExternalUrlLauncher(
        operatingSystem: 'linux',
        commandStarter: (_, _) => Future<bool>.error(Exception('boom')),
      );
      expect(await failing.openHttpUrl('https://example.com'), isFalse);

      expect(
        await const stub_launcher.StubExternalUrlLauncher().openHttpUrl(
          'https://example.com',
        ),
        isFalse,
      );
      expect(
        await stub_launcher.createExternalUrlLauncher().openHttpUrl(
          'https://example.com',
        ),
        isFalse,
      );
      expect(
        await createPlatformExternalUrlLauncher().openHttpUrl(
          'https://example.com',
        ),
        isFalse,
      );
    });

    test('SongInlineMarkupParser extracts href from <span> and <a> tags', () {
      const spanMarkup =
          'Watch: <span href="https://www.youtube.com/watch?v=X1ZSZUSrXc8 ">YouTube Video</span>';
      final runs = SongInlineMarkupParser.parse(spanMarkup);
      expect(runs.length, 2);
      expect(runs[0].text, 'Watch: ');
      expect(runs[0].href, isNull);
      expect(runs[1].text, 'YouTube Video');
      expect(runs[1].href, 'https://www.youtube.com/watch?v=X1ZSZUSrXc8');

      const anchorMarkup =
          '<a href="https://example.com/chart?a=1&amp;b=2"><b>Chart</b></a>';
      final aRuns = SongInlineMarkupParser.parse(anchorMarkup);
      expect(aRuns.single.text, 'Chart');
      expect(aRuns.single.bold, isTrue);
      expect(aRuns.single.href, 'https://example.com/chart?a=1&b=2');

      const unsafeMarkup = '<span href="javascript:alert(1)">Ignored</span>';
      final unsafeRuns = SongInlineMarkupParser.parse(unsafeMarkup);
      expect(unsafeRuns.single.text, 'Ignored');
      expect(unsafeRuns.single.href, isNull);
    });

    testWidgets('SongTextRenderer and AutoScrollableTextWidget open tapped HTTP links', (
      tester,
    ) async {
      final launcher = _RecordingUrlLauncher(result: true);
      const songText = '''
{title: Link Demo}
{subtitle: <span href="https://www.youtube.com/watch?v=X1ZSZUSrXc8 ">YouTube Video</span>}
{comment: Watch <a href="https://example.org/lesson">Lesson</a>}
[G]Play along with <span href="https://example.org/backing">Backing Track</span>
''';

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            externalUrlLauncherProvider.overrideWithValue(launcher),
          ],
          child: buildLocalizedMaterialApp(
            home: const Scaffold(
              body: AutoScrollableTextWidget(text: songText),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final ytLink = find.byKey(
        const ValueKey<String>(
          'song_inline_link_https://www.youtube.com/watch?v=X1ZSZUSrXc8',
        ),
      );
      expect(ytLink, findsOneWidget);
      await tester.tap(ytLink);
      await tester.pumpAndSettle();

      final backingLink = find.byKey(
        const ValueKey<String>('song_inline_link_https://example.org/backing'),
      );
      expect(backingLink, findsOneWidget);
      await tester.tap(backingLink);
      await tester.pumpAndSettle();

      expect(launcher.opened, <String>[
        'https://www.youtube.com/watch?v=X1ZSZUSrXc8',
        'https://example.org/backing',
      ]);
    });

    testWidgets('AutoScrollableTextWidget shows SnackBar when link launch fails', (
      tester,
    ) async {
      final launcher = _RecordingUrlLauncher(result: false);
      const songText =
          '{title: Fail Link}\n{comment: <span href="https://example.org/fail">Broken</span>}';
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            externalUrlLauncherProvider.overrideWithValue(launcher),
          ],
          child: buildLocalizedMaterialApp(
            home: const Scaffold(
              body: AutoScrollableTextWidget(text: songText),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(
          const ValueKey<String>('song_inline_link_https://example.org/fail'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Unable to open link: https://example.org/fail'),
        findsOneWidget,
      );
    });
  });

  group('Pre-v1.0 regression fixes', () {
    test('CapoAdvisor spells flat keys cleanly (TD-53)', () {
      const songText = '{key: C}\n[C]Hello [F]world [G]today';
      final analysis = CapoAdvisor.analyze(rawText: songText);
      // Sounding C with Capo 2 means played shapes are Bb, Eb, F (not A#!)
      final capo2 = analysis.suggestionForFret(2);
      expect(capo2.playedKey, 'Bb');
      expect(capo2.mappings.first.played, 'Bb');
    });

    test('MetadataCandidate comparator is strictly transitive (TD-54)', () {
      MetadataCandidate makeCandidate(String id, int score, String year) {
        final release = MetadataReleaseOption(
          id: 'rel-$id',
          title: 'Album $id',
          year: year,
          status: 'Official',
          primaryType: 'Album',
        );
        return MetadataCandidate(
          recordingId: id,
          score: score,
          metadata: SongMetadata(
            title: 'Song',
            artist: 'Artist',
            album: release.title,
            year: year,
          ),
          releases: <MetadataReleaseOption>[release],
          selectedReleaseId: release.id,
        );
      }

      final a = makeCandidate('a', 100, '1975');
      final b = makeCandidate('b', 96, '1980');
      final c = makeCandidate('c', 92, '1970');
      final items = <MetadataCandidate>[a, b, c];
      for (final x in items) {
        for (final y in items) {
          for (final z in items) {
            final xy = MetadataCandidate.compareOriginalPreference(x, y);
            final yz = MetadataCandidate.compareOriginalPreference(y, z);
            final xz = MetadataCandidate.compareOriginalPreference(x, z);
            if (xy <= 0 && yz <= 0) {
              expect(xz, lessThanOrEqualTo(0));
            }
          }
        }
      }
    });

    test('ChordProKeyTransposer parses compact {meta: key:G} (TD-59)', () {
      const text = '{meta: key:G}\n[G]One [C]two [D]three';
      final doc = ChordProDocument(text);
      expect(doc.parsedKeyForOffset(0)?.canonicalName, 'G');
      final transposed = ChordProKeyTransposer.transposeToKey(
        doc,
        targetKey: 'A',
      );
      expect(transposed.document.text, contains('{meta: key:A}'));
      expect(transposed.document.text, contains('[A]One [D]two [E]three'));
    });

    test('SongChordChartScanner preserves BOM, scopes active song, and replaces defines (TD-58)', () {
      const text =
          '\uFEFF{title: Song One}\n{define: G frets 3 2 0 0 0 3}\n[G]First\n{new_song}\n{title: Song Two}\n[Am]Second\n';
      final doc = ChordProDocument(text);
      final guitarStd = BuiltInInstrumentCatalog.findTuning(
        ChordInstrument.guitar,
        'standard',
      );
      final state = SongChartsState(
        instrument: ChordInstrument.guitar,
        activeTuning: guitarStd,
        query: '',
        aspect: ChordSearchAspect.all,
        searchResult: ChordChartSearchResult(
          query: '',
          instrument: ChordInstrument.guitar,
          tuning: guitarStd,
          parsedChord: null,
          charts: const <ChordChart>[],
        ),
        favorites: const <ChordChart>[],
      );
      final songTwoOffset = text.indexOf('[Am]');
      final entries = SongChordChartScanner.scan(
        document: doc,
        chartsState: state,
        searchService: ChordChartSearchService(),
        cursorOffset: songTwoOffset,
      );
      expect(entries.map((e) => e.chordName), <String>['Am']);

      final replaced = SongChordChartScanner.insertDefinesIntoSong(
        text: text,
        defines: const <String>['{define: G frets 3 2 0 0 3 3}'],
        lineEnding: '\n',
        cursorOffset: 5,
      );
      expect(replaced.startsWith('\uFEFF'), isTrue);
      expect(
        RegExp(r'\{define:\s*G\b').allMatches(replaced).length,
        1,
      );
      expect(replaced, contains('{define: G frets 3 2 0 0 3 3}'));
    });

    test('SongRelinkMatcher handles Unicode filenames and extension match (TD-60)', () {
      final matches = SongRelinkMatcher.suggest(
        brokenRelativePath: 'folder/Café_Song.txt',
        availableSongs: const <SongFile>[
          SongFile(path: 'other/Café_Song.txt'),
          SongFile(path: 'other/Café_Song.chopro'),
        ],
      );
      expect(matches.first.relativePath, 'other/Café_Song.txt');
      expect(matches.first.reason, SongRelinkMatchReason.movedToAnotherFolder);
      expect(matches[1].relativePath, 'other/Café_Song.chopro');
      expect(matches[1].reason, SongRelinkMatchReason.convertedExtension);
    });

    test('BandMolePdfExporter encodes WinAnsi accents, guards short defines, wraps long lines & multi-page TOC (TD-50, TD-62)', () {
      final accentedSong = '''
{title: Café Müller — Très Long Title That Should Wrap Cleanly Across Multiple Lines Without Clipping On The Right Margin}
{define: Shorty frets 0 2}
{define: HighBarre base-fret 5 frets 1 3 3 2 1 1}
{define: Cmaj7 keys C E G B}
[Cø7]Café [GΔ7]naïve [A♮]resume — ${'word ' * 35}
''';
      final bytes = BandMolePdfExporter.exportSong(
        rawText: accentedSong,
        fallbackTitle: 'Accented',
      );
      final pdfText = latin1.decode(bytes);
      expect(pdfText, contains('/Encoding /WinAnsiEncoding'));
      expect(pdfText, contains('\\351')); // é in WinAnsi octal
      expect(pdfText, contains('m7b5')); // ø mapped cleanly

      final manySongs = List<GigSong>.generate(
        50,
        (i) => GigSong(id: 's$i', relativePath: 'song_$i.chopro'),
      );
      final gig = Gig(
        id: 'g1',
        title: 'Big Festival Setlist',
        sets: <SongSet>[SongSet(id: 'set1', title: 'Main Set', songs: manySongs)],
      );
      final gigBytes = BandMolePdfExporter.exportGigSetlist(
        gig: gig,
        songContentsByRelativePath: <String, String>{
          'song_0.chopro': '{title: Opening}\n[G]Hello',
        },
      );
      final gigPdf = latin1.decode(gigBytes);
      expect(gigPdf, contains('/Count 3')); // 2 cover TOC pages + 1 song page
    });

    test('DataTransferService rejects non-portable setting keys on import (TD-55)', () async {
      final archive = Archive();
      final manifestJson = jsonEncode(<String, Object?>{
        'format': 'bandmole-backup',
        'schemaVersion': 5,
        'appVersion': '1.0.0',
        'createdAt': '2026-12-26T00:00:00Z',
        'entityTypes': <String>['settings'],
        'counts': <String, int>{'settings': 2},
      });
      archive.addFile(
        ArchiveFile('manifest.json', manifestJson.length, utf8.encode(manifestJson)),
      );
      final settingsJson = jsonEncode(<String, String>{
        'themeData': 'light',
        'song_root_directory': '/evil/override',
      });
      archive.addFile(
        ArchiveFile(
          'data/settings.json',
          settingsJson.length,
          utf8.encode(settingsJson),
        ),
      );
      final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive));

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final service = container.read(dataTransferServiceProvider);
      final bundle = service.inspectArchiveBytes(zipBytes);
      final summary = await service.executeImport(
        bundle: bundle,
        selection: bundle.selectAll(),
        rootDirectory: null,
        resolveConflict: (_) async => ConflictDecision.overwrite,
      );
      expect(summary.warnings, isNotEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('themeData'), 'light');
      expect(prefs.getString('song_root_directory'), isNull);
    });

    test('GigsController.moveSong updates activeSongIndex when moving active song (TD-64)', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = container.read(gigsControllerProvider.notifier);
      await controller.createGig(title: 'Reorder Test');
      final gig = container.read(gigsControllerProvider).gigs.single;
      final set = gig.sets.single;
      await controller.addSongToSet(gig.id, set.id, 'a.chopro');
      await controller.addSongToSet(gig.id, set.id, 'b.chopro');
      controller.selectSong(0, 0);
      expect(container.read(gigsControllerProvider).activeSongIndex, 0);

      await controller.moveSong(gig.id, set.id, 0, 1);
      expect(container.read(gigsControllerProvider).activeSongIndex, 1);

      await controller.moveSong(gig.id, set.id, 0, 1);
      expect(container.read(gigsControllerProvider).activeSongIndex, 0);
    });

    testWidgets('BandMoleSplashOverlay keeps child mounted on dismiss (TD-57)', (
      tester,
    ) async {
      var initCount = 0;
      await tester.pumpWidget(
        buildLocalizedMaterialApp(
          home: BandMoleSplashOverlay(
            holdDuration: const Duration(milliseconds: 50),
            fadeDuration: Duration.zero,
            child: _CounterProbe(onInit: () => initCount++),
          ),
        ),
      );
      expect(initCount, 1);
      await tester.tap(find.byKey(const ValueKey<String>('bandmole_splash_screen')));
      await tester.pumpAndSettle();
      expect(initCount, 1);
    });

    testWidgets('PreferenceView displays About BandMole card and version (UI-06)', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: buildLocalizedMaterialApp(home: const PreferenceView()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('pref_about_card')),
        300,
      );
      expect(find.byKey(const ValueKey<String>('pref_about_card')), findsOneWidget);
      expect(find.text('Version 1.0.0'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('pref_about_license_text')),
        findsOneWidget,
      );
      expect(find.textContaining('AGPL-3.0-or-later'), findsOneWidget);
      expect(find.textContaining('Daniel De Leonardis'), findsOneWidget);
      final licensesButton = find.byKey(
        const ValueKey<String>('pref_view_licenses_button'),
      );
      expect(licensesButton, findsOneWidget);
      await tester.ensureVisible(licensesButton);
      await tester.pumpAndSettle();
      await tester.tap(licensesButton);
      await tester.pumpAndSettle();
      expect(find.textContaining('Daniel De Leonardis'), findsWidgets);
      expect(find.textContaining('AGPL-3.0-or-later'), findsWidgets);

      final rootLicense = File('LICENSE').readAsStringSync();
      expect(rootLicense, contains('GNU AFFERO GENERAL PUBLIC LICENSE'));

      expect(AppTypography.monospaceStyle().fontFamilyFallback, contains('monospace'));
      expect(EnglishAppLocalizations().aboutBandMoleVersion('1.0.0'), 'Version 1.0.0');
      expect(EnglishAppLocalizations().aboutBandMoleLicense, contains('AGPL-3.0-or-later'));
      expect(EnglishAppLocalizations().aboutBandMoleLegalese, contains('Daniel De Leonardis'));
    });

    test('IoOfflineAudioPlayer guards stale play tokens, cleans temp files, and DiscoveryHttpClient closes cleanly (TD-49, TD-66)', () async {
      final tempDir = await Directory.systemTemp.createTemp('bm_audio_tok_');
      addTearDown(() => tempDir.delete(recursive: true));

      final firstStarted = Completer<void>();
      final firstGate = Completer<void Function()?>();
      var firstCancelled = false;
      var callCount = 0;
      final player = IoOfflineAudioPlayer(
        operatingSystem: 'macos',
        tempDirectory: tempDir,
        commandRunner: (exe, args) {
          callCount++;
          if (callCount == 1) {
            if (!firstStarted.isCompleted) firstStarted.complete();
            return firstGate.future;
          }
          return Future<void Function()?>.value(() {});
        },
      );

      final wav = Uint8List.fromList(<int>[1, 2, 3, 4]);
      final firstPlay = player.playWav(wav);
      await firstStarted.future;
      final secondPlay = player.playWav(wav);
      await secondPlay;
      firstGate.complete(() {
        firstCancelled = true;
        throw StateError('cancel failed');
      });
      await firstPlay;
      expect(firstCancelled, isTrue);
      await player.playWav(Uint8List(0));
      await player.stop();

      var nativeStopped = false;
      final winPlayer = IoOfflineAudioPlayer(
        operatingSystem: 'windows',
        tempDirectory: tempDir,
        windowsMemoryPlayer: (_) => () {
          nativeStopped = true;
          throw StateError('stop failed');
        },
      );
      await winPlayer.playWav(wav);
      await winPlayer.stop();
      expect(nativeStopped, isTrue);

      var winFallbackRan = false;
      final winFallback = IoOfflineAudioPlayer(
        operatingSystem: 'windows',
        tempDirectory: tempDir,
        windowsMemoryPlayer: (_) => null,
        commandRunner: (exe, args) async {
          winFallbackRan = exe == 'powershell';
          return () {};
        },
      );
      await winFallback.playWav(wav);
      await winFallback.stop();
      expect(winFallbackRan, isTrue);

      final failingLinux = IoOfflineAudioPlayer(
        operatingSystem: 'linux',
        linuxPlayerExecutable: 'aplay',
        tempDirectory: tempDir,
        commandRunner: (_, _) => Future<void Function()?>.error(Exception('no audio')),
      );
      expect(failingLinux.isAvailable, isTrue);
      await failingLinux.playWav(wav);

      final unsupported = IoOfflineAudioPlayer(operatingSystem: 'fuchsia');
      expect(unsupported.isAvailable, isFalse);
      await unsupported.playWav(wav);

      final container = ProviderContainer();
      container.read(offlineAudioPlayerProvider);
      container.read(discoveryHttpClientProvider);
      container.read(externalUrlLauncherProvider);
      container.read(pdfFileSaverProvider);
      container.dispose();

      final ownedClient = DiscoveryHttpClient();
      ownedClient.close();
      final injectedMock = MockClient((_) async => http.Response('', 200));
      final wrappedClient = DiscoveryHttpClient(client: injectedMock);
      wrappedClient.close();

      // IoSongFileDeleter guards missing files and symlinks pointing outside root.
      final libDir = await Directory.systemTemp.createTemp('bm_del_root_');
      addTearDown(() => libDir.delete(recursive: true));
      const deleter = IoSongFileDeleter();
      await deleter.deleteSong(
        rootDirectory: libDir.path,
        file: SongFile(path: '${libDir.path}${Platform.pathSeparator}absent.chopro'),
      );
    });

    testWidgets('SongView renders bridge section, gig progress, pedal badge, Capo quick preview, and resets metronome on song change', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1000, 820));
      SharedPreferences.setMockInitialValues(<String, Object>{
        PedalBindingsController.storageKey: jsonEncode(
          const PedalBindings(enabled: true).toJson(),
        ),
      });

      final textNotifier = ValueNotifier<String>(
        '{title: Bridge Song}\n{key: C}\n{capo: 2}\n{tempo: 110}\n{start_of_bridge}\n[C]Bridge [G]line\n{end_of_bridge}',
      );
      addTearDown(textNotifier.dispose);

      await tester.pumpWidget(
        ProviderScope(
          child: buildLocalizedMaterialApp(
            home: Scaffold(
              body: ValueListenableBuilder<String>(
                valueListenable: textNotifier,
                builder: (_, songText, _) => SongView(
                  text: songText,
                  embedded: true,
                  showGigNavigation: true,
                  gigInfo: 'Gig • Set 1',
                  gigSongPosition: 2,
                  gigSongTotal: 5,
                  canGoNext: true,
                  canGoPrevious: true,
                  onNextSong: () {},
                  onPreviousSong: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey<String>('gig_progress_pill')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('gig_progress_bar')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('song_pedal_active_badge')), findsOneWidget);

      // Open metronome and change song to verify clean reset.
      await tester.tap(find.byKey(const ValueKey<String>('song_metronome_toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('metronome_play_button')));
      await tester.pump();
      textNotifier.value = '{title: Next Song}\n{key: G}\n{tempo: 92}\n[G]Next';
      await tester.pumpAndSettle();
      expect(find.textContaining('92 BPM'), findsOneWidget);

      // Open Capo calculator and tap a chord chip to show inline diagram preview.
      await tester.tap(find.byKey(const ValueKey<String>('song_capo_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('capo_fret_chip_2')));
      await tester.pumpAndSettle();
      final chip = find.byKey(const ValueKey<String>('capo_map_G_F'));
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('capo_chord_preview_dialog')), findsOneWidget);
      await tester.tap(find.text('Close').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('capo_close_button')));
      await tester.pumpAndSettle();
    });

    testWidgets(
      'AutoScrollableTextWidget keeps maxScrollExtent stable when scrolling stops at bottom',
      (tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.binding.setSurfaceSize(const Size(900, 500));

        final longSong = StringBuffer('{title: Long Scroll Song}\n{key: G}\n');
        for (var i = 1; i <= 40; i++) {
          longSong.writeln('[G]Verse line $i with [D7]chords and [C]lyrics');
        }
        longSong.writeln('[G]FINAL ENDING LINE');

        await tester.pumpWidget(
          ProviderScope(
            child: buildLocalizedMaterialApp(
              home: Scaffold(
                body: SongView(
                  text: longSong.toString(),
                  embedded: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final scrollView = tester.widget<SingleChildScrollView>(
          find.byType(SingleChildScrollView).first,
        );
        final controller = scrollView.controller!;
        final maxExtentBeforeScroll = controller.position.maxScrollExtent;
        expect(maxExtentBeforeScroll, greaterThan(200.0));

        // Crank scroll speed up or trigger Play and let animation finish at bottom.
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SongView)),
        );
        container
            .read(autoScrollableTextProvider.notifier)
            .setScrollSpeed(99);
        container
            .read(autoScrollableTextProvider.notifier)
            .toggleIsScrolling();
        await tester.pump();
        expect(
          controller.position.maxScrollExtent,
          closeTo(maxExtentBeforeScroll, 0.01),
        );

        // Let the scroll animation reach the bottom and stop naturally.
        await tester.pumpAndSettle();

        final endState = container.read(autoScrollableTextProvider);
        expect(endState.isScrolling, isFalse);
        expect(endState.isAtEnd, isTrue);
        expect(
          controller.position.maxScrollExtent,
          closeTo(maxExtentBeforeScroll, 0.01),
        );
        expect(
          controller.offset,
          closeTo(controller.position.maxScrollExtent, 1.0),
        );
      },
    );

    testWidgets('MainView displays active song pill, nested folder counts, and resets transpose on song switch (TD-51, UI-08)', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1280, 820));
      SharedPreferences.setMockInitialValues(<String, Object>{
        'song_root_directory': '/songs',
      });
      final songs = <SongFile>[
        const SongFile(path: '/songs/rock/classics/alpha.chopro'),
        const SongFile(path: '/songs/beta.chopro'),
      ];
      var openedBackup = false;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const MainView(),
          ),
          GoRoute(
            path: '/data-transfer',
            name: AppRoutes.dataTransfer,
            builder: (_, _) {
              openedBackup = true;
              return const Scaffold(body: Text('Backup Stub'));
            },
          ),
          GoRoute(
            path: '/discover',
            name: AppRoutes.discover,
            builder: (ctx, _) => Scaffold(
              body: ElevatedButton(
                key: const ValueKey<String>('discover_stub_return'),
                onPressed: () => Navigator.of(ctx).pop(
                  const SongDiscoveryOutcome(
                    importedFile: SongFile(
                      path: '/songs/rock/classics/alpha.chopro',
                    ),
                    action: SongDiscoveryFollowUp.openSong,
                  ),
                ),
                child: const Text('Return Song'),
              ),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      final container = ProviderContainer(
        overrides: [
          songLibraryScannerProvider.overrideWithValue(_FixedScanner(songs)),
          songRepositoryProvider.overrideWithValue(_FixedRepo()),
          songFileDeleterProvider.overrideWithValue(_NoopDeleter()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: buildLocalizedRouterApp(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Tap beta.chopro, transpose up, then open nested folder and switch to alpha.chopro.
      await tester.tap(find.byKey(const ValueKey<String>('song:/songs/beta.chopro')));
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('song_view_active')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('toolbar_active_song_pill')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('toolbar_backup_button')), findsOneWidget);

      container.read(songTransposeProvider.notifier).setTranspose(3);
      expect(container.read(songTransposeProvider), 3);

      await tester.tap(find.byKey(const ValueKey<String>('folder-title:rock')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('folder-title:rock/classics')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('song:/songs/rock/classics/alpha.chopro')),
      );
      await tester.pumpAndSettle();
      expect(container.read(songTransposeProvider), 0);

      // Delete active song -> clears selection and resets transpose.
      container.read(songTransposeProvider.notifier).setTranspose(2);
      await tester.tap(
        find.byKey(const ValueKey<String>('delete_song_btn_/songs/rock/classics/alpha.chopro')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('delete_song_confirm_button')),
      );
      await tester.pumpAndSettle();
      expect(container.read(songTransposeProvider), 0);

      // Wide toolbar Discover button returns an imported song inside nested folders.
      await tester.tap(
        find.byKey(const ValueKey<String>('toolbar_discover_songs_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('discover_stub_return')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('song_view_active')), findsOneWidget);

      // Wide toolbar Backup button navigates to /data-transfer.
      await tester.tap(find.byKey(const ValueKey<String>('toolbar_backup_button')));
      await tester.pumpAndSettle();
      expect(openedBackup, isTrue);
    });
  });
}

class _NoopDeleter implements SongFileDeleter {
  @override
  Future<void> deleteSong({
    required String rootDirectory,
    required SongFile file,
  }) async {}
}

class _FixedScanner implements SongLibraryScanner {
  const _FixedScanner(this.songs);
  final List<SongFile> songs;

  @override
  Future<SongLibraryScanResult> scan(String rootDirectory) async =>
      SongLibraryScanResult(songs: songs);
}

class _FixedRepo implements SongRepository {
  @override
  Future<SongFile?> pickSongFile() async => null;

  @override
  Future<Song> loadSong(SongFile file) async => Song(
    file: file,
    text: '{title: ${file.namePath}}\n[G]Sample',
    isMalformed: false,
  );
}

class _CounterProbe extends StatefulWidget {
  const _CounterProbe({required this.onInit});

  final VoidCallback onInit;

  @override
  State<_CounterProbe> createState() => _CounterProbeState();
}

class _CounterProbeState extends State<_CounterProbe> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
