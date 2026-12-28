import 'dart:io';

import 'package:flutter/services.dart';

import 'external_url_launcher.dart';
import 'external_url_launcher_stub.dart';

typedef UrlCommandStarter = Future<bool> Function(
  String executable,
  List<String> arguments,
);

class IoExternalUrlLauncher implements ExternalUrlLauncher {
  IoExternalUrlLauncher({
    String? operatingSystem,
    UrlCommandStarter? commandStarter,
    MethodChannel? androidChannel,
  }) : _os = operatingSystem ?? Platform.operatingSystem,
       _commandStarter = commandStarter ?? _defaultCommandStarter,
       _androidChannel =
           androidChannel ?? const MethodChannel('bandmole/android_library');

  final String _os;
  final UrlCommandStarter _commandStarter;
  final MethodChannel _androidChannel;

  static Future<bool> _defaultCommandStarter(
    String executable,
    List<String> arguments,
  ) async {
    await Process.start(
      executable,
      arguments,
      mode: ProcessStartMode.detached,
    );
    return true;
  }

  @override
  Future<bool> openHttpUrl(String url) async {
    final safeUrl = ExternalUrlLauncher.sanitizeHttpUrl(url);
    if (safeUrl == null) return false;
    try {
      if (_os == 'windows') {
        // rundll32 passes the URL directly without cmd.exe shell interpolation
        // so query characters like '&' in YouTube URLs stay intact and safe.
        return await _commandStarter('rundll32', <String>[
          'url.dll,FileProtocolHandler',
          safeUrl,
        ]);
      }
      if (_os == 'macos') {
        return await _commandStarter('open', <String>[safeUrl]);
      }
      if (_os == 'linux') {
        return await _commandStarter('xdg-open', <String>[safeUrl]);
      }
      if (_os == 'android') {
        final opened = await _androidChannel.invokeMethod<bool>(
          'openUrl',
          <String, Object?>{'url': safeUrl},
        );
        return opened == true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }
}

ExternalUrlLauncher createExternalUrlLauncher() {
  if (Platform.environment.containsKey('FLUTTER_TEST')) {
    return const StubExternalUrlLauncher();
  }
  return IoExternalUrlLauncher();
}
