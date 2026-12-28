import 'external_url_launcher.dart';

class StubExternalUrlLauncher implements ExternalUrlLauncher {
  const StubExternalUrlLauncher();

  @override
  Future<bool> openHttpUrl(String url) async => false;
}

ExternalUrlLauncher createExternalUrlLauncher() =>
    const StubExternalUrlLauncher();
