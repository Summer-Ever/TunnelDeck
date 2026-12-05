import 'dart:io';

import 'paths.dart';

class Log {
  static void info(String scope, String message) => _write('INFO', scope, message);

  static void error(String scope, Object error, [StackTrace? stack]) {
    _write('ERROR', scope, stack == null ? '$error' : '$error\n$stack');
  }

  static void _write(String level, String scope, String message) {
    try {
      final file = File(Paths.appLog);
      if (file.existsSync() && file.lengthSync() > 1024 * 1024) {
        file.deleteSync();
      }
      file.writeAsStringSync(
        '${DateTime.now().toIso8601String()} [$level] [$scope] $message\n',
        mode: FileMode.append,
      );
    } catch (_) {
      // logging must never crash the app
    }
  }
}
