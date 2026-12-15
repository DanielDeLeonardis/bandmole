import 'dart:async';
import 'dart:io';

import 'package:bandmole/src/core/data/bandmole_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' show DatabaseFactory, databaseFactorySqflitePlugin;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Returns the platform-appropriate SQLite [DatabaseFactory] for integration
/// tests, initializing `sqflite_common_ffi` on desktop hosts.
DatabaseFactory integrationDatabaseFactory() {
  if (Platform.isAndroid || Platform.isIOS) {
    return databaseFactorySqflitePlugin;
  }
  sqfliteFfiInit();
  return databaseFactoryFfi;
}

/// Creates an isolated unified [BandMoleDatabase] inside [directory] so
/// integration tests never read or mutate host `%APPDATA%/bandmole.db`.
BandMoleDatabase createIsolatedBandMoleDb(
  Directory directory, {
  String fileName = 'bandmole.db',
}) {
  final factory = integrationDatabaseFactory();
  return BandMoleDatabase(
    databaseFactory: factory,
    databasePath: () async =>
        '${directory.path}${Platform.pathSeparator}$fileName',
  );
}

/// Pumps frames until [predicate] returns `true`, or throws [TestFailure]
/// with [reason] if [maxAttempts] is exhausted.
Future<void> waitUntil(
  WidgetTester tester,
  FutureOr<bool> Function() predicate, {
  String reason = 'Timed out waiting for integration condition.',
  Duration step = const Duration(milliseconds: 50),
  int maxAttempts = 80,
}) async {
  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    if (await predicate()) {
      return;
    }
    await tester.pump(step);
  }
  if (await predicate()) {
    return;
  }
  throw TestFailure(reason);
}

/// Pumps frames until [finder] matches at least one widget, or throws
/// [TestFailure] on timeout.
Future<void> waitForFinder(
  WidgetTester tester,
  Finder finder, {
  String? reason,
  Duration step = const Duration(milliseconds: 50),
  int maxAttempts = 80,
}) {
  return waitUntil(
    tester,
    () => finder.evaluate().isNotEmpty,
    reason: reason ?? 'Timed out waiting for widget matching $finder.',
    step: step,
    maxAttempts: maxAttempts,
  );
}

/// Reads [file] as a UTF-8 string, retrying briefly on transient Windows
/// sharing violations (`FileSystemException`, e.g. `errno = 32`) while a
/// concurrent write or reload closes its handle.
Future<String> readFileStringWithRetry(
  File file, {
  int maxAttempts = 20,
  Duration delay = const Duration(milliseconds: 50),
}) async {
  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    try {
      return await file.readAsString();
    } on FileSystemException {
      if (attempt == maxAttempts - 1) rethrow;
      await Future<void>.delayed(delay);
    }
  }
  return file.readAsString();
}

/// Recursively deletes [directory], retrying briefly on transient Windows
/// file-lock errors (`errno = 32`) while SQLite or file handles finish closing
/// during test teardown.
Future<void> deleteDirectoryWithRetry(
  Directory directory, {
  int maxAttempts = 20,
  Duration delay = const Duration(milliseconds: 100),
}) async {
  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    try {
      if (!await directory.exists()) return;
      await directory.delete(recursive: true);
      return;
    } on PathNotFoundException {
      return;
    } on FileSystemException {
      if (attempt == maxAttempts - 1) rethrow;
      await Future<void>.delayed(delay);
    }
  }
}
