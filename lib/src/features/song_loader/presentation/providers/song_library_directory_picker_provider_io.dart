import 'dart:io';

import 'package:bandmole/src/features/song_loader/data/android_saf_library.dart';
import 'package:bandmole/src/features/song_loader/data/apple_bookmark_library.dart';
import 'package:bandmole/src/features/song_loader/data/song_library_directory_picker.dart';
import 'package:bandmole/src/features/song_loader/presentation/providers/song_library_directory_picker_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const AndroidSafLibrary _safLibrary = AndroidSafLibrary();
const AppleBookmarkLibrary _appleBookmarkLibrary = AppleBookmarkLibrary();

final Provider<PlatformDirectoryPickerCallback>
songLibraryDirectoryPickerProvider = Provider<PlatformDirectoryPickerCallback>(
  (_) => ({required String title, String? initialDirectory}) async {
    if (Platform.isWindows) {
      return SongLibraryDirectoryPickerHelper.pickWindowsDirectory(
        title: title,
        initialDirectory: initialDirectory,
        fallbackDirectory: Directory.current.path,
      );
    }

    if (Platform.isAndroid) {
      return _safLibrary.pickRoot(initialUri: initialDirectory);
    }

    if (Platform.isLinux) {
      return SongLibraryDirectoryPickerHelper.pickLinuxDirectory(
        title: title,
        initialDirectory: initialDirectory,
        portalPicker: (dialogTitle, safeInitial) => FilePicker.getDirectoryPath(
          dialogTitle: dialogTitle,
          initialDirectory: safeInitial,
        ),
      );
    }

    final picked = await FilePicker.getDirectoryPath(
      dialogTitle: title,
      initialDirectory:
          SongLibraryDirectoryPickerHelper.resolveInitialDirectory(
            initialDirectory,
          ),
    );
    if (picked != null && (Platform.isMacOS || Platform.isIOS)) {
      await _appleBookmarkLibrary.saveBookmark(picked);
    }
    return picked;
  },
);
