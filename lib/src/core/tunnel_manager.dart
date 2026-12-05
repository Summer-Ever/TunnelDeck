import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'cloudflared.dart';
import 'logger.dart';
import 'models.dart';
import 'paths.dart';
import 'process_util.dart';
import 'settings_store.dart';
import 'yaml_config.dart';

class TunnelManager extends ChangeNotifier {
  TunnelManager(this.settings);

  final AppSettings settings;
  final List<TunnelInfo> _tunnels = [];
  final Map<String, IOSink> _sinks = {};
  List<ManagedMeta> _metas = [];

  String? cloudflaredPath;
  String? cloudflaredVersion;
  String cloudflaredSource = '未找到';
  bool certExists = false;
  int externalCount = 0;
  bool initialized = false;

  Timer? _poller;
  int _tickCount = 0;
  bool _ticking = false;
  Future<void>? _initializing;

  List<TunnelInfo> get tunnels => List.unmodifiable(_tunnels);
  bool get cloudflaredReady => cloudflaredPath != null;
  int get runningCount => _tunnels.where((t) => t.running).length;
  int get routeCount => _tunnels.fold(0, (sum, t) => sum + t.routes.length);
  int get connectionCount => _tunnels.fold(0, (sum, t) => sum + t.remoteConnections);

  TunnelInfo? find(String id) {
    for (final tunnel in _tunnels) {
      if (tunnel.id == id) return tunnel;
    }
    return null;
  }

  Future<void> initialize() => _initializing ??= _initialize();

  Future<void> _initialize() async {
    Paths.ensureDirs();
    await refreshCloudflared();
    await loadTunnels();
    certExists = File(Paths.certFile).existsSync();
    _poller = Timer.periodic(const Duration(seconds: 3), (_) => _tick());
    initialized = true;
    notifyListeners();
    await _refreshExternal();
    if (settings.startTunnelsOnLaunch) {
      for (final tunnel in _tunnels.where((t) => t.autoStart)) {
        unawaited(start(tunnel.id).catchError((Object e) {
          Log.error('tunnel', '自启动失败 ${tunnel.name}: $e');
        }));
      }
    }
  }

  Future<void> refreshCloudflared() async {
    cloudflaredPath = Cloudflared.resolve(settings);
    cloudflaredSource = Cloudflared.sourceLabel(settings, cloudflaredPath);
    cloudflaredVersion = await Cloudflared.version(cloudflaredPath);
    notifyListeners();
  }

  Future<void> setCloudflaredPath(String? path) async {
    settings.cloudflaredPath = path;
    SettingsStore.save(settings);
    await refreshCloudflared();
  }

  Future<void> downloadCloudflared(void Function(double progress) onProgress) async {
    final path = await Cloudflared.download(onProgress: onProgress);
    settings.cloudflaredPath = path;
    SettingsStore.save(settings);
    await refreshCloudflared();
  }

  Future<bool> login() async {
    final cf = cloudflaredPath;
    if (cf == null) throw Exception('未找到 cloudflared，请先下载或在设置中指定路径');
    final ok = await Cloudflared.login(cf);
    certExists = File(Paths.certFile).existsSync();
    notifyListeners();
    return ok;
  }

  Future<void> loadTunnels() async {
    final processes = {for (final t in _tunnels) t.id: t.process};
    final errors = {for (final t in _tunnels) t.id: t.lastError};

    _tunnels.clear();
    _metas = MetaStore.load();

    final metas = <ManagedMeta>[];
    for (final meta in _metas) {
      if (!File(meta.configFile).existsSync()) continue;
      metas.add(meta);
      _tunnels.add(_buildManaged(meta, processes[meta.id], errors[meta.id]));
    }

    final dir = Directory(Paths.tunnelsDir);
    if (dir.existsSync()) {
      for (final file in dir.listSync().whereType<File>()) {
        if (!file.path.toLowerCase().endsWith('.yml')) continue;
        if (metas.any((m) => _samePath(m.configFile, file.path))) continue;
        final name = _baseName(file.path);
        final meta = ManagedMeta(
          id: name,
          name: name,
          uuid: _readUuid(file.path),
          configFile: file.path,
        );
        metas.add(meta);
        _tunnels.add(_buildManaged(meta, null, null));
      }
    }
    _metas = metas;
    MetaStore.save(_metas);

    if (File(Paths.legacyConfig).existsSync()) {
      _tunnels.add(_buildLegacy(processes['legacy'], errors['legacy']));
    }
    notifyListeners();
  }

