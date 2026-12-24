import 'package:bandmole/src/features/data_transfer/domain/data_transfer_models.dart';

typedef ArchiveSchemaMigration =
    Map<String, Object?> Function(Map<String, Object?> payload);

/// Validates and migrates BandMole backup archive payloads across schema versions.
/// Unsupported or unmigratable versions fail explicitly with
/// [ArchiveValidationErrorCode.unsupportedSchemaVersion].
class ArchiveMigrator {
  ArchiveMigrator({Map<int, ArchiveSchemaMigration>? migrations})
    : _migrations = migrations ?? defaultMigrations;

  /// Built-in schema migrations applied automatically when importing older archives.
  static final Map<int, ArchiveSchemaMigration> defaultMigrations =
      <int, ArchiveSchemaMigration>{
        1: (payload) => <String, Object?>{
          ...payload,
          'schemaVersion': 2,
          'editorChords': payload['editorChords'] ?? const <Object?>[],
        },
        2: (payload) => <String, Object?>{
          ...payload,
          'schemaVersion': 3,
          'customTunings': payload['customTunings'] ?? const <Object?>[],
        },
        3: (payload) => <String, Object?>{
          ...payload,
          'schemaVersion': 4,
          'customLicks': payload['customLicks'] ?? const <Object?>[],
        },
        4: (payload) => <String, Object?>{
          ...payload,
          'schemaVersion': 5,
          'customDiscoverySources':
              payload['customDiscoverySources'] ?? const <Object?>[],
        },
      };

  final Map<int, ArchiveSchemaMigration> _migrations;

  Map<String, Object?> migrateToCurrent({
    required int schemaVersion,
    required Map<String, Object?> payload,
  }) {
    if (schemaVersion == DataTransferManifest.currentSchemaVersion) {
      return payload;
    }
    if (schemaVersion <= 0) {
      throw ArchiveValidationException(
        ArchiveValidationErrorCode.unsupportedSchemaVersion,
        'Archive schema version $schemaVersion is invalid.',
      );
    }

    var currentVersion = schemaVersion;
    var currentPayload = Map<String, Object?>.from(payload);
    final visited = <int>{currentVersion};

    while (currentVersion != DataTransferManifest.currentSchemaVersion) {
      final migrator = _migrations[currentVersion];
      if (migrator == null) {
        throw ArchiveValidationException(
          ArchiveValidationErrorCode.unsupportedSchemaVersion,
          'Archive schema version $schemaVersion cannot be migrated to '
          'version ${DataTransferManifest.currentSchemaVersion}.',
        );
      }
      currentPayload = migrator(currentPayload);
      final nextVersion = currentPayload['schemaVersion'];
      if (nextVersion is! int || !visited.add(nextVersion)) {
        throw ArchiveValidationException(
          ArchiveValidationErrorCode.unsupportedSchemaVersion,
          'Migration from archive schema version $currentVersion failed.',
        );
      }
      currentVersion = nextVersion;
    }

    return currentPayload;
  }
}
