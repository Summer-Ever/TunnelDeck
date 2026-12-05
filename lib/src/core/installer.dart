import 'dart:io';

import 'autostart.dart';
import 'logger.dart';
import 'paths.dart';
import 'process_util.dart';

class Installer {
  static bool get isInstalled => Paths.isInstalled;

  static Future<void> install() async {
    if (isInstalled) throw Exception('当前已经在安装目录中运行');
    final source = Directory(Paths.exeDir);
    final target = Directory(Paths.installDir);
    _copyDirectory(source, target);

    final exe = Paths.installedExe;
    if (!File(exe).existsSync()) {
      throw Exception('复制完成但找不到 $exe');
    }
    await _createShortcut(exe, Paths.startMenuShortcut);
    await _writeUninstallRegistry(exe);
    await Autostart.rewriteIfEnabled();
    Log.info('installer', '已安装到 ${Paths.installDir}');
  }

  static Future<void> uninstall({
    required bool purgeData,
    required Future<void> Function() stopAll,
  }) async {
    if (!isInstalled) throw Exception('当前不是从安装目录运行，无需卸载');
    await stopAll();

    _tryDelete(Paths.startMenuShortcut);
    await runCli(
      'reg.exe',
      ['delete', r'HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\TunnelDeck', '/f'],
      timeout: const Duration(seconds: 10),
    );
    await Autostart.set(false);

    if (purgeData) {
      try {
        final dir = Directory(Paths.dataDir);
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      } catch (e) {
        Log.error('installer', '清理数据目录失败：$e');
      }
    }

    await scheduleSelfDelete(Paths.installDir);
    Log.info('installer', '已卸载（purge=$purgeData）');
  }

  static Future<void> scheduleSelfDelete(String dir) async {
    try {
      final script = File(
        '${Directory.systemTemp.path}\\tunneldeck_uninstall_${DateTime.now().millisecondsSinceEpoch}.bat',
      );
      script.writeAsStringSync(
        '@echo off\r\n'
        'timeout /t 2 /nobreak >nul\r\n'
        'rmdir /s /q "$dir" 2>nul\r\n'
        'del /f /q "%~f0"\r\n',
      );
      await Process.start('cmd.exe', ['/c', script.path],
          mode: ProcessStartMode.detached, runInShell: false);
    } catch (e) {
      Log.error('installer', e);
    }
  }

  static void _copyDirectory(Directory source, Directory target) {
    target.createSync(recursive: true);
    for (final entity in source.listSync(followLinks: false)) {
      final name = entity.uri.pathSegments.last;
      if (entity is File) {
        final lower = name.toLowerCase();
        if (lower.endsWith('.pdb') ||
            lower.endsWith('.exp') ||
            lower.endsWith('.lib') ||
            lower.endsWith('.ilk')) {
          continue;
        }
        entity.copySync('${target.path}${Platform.pathSeparator}$name');
      } else if (entity is Directory) {
        if (name.toLowerCase() == 'tunnels') continue;
        _copyDirectory(entity, Directory('${target.path}${Platform.pathSeparator}$name'));
      }
    }
  }

  static Future<void> _createShortcut(String exe, String lnk) async {
    Directory(File(lnk).parent.path).createSync(recursive: true);
    final dir = File(exe).parent.path;
    String esc(String value) => value.replaceAll('"', '""');
    final script = '''
\$s=(New-Object -ComObject WScript.Shell).CreateShortcut("${esc(lnk)}");
\$s.TargetPath="${esc(exe)}";
\$s.WorkingDirectory="${esc(dir)}";
\$s.IconLocation="${esc(exe)},0";
\$s.Description="TunnelDeck - 本地 Cloudflare Tunnel 管理面板";
\$s.Save();
''';
    final result = await runCli(
      'powershell.exe',
      ['-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-Command', script],
      timeout: const Duration(seconds: 30),
    );
    if (!result.ok) throw Exception('创建开始菜单快捷方式失败：${result.output}');
  }

  static Future<void> _writeUninstallRegistry(String exe) async {
    const key = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\TunnelDeck';
    final values = <String, String>{
      'DisplayName': 'TunnelDeck',
      'DisplayVersion': '1.0.0',
      'Publisher': 'TunnelDeck',
      'DisplayIcon': exe,
      'InstallLocation': Paths.installDir,
      'UninstallString': '"$exe" --uninstall',
      'NoModify': '1',
      'NoRepair': '1',
    };
    for (final entry in values.entries) {
      await runCli(
        'reg.exe',
        ['add', key, '/v', entry.key, '/t', 'REG_SZ', '/d', entry.value, '/f'],
        timeout: const Duration(seconds: 10),
      );
    }
  }

  static void _tryDelete(String path) {
    try {
      final file = File(path);
      if (file.existsSync()) file.deleteSync();
    } catch (_) {}
  }
}