  TunnelInfo _buildManaged(ManagedMeta meta, Process? process, String? lastError) {
    final info = TunnelInfo(
      id: meta.id,
      name: meta.name,
      configPath: meta.configFile,
      managed: true,
      uuid: meta.uuid,
      autoStart: meta.autoStart,
    );
    try {
      final parsed = readConfig(meta.configFile);
      info.routes = parsed.routes;
      info.credentialsFile = parsed.credentialsFile;
      if (info.uuid == null || info.uuid!.isEmpty) info.uuid = parsed.tunnel;
    } catch (e) {
      info.lastError = '配置读取失败：$e';
    }
    info.process = process;
    if (lastError != null && info.lastError == null) info.lastError = lastError;
    return info;
  }

  TunnelInfo _buildLegacy(Process? process, String? lastError) {
    final info = TunnelInfo(
      id: 'legacy',
      name: '默认配置',
      configPath: Paths.legacyConfig,
      managed: false,
      autoStart: settings.tunnelAutoStart['legacy'] ?? false,
    );
    try {
      final parsed = readConfig(Paths.legacyConfig);
      info.routes = parsed.routes;
      info.credentialsFile = parsed.credentialsFile;
      info.uuid = parsed.tunnel;
    } catch (e) {
      info.lastError = '配置读取失败：$e';
    }
    info.process = process;
    if (lastError != null && info.lastError == null) info.lastError = lastError;
    return info;
  }

  Future<void> start(String id) async {
    final tunnel = find(id);
    if (tunnel == null) throw Exception('隧道不存在');
    if (tunnel.running) return;

    final cf = cloudflaredPath ?? Cloudflared.resolve(settings);
    if (cf == null) throw Exception('未找到 cloudflared，请先在设置中下载');
    if (!File(tunnel.configPath).existsSync()) {
      throw Exception('配置文件不存在：${tunnel.configPath}');
    }

    final logFile = File(_logPath(id));
    if (logFile.existsSync() && logFile.lengthSync() > 4 * 1024 * 1024) {
      try {
        logFile.renameSync('${logFile.path}.1');
      } catch (_) {
        try {
          logFile.deleteSync();
        } catch (_) {}
      }
    }
    final sink = logFile.openWrite(mode: FileMode.append);
    _sinks[id] = sink;

    try {
      final process = await Process.start(
        cf,
        ['tunnel', '--config', tunnel.configPath, '--no-autoupdate', 'run'],
        runInShell: false,
      );
      tunnel
        ..process = process
        ..startedAt = DateTime.now()
        ..lastError = null;
      sink.writeln('--- ${DateTime.now().toIso8601String()} 启动 · PID ${process.pid} ---');
      _pipe(process.stdout, sink, tunnel, false);
      _pipe(process.stderr, sink, tunnel, true);
      unawaited(process.exitCode.then((code) => _onProcessExit(tunnel, code)));
      notifyListeners();

      await Future<void>.delayed(const Duration(milliseconds: 1200));
      if (tunnel.process?.pid == process.pid) {
        notifyListeners();
      }
    } catch (e, s) {
      Log.error('tunnel', '启动失败 $id', s);
      _closeSink(id);
      tunnel
        ..process = null
        ..lastError = '启动失败：$e';
      notifyListeners();
      throw Exception('启动失败：$e');
    }
  }

  Future<void> stop(String id) async {
    final tunnel = find(id);
    if (tunnel == null) return;
    final process = tunnel.process;
    if (process == null) return;
    await killTree(process.pid);
    try {
      process.kill();
    } catch (_) {}
    tunnel
      ..process = null
      ..startedAt = null;
    _closeSink(id);
    notifyListeners();
  }

  Future<void> toggle(String id) async {
    final tunnel = find(id);
    if (tunnel == null) return;
    if (tunnel.running) {
      await stop(id);
    } else {
      await start(id);
    }
  }

