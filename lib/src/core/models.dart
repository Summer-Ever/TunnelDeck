import 'dart:io';

class TunnelRoute {
  TunnelRoute({
    required this.hostname,
    required this.service,
    this.path,
    Map<String, dynamic>? extra,
  }) : extra = extra ?? {};

  String hostname;
  String service;
  String? path;
  final Map<String, dynamic> extra;

  Map<String, dynamic> toJson() => {
        'hostname': hostname,
        'service': service,
        if (path != null && path!.isNotEmpty) 'path': path,
      };
}

class TunnelInfo {
  TunnelInfo({
    required this.id,
    required this.name,
    required this.configPath,
    required this.managed,
    this.uuid,
    this.credentialsFile,
    List<TunnelRoute>? routes,
    this.autoStart = false,
  }) : routes = routes ?? [];

  final String id;
  String name;
  String? uuid;
  final String configPath;
  String? credentialsFile;
  final bool managed;
  List<TunnelRoute> routes;
  bool autoStart;

  Process? process;
  DateTime? startedAt;
  String? lastError;
  int remoteConnections = 0;

  bool get running => process != null;
  int get pid => process?.pid ?? 0;
}

class AppSettings {
  AppSettings();

  String? cloudflaredPath;
  bool closeToTray = true;
  bool startTunnelsOnLaunch = false;
  String themeMode = 'light';
  Map<String, bool> tunnelAutoStart = {};

  Map<String, dynamic> toJson() => {
        'cloudflaredPath': cloudflaredPath,
        'closeToTray': closeToTray,
        'startTunnelsOnLaunch': startTunnelsOnLaunch,
        'themeMode': themeMode,
        'tunnelAutoStart': tunnelAutoStart,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final s = AppSettings();
    s.cloudflaredPath = json['cloudflaredPath'] as String?;
    s.closeToTray = json['closeToTray'] as bool? ?? true;
    s.startTunnelsOnLaunch = json['startTunnelsOnLaunch'] as bool? ?? false;
    s.themeMode = json['themeMode'] as String? ?? 'light';
    final auto = json['tunnelAutoStart'];
    if (auto is Map) {
      s.tunnelAutoStart = {
        for (final e in auto.entries) e.key.toString(): e.value == true,
      };
    }
    return s;
  }
}

class ManagedMeta {
  ManagedMeta({
    required this.id,
    required this.name,
    required this.uuid,
    required this.configFile,
    this.autoStart = false,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  String name;
  String uuid;
  String configFile;
  bool autoStart;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'uuid': uuid,
        'configFile': configFile,
        'autoStart': autoStart,
        'createdAt': createdAt.toIso8601String(),
      };

  factory ManagedMeta.fromJson(Map<String, dynamic> json) => ManagedMeta(
        id: json['id'] as String,
        name: json['name'] as String? ?? json['id'] as String,
        uuid: json['uuid'] as String? ?? '',
        configFile: json['configFile'] as String,
        autoStart: json['autoStart'] == true,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}
