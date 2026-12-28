import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:bandmole/src/features/song_loader/data/web_song_library_store.dart';
import 'package:bandmole/src/features/song_loader/domain/song_file.dart';

const String _handleDbName = 'bandmole_web_handles';
const String _handleStoreName = 'directory_handles';

bool _isAbortError(Object error) {
  final text = error.toString();
  if (text.contains('AbortError')) return true;
  try {
    final jsObj = error as JSObject?;
    final name = jsObj?.getProperty<JSAny?>('name'.toJS);
    if (name != null && name.isA<JSString>()) {
      return (name as JSString).toDart == 'AbortError';
    }
  } catch (_) {}
  return false;
}

Future<JSObject?> _openHandleDb() async {
  if (!globalContext.has('indexedDB')) return null;
  final idb = globalContext.getProperty<JSObject>('indexedDB'.toJS);
  final request = idb.callMethod<JSObject>(
    'open'.toJS,
    _handleDbName.toJS,
    1.toJS,
  );
  final completer = Completer<JSObject?>();
  request.setProperty(
    'onupgradeneeded'.toJS,
    ((JSAny? _) {
      try {
        final db = request.getProperty<JSObject>('result'.toJS);
        final names = db.getProperty<JSObject>('objectStoreNames'.toJS);
        final exists = names
            .callMethod<JSBoolean>('contains'.toJS, _handleStoreName.toJS)
            .toDart;
        if (!exists) {
          db.callMethod<JSAny?>(
            'createObjectStore'.toJS,
            _handleStoreName.toJS,
          );
        }
      } catch (_) {}
    }).toJS,
  );
  request.setProperty(
    'onsuccess'.toJS,
    ((JSAny? _) {
      if (!completer.isCompleted) {
        completer.complete(request.getProperty<JSObject?>('result'.toJS));
      }
    }).toJS,
  );
  request.setProperty(
    'onerror'.toJS,
    ((JSAny? _) {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    }).toJS,
  );
  return completer.future;
}

Future<void> _saveDirectoryHandle(String rootId, JSObject handle) async {
  try {
    final db = await _openHandleDb();
    if (db == null) return;
    final tx = db.callMethod<JSObject>(
      'transaction'.toJS,
      _handleStoreName.toJS,
      'readwrite'.toJS,
    );
    final store = tx.callMethod<JSObject>(
      'objectStore'.toJS,
      _handleStoreName.toJS,
    );
    final req = store.callMethod<JSObject>('put'.toJS, handle, rootId.toJS);
    final done = Completer<void>();
    req.setProperty('onsuccess'.toJS, ((JSAny? _) {
      if (!done.isCompleted) done.complete();
    }).toJS);
    req.setProperty('onerror'.toJS, ((JSAny? _) {
      if (!done.isCompleted) done.complete();
    }).toJS);
    await done.future;
    db.callMethod<JSAny?>('close'.toJS);
  } catch (_) {
    // IndexedDB persistence is best-effort (e.g. private browsing).
  }
}

Future<JSObject?> _loadDirectoryHandle(String rootId) async {
  try {
    final db = await _openHandleDb();
    if (db == null) return null;
    final tx = db.callMethod<JSObject>(
      'transaction'.toJS,
      _handleStoreName.toJS,
      'readonly'.toJS,
    );
    final store = tx.callMethod<JSObject>(
      'objectStore'.toJS,
      _handleStoreName.toJS,
    );
    final req = store.callMethod<JSObject>('get'.toJS, rootId.toJS);
    final done = Completer<JSObject?>();
    req.setProperty('onsuccess'.toJS, ((JSAny? _) {
      if (!done.isCompleted) {
        final result = req.getProperty<JSAny?>('result'.toJS);
        done.complete(
          result != null && result.isA<JSObject>() ? result as JSObject : null,
        );
      }
    }).toJS);
    req.setProperty('onerror'.toJS, ((JSAny? _) {
      if (!done.isCompleted) done.complete(null);
    }).toJS);
    final handle = await done.future;
    db.callMethod<JSAny?>('close'.toJS);
    return handle;
  } catch (_) {
    return null;
  }
}

Future<bool> _ensureHandlePermission(
  JSObject handle, {
  required String mode,
}) async {
  final opts = JSObject()..setProperty('mode'.toJS, mode.toJS);
  if (handle.has('queryPermission')) {
    final state = await handle
        .callMethod<JSPromise<JSString>>('queryPermission'.toJS, opts)
        .toDart;
    if (state.toDart == 'granted') return true;
  }
  if (handle.has('requestPermission')) {
    final state = await handle
        .callMethod<JSPromise<JSString>>('requestPermission'.toJS, opts)
        .toDart;
    return state.toDart == 'granted';
  }
  return false;
}