  void _pipe(Stream<List<int>> stream, IOSink sink, TunnelInfo tunnel, bool isError) {
    stream.transform(utf8.decoder).transform(const LineSplitter()).listen(
      (line) {
        try {
          sink.writeln(line);
        } catch (_) {}
        if (line.contains('Registered tunnel connection')) {
          if (tunnel.lastError != null) {
            tunnel.lastError = null;
            notifyListeners();
          }
          return;
        }
        final error = _fatalError(line);
        if (error != null) {
          tunnel.lastError = error;
          notifyListeners();
        }
      },
      onError: (Object _) {},
      cancelOnError: false,
    );
  }

  String? _fatalError(String line) {
    final lower = line.toLowerCase();
    const patterns = [
      'failed to run tunnel',
      'failed to start tunnel',
      'failed to create tunnel',
      'failed to parse',
      'failed to read config',
      'failed to load config',
      'unable to determine default configuration',
      'cannot determine tunnel id',
      'no tunnel credentials',
      'credentials file not found',
      'tunnel not found',
      'could not find tunnel',
      'is not a valid tunnel',
      'unauthorized',
      'invalid ingress',
      'error validating ingress',
      'cert.pem not found',
    ];
    if (!patterns.any(lower.contains)) return null;
    final text = line.replaceFirst(
      RegExp(r'^\d{4}-\d{2}-\d{2}T\S+\s+(?:ERR|WRN|INF|DBG)\s+'),
      '',
    );
    return text.length > 240 ? '${text.substring(0, 240)}…' : text;
  }

  void _onProcessExit(TunnelInfo tunnel, int code) {
    tunnel
      ..process = null
      ..startedAt = null;
    final sink = _sinks.remove(tunnel.id);
    if (sink != null) {
      try {
        sink.writeln('--- 进程退出 · code $code · ${DateTime.now().toIso8601String()} ---');
        sink.flush().whenComplete(() => sink.close());
      } catch (_) {}
    }
    if (code != 0 && tunnel.lastError == null) {
      tunnel.lastError = '进程意外退出（代码 $code）';
    }
    notifyListeners();
  }

  Future<String?> validateConfig(String path) async {
    final cf = cloudflaredPath;
    if (cf == null) return '未找到 cloudflared';
    final result = await runCli(
      cf,
      ['--config', path, 'tunnel', 'ingress', 'validate'],
      timeout: const Duration(seconds: 30),
    );
    return result.ok ? null : result.output;
  }

  Future<void> create({
    required String name,
    required List<TunnelRoute> routes,
    bool routeDns = true,
  }) async {
    final cf = cloudflaredPath;
    if (cf == null) throw Exception('未找到 cloudflared，请先在设置中下载');
    if (!RegExp(r'^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$').hasMatch(name)) {
      throw Exception('名称只能包含小写字母、数字与中划线，且以字母或数字开头结尾');
    }
    if (name == 'legacy') throw Exception('"legacy" 是保留名称');
    if (_tunnels.any((t) => t.id == name)) throw Exception('已存在同名隧道');
    if (routes.isEmpty) throw Exception('至少需要一条域名路由');
    for (final route in routes) {
      if (route.hostname.trim().isEmpty) throw Exception('域名不能为空');
      if (!route.service.trim().startsWith('http')) {
        throw Exception('服务地址应以 http:// 或 https:// 开头');
      }
    }
    if (!File(Paths.certFile).existsSync()) {
      throw Exception('尚未登录 Cloudflare，请先在设置中点击「登录 Cloudflare」');
    }

    final createResult = await runCli(cf, ['tunnel', 'create', name],
        timeout: const Duration(seconds: 90));
    if (!createResult.ok) throw Exception('创建失败：${createResult.output}');
    final uuid = RegExp(r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}')
        .firstMatch(createResult.output)
        ?.group(0);
    if (uuid == null) throw Exception('无法解析隧道 ID：${createResult.output}');

    final configPath = '${Paths.tunnelsDir}${Platform.pathSeparator}$name.yml';
    final credentials = '${Paths.cloudflaredHome}${Platform.pathSeparator}$uuid.json';

    try {
      writeConfig(configPath,
          tunnel: uuid, credentialsFile: credentials, routes: routes);
      final error = await validateConfig(configPath);
      if (error != null) throw Exception('配置校验失败：$error');

      if (routeDns) {
        for (final route in routes) {
          final dns = await runCli(cf, ['tunnel', 'route', 'dns', name, route.hostname],
              timeout: const Duration(seconds: 60));
          if (!dns.ok && !dns.output.toLowerCase().contains('already exists')) {
            Log.error('dns', '${route.hostname}: ${dns.output}');
          }
        }
      }

      _metas.add(ManagedMeta(
        id: name,
        name: name,
        uuid: uuid,
        configFile: configPath,
      ));
      MetaStore.save(_metas);
      await loadTunnels();
    } catch (e) {
      try {
        final file = File(configPath);
        if (file.existsSync()) file.deleteSync();
      } catch (_) {}
      await runCli(cf, ['tunnel', 'delete', '-f', uuid],
          timeout: const Duration(seconds: 60));
      rethrow;
    }
  }

