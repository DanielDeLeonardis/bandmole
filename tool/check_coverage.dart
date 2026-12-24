import 'dart:io';

const featureRoots = <String, String>{
  'core': 'lib/src/core/',
  'song_loader': 'lib/src/features/song_loader/',
  'lyrics_scroller': 'lib/src/features/lyrics_scroller/',
  'preferences': 'lib/src/features/preferences/',
  'song_groups': 'lib/src/features/song_groups/',
  'chordpro_editor': 'lib/src/features/chordpro_editor/',
  'song_charts': 'lib/src/features/song_charts/',
  'metadata': 'lib/src/features/metadata/',
  'data_transfer': 'lib/src/features/data_transfer/',
  'song_discovery': 'lib/src/features/song_discovery/',
  'navigation': 'lib/src/navigation/',
};

const double defaultBranchCoverageTarget = 90.0;

void main(List<String> args) {
  var target = defaultBranchCoverageTarget;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--threshold' && i + 1 < args.length) {
      final parsed = double.tryParse(args[i + 1]);
      if (parsed != null) {
        target = parsed;
      }
      i++;
    }
  }

  final lcov = File('coverage/lcov.info');
  if (!lcov.existsSync()) {
    stderr.writeln(
      'coverage/lcov.info is missing. Run flutter test --coverage --branch-coverage first.',
    );
    exitCode = 2;
    return;
  }

  final totals = <String, ({int found, int hit})>{};
  var branchRecords = 0;
  String? feature;
  for (final line in lcov.readAsLinesSync()) {
    if (line.startsWith('SF:')) {
      final path = line.substring(3).replaceAll('\\', '/');
      feature = featureRoots.entries
          .where((entry) => path.contains(entry.value))
          .map((entry) => entry.key)
          .firstOrNull;
    } else if (feature != null && line.startsWith('BRDA:')) {
      branchRecords++;
      final current = totals[feature] ?? (found: 0, hit: 0);
      final taken = line.split(',').last.trim();
      totals[feature] = (
        found: current.found + 1,
        hit: current.hit + (taken != '-' && taken != '0' ? 1 : 0),
      );
    }
  }

  if (branchRecords == 0) {
    stderr.writeln(
      'No branch records found in coverage/lcov.info. Use a coverage '
      'collector that emits LCOV BRDA records before enforcing the '
      '${target.toStringAsFixed(0)}% target.',
    );
    exitCode = 2;
    return;
  }

  var failed = false;
  var totalHit = 0;
  var totalFound = 0;
  for (final root in featureRoots.keys) {
    final total = totals[root];
    final hit = total?.hit ?? 0;
    final found = total?.found ?? 0;
    totalHit += hit;
    totalFound += found;
    final percentage = found == 0 ? 0.0 : hit * 100 / found;
    stdout.writeln(
      '$root branch coverage: ${percentage.toStringAsFixed(1)}% ($hit/$found)',
    );
    if (percentage < target) failed = true;
  }
  final overall = totalFound == 0 ? 0.0 : totalHit * 100 / totalFound;
  stdout.writeln(
    'overall tracked branch coverage: '
    '${overall.toStringAsFixed(1)}% ($totalHit/$totalFound)',
  );
  if (failed) {
    stderr.writeln(
      'Branch coverage target is ${target.toStringAsFixed(0)}% '
      'for every active feature.',
    );
    exitCode = 1;
  }
}