Future<String> _mountDirectoryHandle(
  WebSongLibraryStore store,
  JSObject dirHandle, {
  required bool writable,
}) async {
  final nameProp = dirHandle.getProperty<JSAny?>('name'.toJS);
  final folderName = (nameProp != null && nameProp.isA<JSString>())
      ? (nameProp as JSString).toDart.trim()
      : 'Songs';
  final rootId = 'web://${folderName.isEmpty ? 'Songs' : folderName}';

  final files = <String, Uint8List>{};
  final warnings = <String>[];
  await _scanDirectoryHandle(dirHandle, '', files, warnings);

  store.mountDirectory(
    rootId: rootId,
    files: files,
    warnings: warnings,
    writeDelegate: writable
        ? (relativePath, bytes) =>
              _writeToDirectoryHandle(dirHandle, relativePath, bytes)
        : null,
    deleteDelegate: writable
        ? (relativePath) => _deleteFromDirectoryHandle(dirHandle, relativePath)
        : null,
  );
  await _saveDirectoryHandle(rootId, dirHandle);
  return rootId;
}

Future<String?> reconnectWebSongDirectory(
  WebSongLibraryStore store,
  String rootId,
) async {
  if (!globalContext.has('showDirectoryPicker')) return null;
  final normalized = WebSongLibraryStore.normalizeRootId(rootId);
  final handle = await _loadDirectoryHandle(normalized);
  if (handle == null) return null;

  try {
    var writable = await _ensureHandlePermission(handle, mode: 'readwrite');
    if (!writable) {
      final readable = await _ensureHandlePermission(handle, mode: 'read');
      if (!readable) return null;
    }
    return await _mountDirectoryHandle(store, handle, writable: writable);
  } catch (_) {
    return null;
  }
}

Future<String?> pickWebSongDirectory(WebSongLibraryStore store) async {
  if (globalContext.has('showDirectoryPicker')) {
    return _pickWithFileSystemAccessApi(store);
  }
  return _pickWithWebkitDirectoryInput(store);
}

Future<String?> _pickWithFileSystemAccessApi(WebSongLibraryStore store) async {
  JSObject? dirHandle;
  var writable = true;
  try {
    final opts = JSObject()..setProperty('mode'.toJS, 'readwrite'.toJS);
    dirHandle = await globalContext
        .callMethod<JSPromise<JSObject>>('showDirectoryPicker'.toJS, opts)
        .toDart;
  } catch (error) {
    if (_isAbortError(error)) {
      return null;
    }
    // Retry read-only if the browser rejects readwrite mode.
    try {
      writable = false;
      final opts = JSObject()..setProperty('mode'.toJS, 'read'.toJS);
      dirHandle = await globalContext
          .callMethod<JSPromise<JSObject>>('showDirectoryPicker'.toJS, opts)
          .toDart;
    } catch (retryError) {
      if (_isAbortError(retryError)) {
        return null;
      }
      rethrow;
    }
  }

  return _mountDirectoryHandle(store, dirHandle, writable: writable);
}

Future<void> _scanDirectoryHandle(
  JSObject dirHandle,
  String prefix,
  Map<String, Uint8List> files,
  List<String> warnings,
) async {
  final iterator = dirHandle.callMethod<JSObject>('entries'.toJS);
  while (true) {
    final step = await iterator.callMethod<JSPromise<JSObject>>('next'.toJS).toDart;
    final doneProp = step.getProperty<JSAny?>('done'.toJS);
    if (doneProp != null && doneProp.isA<JSBoolean>() && (doneProp as JSBoolean).toDart) {
      break;
    }
    final valueObj = step.getProperty<JSObject>('value'.toJS);
    final entryName = (valueObj.getProperty<JSString>(0.toJS)).toDart;
    final entryHandle = valueObj.getProperty<JSObject>(1.toJS);
    final kind = (entryHandle.getProperty<JSString>('kind'.toJS)).toDart;
    final relativePath = prefix.isEmpty ? entryName : '$prefix/$entryName';

    if (kind == 'directory') {
      try {
        await _scanDirectoryHandle(entryHandle, relativePath, files, warnings);
      } catch (e) {
        warnings.add('Could not read subfolder $relativePath: $e');
      }
    } else if (kind == 'file') {
      if (!SongFile(path: relativePath, displayPath: relativePath).isSupportedExtension) {
        continue;
      }
      try {
        final fileObj = await entryHandle
            .callMethod<JSPromise<JSObject>>('getFile'.toJS)
            .toDart;
        final buffer = await fileObj
            .callMethod<JSPromise<JSArrayBuffer>>('arrayBuffer'.toJS)
            .toDart;
        files[relativePath] = Uint8List.fromList(buffer.toDart.asUint8List());
      } catch (e) {
        warnings.add('Could not read $relativePath: $e');
      }
    }
  }
}

