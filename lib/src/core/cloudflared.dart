import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'logger.dart';
import 'models.dart';
import 'paths.dart';
import 'process_util.dart';

class CloudflaredStatus {
  CloudflaredStatus(this.path, this.version, this.source);
  final String? path;
  final String? version;
  final String source;

  bool get available => path != null && File(path!).existsSync();
}

class Cloudflared {
  static final Map<String, String> _versionCache = {};

  static String? resolve(AppSettings settings) {
    final candidates = <String?>[
      settings.cloudflaredPath,
      Paths.bundledCloudflared,
      '${Paths.cloudflaredHome}${Platform.pathSeparator}cloudflared.exe',
    ];
    for (final candidate in candidates) {
      if (candidate != null && candidate.isNotEmpty && File(candidate).existsSync()) {
        return candidate;
      }
    }
    final pathVar = Platform.environment['PATH'] ?? '';
    for (final dir in pathVar.split(';')) {
      if (dir.trim().isEmpty) continue;
      final candidate = '$dir${Platform.pathSeparator}cloudflared.exe';
      if (File(candidate).existsSync()) return candidate;
    }
    return null;
  }

  static String sourceLabel(AppSettings settings, String? resolved) {
    if (resolved == null) return '未找到';
    if (settings.cloudflaredPath != null &&
        resolved.toLowerCase() == settings.cloudflaredPath!.toLowerCase()) {
      return '自定义路径';
    }
    if (resolved.toLowerCase() == Paths.bundledCloudflared.toLowerCase()) return '应用内下载';
    if (resolved.toLowerCase() ==
        '${Paths.cloudflaredHome}${Platform.pathSeparator}cloudflared.exe'.toLowerCase()) {
      return '~/.cloudflared';
    }
    return '系统 PATH';
  }

  static Future<String?> version(String? path) async {
    if (path == null) return null;
    final cached = _versionCache[path];
    if (cached != null) return cached;
    final result = await runCli(path, ['--version'], timeout: const Duration(seconds: 10));
    if (!result.ok) return null;
    final match = RegExp(r'cloudflared version (\S+)').firstMatch(result.output);
    final version = match?.group(1);
    if (version != null) _versionCache[path] = version;
    return version;
  }

  static Future<CloudflaredStatus> inspect(AppSettings settings) async {
    final path = resolve(settings);
    final ver = await version(path);
    return CloudflaredStatus(path, ver, sourceLabel(settings, path));
  }

  static Future<String> download({
    void Function(double progress)? onProgress,
  }) async {
    final client = http.Client();
    try {
      final releaseResponse = await client.get(
        Uri.parse('https://api.github.com/repos/cloudflare/cloudflared/releases/latest'),
        headers: {'Accept': 'application/vnd.github+json', 'User-Agent': 'TunnelDeck'},
      );
      if (releaseResponse.statusCode != 200) {
        throw Exception('获取版本信息失败 (HTTP ${releaseResponse.statusCode})');
      }
      final release = jsonDecode(releaseResponse.body) as Map<String, dynamic>;
      final assets = (release['assets'] as List).cast<Map<String, dynamic>>();
      final asset = assets.firstWhere(
        (a) {
          final name = (a['name'] as String).toLowerCase();
          return name.endsWith('windows-amd64.exe');
        },
        orElse: () => throw Exception('发布列表中找不到 windows-amd64 版本'),
      );
      final url = asset['browser_download_url'] as String;
      final expected = (asset['size'] as num?)?.toInt() ?? 0;

      final request = http.Request('GET', Uri.parse(url));
      request.headers['User-Agent'] = 'TunnelDeck';
      final response = await client.send(request);
      if (response.statusCode != 200) {
        throw Exception('下载失败 (HTTP ${response.statusCode})');
      }

      final dir = Directory(File(Paths.bundledCloudflared).parent.path);
      dir.createSync(recursive: true);
      final tempFile = File('${Paths.bundledCloudflared}.download');
      final sink = tempFile.openWrite();
      var received = 0;
      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (expected > 0) onProgress?.call(received / expected);
      }
      await sink.flush();
      await sink.close();

      if (expected > 0 && received < expected) {
        tempFile.deleteSync();
        throw Exception('下载不完整：$received / $expected 字节');
      }

      final target = File(Paths.bundledCloudflared);
      if (target.existsSync()) target.deleteSync();
      tempFile.renameSync(target.path);
      onProgress?.call(1);
      _versionCache.remove(target.path);
      Log.info('cloudflared', '已下载 ${release['tag_name']} → ${target.path}');
      return target.path;
    } finally {
      client.close();
    }
  }

  static Future<bool> login(String cloudflaredPath) async {
    final result = await runCli(
      cloudflaredPath,
      ['tunnel', 'login'],
      timeout: const Duration(minutes: 5),
    );
    return result.ok && File(Paths.certFile).existsSync();
  }
}