  Future<void> update(String id, {required List<TunnelRoute> routes}) async {
    final tunnel = find(id);
    if (tunnel == null) throw Exception('隧道不存在');
    if (routes.isEmpty) throw Exception('至少需要一条域名路由');
    for (final route in routes) {
      if (route.hostname.trim().isEmpty) throw Exception('域名不能为空');
      if (!route.service.trim().startsWith('http')) {
        throw Exception('服务地址应以 http:// 或 https:// 开头');
      }
    }

    final wasRunning = tunnel.running;
    if (wasRunning) await stop(id);

    final parsed = readConfig(tunnel.configPath);
    final tempPath = '${tunnel.configPath}.tmp';
    writeConfig(
      tempPath,
      tunnel: tunnel.uuid ?? parsed.tunnel ?? '',
      credentialsFile: tunnel.credentialsFile ?? parsed.credentialsFile,
      routes: routes,
      extraTop: parsed.extraTop,
      catchAll: parsed.catchAll,
    );
    final error = await validateConfig(tempPath);
    if (error != null) {
      try {
        File(tempPath).deleteSync();
      } catch (_) {}
      if (wasRunning) await start(id);
      throw Exception('配置校验失败：$error');
    }

    final target = File(tunnel.configPath);
    try {
      if (target.existsSync()) {
        target.copySync('${target.path}.bak');
        target.deleteSync();
      }
      File(tempPath).renameSync(target.path);
    } catch (e) {
      if (wasRunning) await start(id);
      throw Exception('写入配置失败：$e');
    }

    await loadTunnels();
    if (wasRunning) await start(id);
  }

  Future<void> delete(String id, {bool removeRemote = false}) async {
    final tunnel = find(id);
    if (tunnel == null) throw Exception('隧道不存在');
    if (!tunnel.managed) throw Exception('默认配置不可删除，可在设置中打开其所在目录手动处理');

    if (tunnel.running) await stop(id);

    if (removeRemote && tunnel.uuid != null && tunnel.uuid!.isNotEmpty) {
      final cf = cloudflaredPath;
      if (cf != null) {
        final result = await runCli(cf, ['tunnel', 'delete', '-f', tunnel.uuid!],
            timeout: const Duration(seconds: 60));
        if (!result.ok) throw Exception('云端删除失败：${result.output}');
      }
    }

    try {
      final file = File(tunnel.configPath);
      if (file.existsSync()) file.deleteSync();
    } catch (_) {}
    try {
      final log = File(_logPath(id));
      if (log.existsSync()) log.deleteSync();
    } catch (_) {}

    _metas.removeWhere((m) => m.id == id);
    MetaStore.save(_metas);
    settings.tunnelAutoStart.remove(id);
    SettingsStore.save(settings);
    await loadTunnels();
  }

  Future<void> setAutoStart(String id, bool value) async {
    final tunnel = find(id);
    if (tunnel == null) return;
    tunnel.autoStart = value;
    final index = _metas.indexWhere((m) => m.id == id);
    if (index >= 0) {
      _metas[index].autoStart = value;
      MetaStore.save(_metas);
    }
    settings.tunnelAutoStart[id] = value;
    SettingsStore.save(settings);
    notifyListeners();
  }