Future<void> _writeToDirectoryHandle(
  JSObject rootHandle,
  String relativePath,
  Uint8List bytes,
) async {
  final segments = WebSongLibraryStore.normalizeRelativePath(relativePath)
      .split('/')
      .where((s) => s.isNotEmpty)
      .toList(growable: false);
  if (segments.isEmpty) {
    throw StateError('Cannot write to empty relative path.');
  }

  var currentDir = rootHandle;
  final createOpts = JSObject()..setProperty('create'.toJS, true.toJS);
  for (var i = 0; i < segments.length - 1; i++) {
    currentDir = await currentDir
        .callMethod<JSPromise<JSObject>>(
          'getDirectoryHandle'.toJS,
          segments[i].toJS,
          createOpts,
        )
        .toDart;
  }

  final fileHandle = await currentDir
      .callMethod<JSPromise<JSObject>>(
        'getFileHandle'.toJS,
        segments.last.toJS,
        createOpts,
      )
      .toDart;
  final writable = await fileHandle
      .callMethod<JSPromise<JSObject>>('createWritable'.toJS)
      .toDart;
  try {
    await writable
        .callMethod<JSPromise<JSAny?>>('write'.toJS, bytes.toJS)
        .toDart;
  } finally {
    await writable.callMethod<JSPromise<JSAny?>>('close'.toJS).toDart;
  }
}

Future<void> _deleteFromDirectoryHandle(
  JSObject rootHandle,
  String relativePath,
) async {
  final segments = WebSongLibraryStore.normalizeRelativePath(relativePath)
      .split('/')
      .where((s) => s.isNotEmpty)
      .toList(growable: false);
  if (segments.isEmpty) return;

  var currentDir = rootHandle;
  for (var i = 0; i < segments.length - 1; i++) {
    currentDir = await currentDir
        .callMethod<JSPromise<JSObject>>(
          'getDirectoryHandle'.toJS,
          segments[i].toJS,
        )
        .toDart;
  }
  await currentDir
      .callMethod<JSPromise<JSAny?>>('removeEntry'.toJS, segments.last.toJS)
      .toDart;
}

