import 'package:bandmole/src/core/platform/external_url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<ExternalUrlLauncher> externalUrlLauncherProvider =
    Provider<ExternalUrlLauncher>(
      (ref) => createPlatformExternalUrlLauncher(),
    );