  String readLog(String id, {int maxLines = 500}) {
    final file = File(_logPath(id));
    if (!file.existsSync()) return '';
    try {
      final lines = file.readAsLinesSync();
      if (lines.length <= maxLines) return lines.join('\n');
      return lines.sublist(lines.length - maxLines).join('\n');
    } catch (_) {
      return '';
    }
  }

  void clearLog(String id) {
    final file = File(_logPath(id));
    try {
      if (file.existsSync()) file.deleteSync();
      notifyListeners();
    } catch (e) {
      Log.error('log', e);
    }
  }

  Map<String, String> infoOf(String id) {
    final tunnel = find(id);
    if (tunnel == null) return {};
    final startedAt = tunnel.startedAt;
    return {
      '名称': tunnel.name,
      'ID': tunnel.uuid?.isNotEmpty == true ? tunnel.uuid! : '—',
      '类型': tunnel.managed ? 'TunnelDeck 托管' : '本地默认配置',
      '状态': tunnel.running
          ? '运行中（PID ${tunnel.pid}）'
          : '已停止',
      '启动时间': startedAt == null ? '—' : _formatTime(startedAt),
      '云端连接': '${tunnel.remoteConnections} 条',
      '配置文件': tunnel.configPath,
      '凭据文件': tunnel.credentialsFile ?? '—',
      '日志文件': _logPath(id),
    };
  }

  Future<void> _tick() async {
    if (_ticking) return;
    _ticking = true;
    try {
      _tickCount++;
      final cert = File(Paths.certFile).existsSync();
      if (cert != certExists) {
        certExists = cert;
        notifyListeners();
      }
      if (_tickCount % 2 == 0) await _refreshExternal();
      if (_tickCount % 10 == 0) await refreshCloudflared();
      if (_tickCount % 4 == 0) await _resolveRemote();
    } finally {
      _ticking = false;
    }
  }

  Future<void> _refreshExternal() async {
    try {
      final pids = await listCloudflaredPids();
      final owned = <int>{
        for (final tunnel in _tunnels)
          if (tunnel.process != null) tunnel.process!.pid,
      };
      final count = pids.difference(owned).length;
      if (count != externalCount) {
        externalCount = count;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _resolveRemote() async {
    final cf = cloudflaredPath;
    if (cf == null) return;
    final result = await runCli(cf, ['tunnel', 'list', '--output', 'json'],
        timeout: const Duration(seconds: 15));
    if (!result.ok) return;
    try {
      final decoded = jsonDecode(result.stdout);
      if (decoded is! List) return;
      final byId = <String, Map>{
        for (final item in decoded)
          if (item is Map && item['id'] != null) item['id'].toString(): item,
      };
      var changed = false;
      for (final tunnel in _tunnels) {
        final uuid = tunnel.uuid;
        if (uuid == null || uuid.isEmpty) continue;
        final remote = byId[uuid];
        if (remote == null) continue;
        final connections = remote['connections'];
        final count = connections is List ? connections.length : 0;
        if (count != tunnel.remoteConnections) {
          tunnel.remoteConnections = count;
          changed = true;
        }
      }
      if (changed) notifyListeners();
    } catch (_) {}
  }

  String _logPath(String id) =>
      '${Paths.logsDir}${Platform.pathSeparator}$id.log';

  void _closeSink(String id) {
    final sink = _sinks.remove(id);
    if (sink == null) return;
    try {
      sink.flush().whenComplete(() => sink.close());
    } catch (_) {}
  }

  String _readUuid(String path) {
    try {
      return readConfig(path).tunnel ?? '';
    } catch (_) {
      return '';
    }
  }

  String _baseName(String path) {
    final name = path.split(Platform.pathSeparator).last;
    return name.toLowerCase().endsWith('.yml')
        ? name.substring(0, name.length - 4)
        : name;
  }

  bool _samePath(String a, String b) =>
      a.replaceAll('/', '\\').toLowerCase() == b.replaceAll('/', '\\').toLowerCase();

  String _formatTime(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
  }

  @override
  void dispose() {
    _poller?.cancel();
    for (final sink in _sinks.values) {
      try {
        sink.close();
      } catch (_) {}
    }
    _sinks.clear();
    super.dispose();
  }
}
