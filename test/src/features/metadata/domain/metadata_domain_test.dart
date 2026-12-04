import 'package:bandmole/src/features/metadata/domain/chordpro_metadata_merger.dart';
import 'package:bandmole/src/features/metadata/domain/filename_metadata_parser.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_cache_repository.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_lookup_models.dart';
import 'package:bandmole/src/features/metadata/domain/metadata_preferences.dart';
import 'package:bandmole/src/features/metadata/domain/song_metadata.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SongMetadata', () {
    test('formats durations, parses multi-values, and serializes JSON', () {
      expect(SongMetadata.formatDurationMs(null), isNull);
      expect(SongMetadata.formatDurationMs(0), isNull);
      expect(SongMetadata.formatDurationMs(215000), '3:35');
      expect(SongMetadata.formatDurationMs(3661000), '1:01:01');

      expect(
        SongMetadata.parseMultiValueInput('John Lennon, Paul McCartney\njohn lennon; George'),
        ['John Lennon', 'Paul McCartney', 'George'],
      );
      expect(SongMetadata.parseMultiValueInput('   '), isEmpty);

      const original = SongMetadata(
        title: 'Yesterday',
        artist: 'The Beatles',
        album: 'Help!',
        year: '1965',
        duration: '2:05',
        composers: ['John Lennon', 'Paul McCartney'],
        lyricists: ['Paul McCartney'],
      );
      expect(original.isEmpty, isFalse);
      expect(original.hasValue(MetadataField.title), isTrue);
      expect(original.displayValue(MetadataField.composer), 'John Lennon, Paul McCartney');

      final roundTrip = SongMetadata.fromJson(original.toJson());
      expect(roundTrip, original);
      expect(roundTrip.hashCode, original.hashCode);

      final updated = original
          .withFieldValues(MetadataField.title, const ['Updated'])
          .withFieldValues(MetadataField.artist, const [])
          .withFieldValues(MetadataField.album, const ['Anthology'])
          .withFieldValues(MetadataField.year, const ['1995'])
          .withFieldValues(MetadataField.duration, const ['2:10'])
          .withFieldValues(MetadataField.composer, const ['McCartney'])
          .withFieldValues(MetadataField.lyricist, const ['Lennon']);
      expect(updated.title, 'Updated');
      expect(updated.artist, isNull);
      expect(updated.album, 'Anthology');
      expect(updated.year, '1995');
      expect(updated.duration, '2:10');
      expect(updated.composers, ['McCartney']);
      expect(updated.lyricists, ['Lennon']);

      expect(const SongMetadata().isEmpty, isTrue);
    });
  });

  group('MetadataPreferences & lookup models', () {
    test('round-trips preferences and handles unknown enum ids', () {
      expect(
        MetadataReleaseSelectionMode.fromId('unknown'),
        MetadataReleaseSelectionMode.ask,
      );
      expect(
        MetadataNoMatchBehavior.fromId('unknown'),
        MetadataNoMatchBehavior.allowManualEdit,
      );

      const prefs = MetadataPreferences(
        enableFilenameMatching: false,
        enableAutomaticLookup: true,
        releaseSelectionMode: MetadataReleaseSelectionMode.autoEarliest,
        noMatchBehavior: MetadataNoMatchBehavior.showMessageOnly,
        cacheTtlDays: 14,
        confidentScoreThreshold: 75,
        searchResultLimit: 12,
        rateLimitMs: 1500,
        baseUrl: 'https://mirror.example/ws/2',
      );
      final restored = MetadataPreferences.fromJson(prefs.toJson());
      expect(restored, prefs);
      expect(restored.hashCode, prefs.hashCode);
      expect(restored.cacheTtl, const Duration(days: 14));
      expect(restored.rateLimitInterval, const Duration(milliseconds: 1500));
      // Rate limit cannot drop below 1000ms MusicBrainz ToS floor.
      expect(prefs.copyWith(rateLimitMs: 200).rateLimitMs, 1000);
      expect(prefs.copyWith(enableFilenameMatching: true).enableFilenameMatching, isTrue);
    });

    test('serializes queries, releases, candidates, and cache expiry', () {
      const query = MetadataQuery(
        title: '  Let It Be ',
        artist: 'The   Beatles',
        release: 'Let It Be',
      );
      expect(query.isEmpty, isFalse);
      expect(query.cacheKey, 't=let it be|a=the beatles|r=let it be');
      expect(MetadataQuery.fromJson(query.toJson()), query);
      expect(query.copyWith(release: '').hashCode, isNot(query.hashCode));

      const rel1 = MetadataReleaseOption(
        id: 'r1',
        title: 'Let It Be',
        year: '1970',
        country: 'GB',
        status: 'Official',
      );
      const rel2 = MetadataReleaseOption(
        id: 'r2',
        title: 'Let It Be... Naked',
        year: '2003',
      );
      expect(rel1.displayLabel, 'Let It Be (1970 · GB · Official)');
      expect(const MetadataReleaseOption(id: 'r3', title: 'Single').displayLabel, 'Single');

      const candidate = MetadataCandidate(
        recordingId: 'rec-1',
        score: 95,
        metadata: SongMetadata(title: 'Let It Be', artist: 'The Beatles'),
        releases: [rel1, rel2],
        selectedReleaseId: 'r2',
      );
      expect(candidate.isConfident, isTrue);
      expect(candidate.selectedRelease, rel2);
      expect(candidate.resolvedMetadata().album, 'Let It Be... Naked');
      expect(candidate.resolvedMetadata().year, '2003');
      expect(candidate.resolvedMetadata(releaseId: 'r1').year, '1970');
      expect(candidate.copyWith(clearSelectedRelease: true).selectedRelease, rel1);
      expect(MetadataCandidate.fromJson(candidate.toJson()), candidate);
      expect(MetadataCandidate.fromJson(candidate.toJson()).hashCode, candidate.hashCode);

      final entry = CachedMetadataEntry(
        cacheKey: query.cacheKey,
        candidates: const [candidate],
        cachedAt: DateTime(2026, 1, 1),
      );
      expect(entry.isExpired(DateTime(2026, 1, 10)), isFalse);
      expect(entry.isExpired(DateTime(2026, 3, 1)), isTrue);
    });
  });

  group('FilenameMetadataParser', () {
    test('parses common filename patterns and respects existing metadata', () {
      expect(
        FilenameMetadataParser.parse('songs/01 - The Beatles - Yesterday.chopro'),
        const MetadataQuery(title: 'Yesterday', artist: 'The Beatles'),
      );
      expect(
        FilenameMetadataParser.parse('songs/Pink Floyd - Dark Side - Time (Acoustic).cho'),
        const MetadataQuery(
          title: 'Time',
          artist: 'Pink Floyd',
          release: 'Dark Side',
        ),
      );
      expect(
        FilenameMetadataParser.parse('Wonderwall (Oasis).chopro'),
        const MetadataQuery(title: 'Wonderwall', artist: 'Oasis'),
      );
      expect(
        FilenameMetadataParser.parse('my_song_title (Live).chopro'),
        const MetadataQuery(title: 'my song title'),
      );
      expect(
        FilenameMetadataParser.parse(
          'The Beatles - Yesterday.chopro',
          existingMetadata: const SongMetadata(title: 'Existing Title'),
        ),
        const MetadataQuery(title: 'Existing Title', artist: 'The Beatles'),
      );
      expect(
        FilenameMetadataParser.parse(
          'The Beatles - Yesterday.chopro',
          existingMetadata: const SongMetadata(artist: 'Custom Artist'),
          enableFilenameMatching: false,
        ),
        const MetadataQuery(artist: 'Custom Artist'),
      );
      // Supports DB-supplied custom ignored tokens (e.g., non-English tags).
      expect(
        FilenameMetadataParser.parse(
          'Cancion (En Vivo).chopro',
          ignoredTokens: const ['en vivo'],
        ),
        const MetadataQuery(title: 'Cancion'),
      );
    });
  });

  group('ChordProMetadataMerger', () {
    test('extracts standard, alias, meta, and repeated directives', () {
      const source = '''
# Song comment
{t: Blackbird}
{meta: artist The Beatles}
{album: The White Album}
{year: 1968}
{duration: 2:18}
{composer: John Lennon}
{composer: Paul McCartney}
{lyricist: Paul McCartney}
{lyricist: John Lennon}
{start_of_verse}
[G]Blackbird singing
{end_of_verse}
''';
      final extracted = ChordProMetadataMerger.extract(source);
      expect(extracted.title, 'Blackbird');
      expect(extracted.artist, 'The Beatles');
      expect(extracted.album, 'The White Album');
      expect(extracted.year, '1968');
      expect(extracted.duration, '2:18');
      expect(extracted.composers, ['John Lennon', 'Paul McCartney']);
      expect(extracted.lyricists, ['Paul McCartney', 'John Lennon']);
    });

    test('fills missing fields by default and preserves comments, unknown directives, and CRLF', () {
      const source = '# Keep comment\r\n'
          '{title: Original Title}\r\n'
          '{x_custom: keep me}\r\n'
          '[C]Hello world\r\n';
      final existing = ChordProMetadataMerger.extract(source);
      const proposed = SongMetadata(
        title: 'New Title',
        artist: 'The Beatles',
        album: 'Help!',
        year: '1965',
        duration: '2:05',
        composers: ['John Lennon', 'Paul McCartney'],
        lyricists: ['Paul McCartney', 'John Lennon'],
      );

      final defaults = ChordProMetadataMerger.defaultSelectedFields(
        existing: existing,
        proposed: proposed,
      );
      expect(defaults.contains(MetadataField.title), isFalse);
      expect(defaults.contains(MetadataField.artist), isTrue);
      expect(defaults.contains(MetadataField.composer), isTrue);
      expect(defaults.contains(MetadataField.lyricist), isTrue);

      final mergedMissingOnly = ChordProMetadataMerger.apply(
        chordProText: source,
        proposed: proposed,
        selectedFields: defaults,
      );
      expect(mergedMissingOnly, contains('\r\n'));
      expect(mergedMissingOnly, endsWith('\r\n'));
      expect(mergedMissingOnly, contains('# Keep comment\r\n'));
      expect(mergedMissingOnly, contains('{title: Original Title}\r\n'));
      expect(mergedMissingOnly, contains('{x_custom: keep me}\r\n'));
      expect(mergedMissingOnly, contains('{artist: The Beatles}\r\n'));
      expect(mergedMissingOnly, contains('{composer: John Lennon}\r\n'));
      expect(mergedMissingOnly, contains('{composer: Paul McCartney}\r\n'));
      expect(mergedMissingOnly, contains('{lyricist: Paul McCartney}\r\n'));
      expect(mergedMissingOnly, contains('{lyricist: John Lennon}\r\n'));

      // Explicit overwrite updates existing title and replaces repeated directives.
      final overwritten = ChordProMetadataMerger.apply(
        chordProText: mergedMissingOnly,
        proposed: proposed.copyWith(
          title: 'Overwritten Title',
          composers: const ['Only Composer'],
        ),
        selectedFields: const {MetadataField.title, MetadataField.composer},
      );
      expect(overwritten, contains('{title: Overwritten Title}\r\n'));
      expect(overwritten, isNot(contains('{title: Original Title}')));
      expect(overwritten, contains('{composer: Only Composer}\r\n'));
      expect(overwritten, isNot(contains('{composer: John Lennon}')));

      // Empty selection leaves document verbatim.
      expect(
        ChordProMetadataMerger.apply(
          chordProText: source,
          proposed: proposed,
          selectedFields: const {},
        ),
        source,
      );
    });

    test('handles UTF-8 BOM, colon syntax in {meta:}, and previews directives', () {
      const bomSource = '\uFEFF{title: BOM Song}\n{meta: artist: Colon Artist}\n[C]Hi\n';
      final extracted = ChordProMetadataMerger.extract(bomSource);
      expect(extracted.title, 'BOM Song');
      expect(extracted.artist, 'Colon Artist');

      const proposed = SongMetadata(
        title: 'Updated BOM',
        artist: 'Colon Artist',
        year: '2026',
        composers: ['A', 'B'],
      );
      final preview = ChordProMetadataMerger.previewDirectives(
        proposed: proposed,
        selectedFields: const {MetadataField.year, MetadataField.composer},
      );
      expect(preview, ['{year: 2026}', '{composer: A}', '{composer: B}']);

      final applied = ChordProMetadataMerger.apply(
        chordProText: bomSource,
        proposed: proposed,
        selectedFields: const {MetadataField.title, MetadataField.year},
      );
      expect(applied.startsWith('\uFEFF'), isTrue);
      expect(RegExp(r'\{title:').allMatches(applied).length, 1);
      expect(applied, contains('{title: Updated BOM}\n'));
      expect(applied, contains('{year: 2026}\n'));
    });
  });
}
