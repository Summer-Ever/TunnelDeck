import 'dart:io';

class Paths {
  static String get exePath => Platform.resolvedExecutable;
  static String get exeDir => File(exePath).parent.path;
  static String get exeName => File(exePath).uri.pathSegments.last;

  static String get _appData => Platform.environment['APPDATA'] ?? '';
  static String get _localAppData => Platform.environment['LOCALAPPDATA'] ?? '';
  static String get _home => Platform.environment['USERPROFILE'] ?? '';

  static String get dataDir => _join(_appData, 'TunnelDeck');
  static String get tunnelsDir => _join(dataDir, 'tunnels');
  static String get logsDir => _join(dataDir, 'logs');
  static String get settingsFile => _join(dataDir, 'settings.json');
  static String get metaFile => _join(dataDir, 'tunnels.json');
  static String get appLog => _join(dataDir, 'app.log');
  static String get webviewDir => _join(dataDir, 'webview');

  static String get cloudflaredHome => _join(_home, '.cloudflared');
  static String get legacyConfig => _join(cloudflaredHome, 'config.yml');
  static String get certFile => _join(cloudflaredHome, 'cert.pem');

  static String get installDir => _join(_localAppData, 'Programs', 'TunnelDeck');
  static String get installedExe => _join(installDir, exeName);
  static String get startMenuShortcut => _join(
      Platform.environment['APPDATA'] ?? '', 'Microsoft', 'Windows', 'Start Menu',
      'Programs', 'TunnelDeck.lnk');

  static String get bundledCloudflared => _join(dataDir, 'bin', 'cloudflared.exe');

  static bool get isInstalled =>
      _samePath(exeDir, installDir);

  static void ensureDirs() {
    Directory(dataDir).createSync(recursive: true);
    Directory(tunnelsDir).createSync(recursive: true);
    Directory(logsDir).createSync(recursive: true);
  }

  static String _join(String a, String b, [String? c, String? d, String? e, String? f]) {
    var path = a;
    for (final part in [b, c, d, e, f]) {
      if (part == null) continue;
      path = '$path${Platform.pathSeparator}$part';
    }
    return path;
  }

  static bool _samePath(String a, String b) =>
      a.replaceAll('/', '\\').toLowerCase() == b.replaceAll('/', '\\').toLowerCase();
}
