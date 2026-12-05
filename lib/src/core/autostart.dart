import 'dart:io';

import 'logger.dart';
import 'paths.dart';
import 'process_util.dart';

class Autostart {
  static const _runKey = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';
  static const _valueName = 'TunnelDeck';

  static Future<bool> isEnabled() async {
    final result = await runCli('reg.exe', ['query', _runKey, '/v', _valueName],
        timeout: const Duration(seconds: 10));
    return result.ok && result.output.contains(_valueName);
  }

  static Future<void> set(bool enabled, {String? exeOverride}) async {
    if (enabled) {
      final exe = exeOverride ?? Paths.exePath;
      final result = await runCli(
        'reg.exe',
        ['add', _runKey, '/v', _valueName, '/t', 'REG_SZ', '/d', '"$exe" --minimized', '/f'],
        timeout: const Duration(seconds: 10),
      );
      if (!result.ok) {
        throw Exception('写入注册表失败：${result.output}');
      }
      Log.info('autostart', '已启用 → $exe');
    } else {
      final result = await runCli('reg.exe', ['delete', _runKey, '/v', _valueName, '/f'],
          timeout: const Duration(seconds: 10));
      if (!result.ok && !result.output.toLowerCase().contains('unable to find')) {
        Log.error('autostart', result.output);
      }
      Log.info('autostart', '已关闭');
    }
  }

  /// 安装后把自启项从构建目录改写到安装目录。
  static Future<void> rewriteIfEnabled() async {
    if (await isEnabled() && !Paths.isInstalled) {
      final exe = Paths.installedExe;
      if (File(exe).existsSync()) await set(true, exeOverride: exe);
    }
  }
}
