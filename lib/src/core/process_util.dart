import 'dart:convert';
import 'dart:io';

import 'logger.dart';

class CliResult {
  CliResult(this.exitCode, this.stdout, this.stderr);
  final int exitCode;
  final String stdout;
  final String stderr;

  String get output => [stdout, stderr].where((s) => s.trim().isNotEmpty).join('\n').trim();
  bool get ok => exitCode == 0;
}

Future<CliResult> runCli(
  String executable,
  List<String> arguments, {
  Duration timeout = const Duration(seconds: 60),
  Map<String, String>? environment,
}) async {
  try {
    final process = await Process.start(
      executable,
      arguments,
      environment: environment,
      runInShell: false,
    );
    const decoder = Utf8Decoder(allowMalformed: true);
    final out = process.stdout.transform(decoder).join();
    final err = process.stderr.transform(decoder).join();
    var timedOut = false;
    final code = await process.exitCode.timeout(timeout, onTimeout: () {
      timedOut = true;
      process.kill();
      return -1;
    });
    final result = CliResult(code, await out, await err);
    if (timedOut) {
      return CliResult(-1, result.stdout, '${result.stderr}\n(超时)'.trim());
    }
    return result;
  } on ProcessException catch (e) {
    Log.error('cli', '无法启动 $executable: ${e.message}');
    return CliResult(-2, '', e.message);
  } catch (e) {
    Log.error('cli', '$executable 执行异常：$e');
    return CliResult(-3, '', '$e');
  }
}

/// 返回 cloudflared.exe 的 PID 集合（系统内全部进程）。
Future<Set<int>> listCloudflaredPids() async {
  final result = await runCli(
    'tasklist.exe',
    ['/FI', 'IMAGENAME eq cloudflared.exe', '/FO', 'CSV', '/NH'],
    timeout: const Duration(seconds: 15),
  );
  final pids = <int>{};
  if (!result.ok) return pids;
  for (final line in result.stdout.split('\n')) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('"')) continue;
    final fields = trimmed.split('","');
    if (fields.length < 2) continue;
    final name = fields[0].replaceAll('"', '').toLowerCase();
    if (name != 'cloudflared.exe') continue;
    final pid = int.tryParse(fields[1].replaceAll('"', ''));
    if (pid != null) pids.add(pid);
  }
  return pids;
}

Future<void> killTree(int pid) async {
  if (pid <= 0) return;
  await runCli('taskkill.exe', ['/PID', '$pid', '/T', '/F'],
      timeout: const Duration(seconds: 15));
}