Future<String?> _pickWithWebkitDirectoryInput(
  WebSongLibraryStore store,
) async {
  final document = globalContext.getProperty<JSObject>('document'.toJS);
  final body = document.getProperty<JSObject?>('body'.toJS);
  final input = document.callMethod<JSObject>('createElement'.toJS, 'input'.toJS);
  input.setProperty('type'.toJS, 'file'.toJS);
  input.setProperty('multiple'.toJS, true.toJS);
  input.setProperty('webkitdirectory'.toJS, true.toJS);
  input.callMethod<JSAny?>('setAttribute'.toJS, 'webkitdirectory'.toJS, ''.toJS);
  input.getProperty<JSObject>('style'.toJS).setProperty('display'.toJS, 'none'.toJS);
  body?.callMethod<JSAny?>('appendChild'.toJS, input);

  final completer = Completer<String?>();
  late final JSFunction focusListener;
  var changeReceived = false;

  void finish(String? value) {
    if (!completer.isCompleted) {
      globalContext.callMethod<JSAny?>(
        'removeEventListener'.toJS,
        'focus'.toJS,
        focusListener,
      );
      try {
        input.callMethod<JSAny?>('remove'.toJS);
      } catch (_) {}
      completer.complete(value);
    }
  }

  // Fallback for Safari/older browsers that do not emit the input `cancel` event.
  focusListener = ((JSAny? _) {
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (changeReceived || completer.isCompleted) return;
      final fileList = input.getProperty<JSObject?>('files'.toJS);
      final count = fileList == null
          ? 0
          : fileList.getProperty<JSNumber>('length'.toJS).toDartInt;
      if (count == 0) {
        finish(null);
      }
    });
  }).toJS;

  globalContext.callMethod<JSAny?>(
    'addEventListener'.toJS,
    'focus'.toJS,
    focusListener,
  );

  input.callMethod<JSAny?>(
    'addEventListener'.toJS,
    'cancel'.toJS,
    ((JSAny? _) => finish(null)).toJS,
  );

  input.callMethod<JSAny?>(
    'addEventListener'.toJS,
    'change'.toJS,
    ((JSAny? _) {
      changeReceived = true;
      Future<void>(() async {
        try {
          final fileList = input.getProperty<JSObject?>('files'.toJS);
          if (fileList == null) {
            finish(null);
            return;
          }
          final lengthProp = fileList.getProperty<JSNumber>('length'.toJS);
          final count = lengthProp.toDartInt;
          if (count == 0) {
            finish(null);
            return;
          }

          String? folderName;
          final files = <String, Uint8List>{};
          final warnings = <String>[];

          for (var i = 0; i < count; i++) {
            final fileObj = fileList.getProperty<JSObject>(i.toJS);
            final relProp = fileObj.getProperty<JSAny?>('webkitRelativePath'.toJS);
            final nameProp = fileObj.getProperty<JSString>('name'.toJS);
            final rawRel = (relProp != null && relProp.isA<JSString>())
                ? (relProp as JSString).toDart
                : '';
            String relativePath;
            if (rawRel.contains('/')) {
              final slashIdx = rawRel.indexOf('/');
              folderName ??= rawRel.substring(0, slashIdx);
              relativePath = rawRel.substring(slashIdx + 1);
            } else {
              relativePath = nameProp.toDart;
            }
            if (!SongFile(
              path: relativePath,
              displayPath: relativePath,
            ).isSupportedExtension) {
              continue;
            }
            try {
              final buffer = await fileObj
                  .callMethod<JSPromise<JSArrayBuffer>>('arrayBuffer'.toJS)
                  .toDart;
              files[relativePath] = Uint8List.fromList(buffer.toDart.asUint8List());
            } catch (e) {
              warnings.add('Could not read $relativePath: $e');
            }
          }

          final rootName =
              (folderName != null && folderName.trim().isNotEmpty)
                  ? folderName.trim()
                  : 'Songs';
          final rootId = 'web://$rootName';
          store.mountDirectory(
            rootId: rootId,
            files: files,
            warnings: warnings,
          );
          finish(rootId);
        } catch (e) {
          if (!completer.isCompleted) {
            try {
              globalContext.callMethod<JSAny?>(
                'removeEventListener'.toJS,
                'focus'.toJS,
                focusListener,
              );
            } catch (_) {}
            try {
              input.callMethod<JSAny?>('remove'.toJS);
            } catch (_) {}
            completer.completeError(e);
          }
        }
      });
    }).toJS,
  );

  input.callMethod<JSAny?>('click'.toJS);
  return completer.future;
}

Future<String?> downloadWebArchiveBytes({
  required String fileName,
  required Uint8List bytes,
}) async {
  final blobCtor = globalContext.getProperty<JSFunction>('Blob'.toJS);
  final parts = <JSAny>[bytes.toJS].toJS;
  final blobOpts = JSObject()..setProperty('type'.toJS, 'application/zip'.toJS);
  final blob = blobCtor.callAsConstructor<JSObject>(parts, blobOpts);

  final urlObj = globalContext.getProperty<JSObject>('URL'.toJS);
  final objectUrl = urlObj
      .callMethod<JSString>('createObjectURL'.toJS, blob)
      .toDart;

  final document = globalContext.getProperty<JSObject>('document'.toJS);
  final body = document.getProperty<JSObject?>('body'.toJS);
  final anchor = document.callMethod<JSObject>('createElement'.toJS, 'a'.toJS);
  anchor.setProperty('href'.toJS, objectUrl.toJS);
  anchor.setProperty('download'.toJS, fileName.toJS);
  anchor.getProperty<JSObject>('style'.toJS).setProperty('display'.toJS, 'none'.toJS);
  body?.callMethod<JSAny?>('appendChild'.toJS, anchor);
  anchor.callMethod<JSAny?>('click'.toJS);
  try {
    anchor.callMethod<JSAny?>('remove'.toJS);
  } catch (_) {}

  Future<void>.delayed(const Duration(seconds: 5), () {
    urlObj.callMethod<JSAny?>('revokeObjectURL'.toJS, objectUrl.toJS);
  });
  return fileName;
}
