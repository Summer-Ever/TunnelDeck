import 'dart:io';

import 'package:yaml/yaml.dart';

import 'models.dart';

class ParsedConfig {
  String? tunnel;
  String? credentialsFile;
  List<TunnelRoute> routes = [];
  String catchAll = 'http_status:404';
  Map<String, dynamic> extraTop = {};
}

class ConfigException implements Exception {
  ConfigException(this.message);
  final String message;
  @override
  String toString() => message;
}

ParsedConfig readConfig(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    throw ConfigException('配置文件不存在：$path');
  }
  final dynamic doc;
  try {
    doc = loadYaml(file.readAsStringSync());
  } catch (e) {
    throw ConfigException('YAML 解析失败：$e');
  }
  final parsed = ParsedConfig();
  if (doc is! Map) return parsed;

  parsed.tunnel = doc['tunnel']?.toString();
  parsed.credentialsFile = doc['credentials-file']?.toString();

  final ingress = doc['ingress'];
  if (ingress is List) {
    for (final item in ingress) {
      if (item is! Map) continue;
      final hostname = item['hostname']?.toString() ?? '';
      final service = item['service']?.toString() ?? '';
      if (hostname.isNotEmpty) {
        final extra = <String, dynamic>{};
        for (final entry in item.entries) {
          final key = entry.key.toString();
          if (key == 'hostname' || key == 'service' || key == 'path') continue;
          if (_isScalar(entry.value)) extra[key] = entry.value;
        }
        parsed.routes.add(TunnelRoute(
          hostname: hostname,
          service: service,
          path: item['path']?.toString(),
          extra: extra,
        ));
      } else if (service.isNotEmpty) {
        parsed.catchAll = service;
      }
    }
  }

  for (final entry in doc.entries) {
    final key = entry.key.toString();
    if (key == 'tunnel' || key == 'credentials-file' || key == 'ingress') continue;
    if (_isScalar(entry.value)) parsed.extraTop[key] = entry.value;
  }
  return parsed;
}

void writeConfig(
  String path, {
  required String tunnel,
  String? credentialsFile,
  required List<TunnelRoute> routes,
  Map<String, dynamic> extraTop = const {},
  String catchAll = 'http_status:404',
}) {
  final buffer = StringBuffer()
    ..writeln('# 由 TunnelDeck 生成 · https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/')
    ..writeln('tunnel: $tunnel');
  if (credentialsFile != null && credentialsFile.isNotEmpty) {
    buffer.writeln('credentials-file: ${_scalar(credentialsFile)}');
  }
  for (final entry in extraTop.entries) {
    buffer.writeln('${entry.key}: ${_scalar(entry.value)}');
  }
  buffer
    ..writeln()
    ..writeln('ingress:');
  for (final route in routes) {
    buffer.writeln('  - hostname: ${_scalar(route.hostname)}');
    if (route.path != null && route.path!.isNotEmpty) {
      buffer.writeln('    path: ${_scalar(route.path!)}');
    }
    buffer.writeln('    service: ${_scalar(route.service)}');
    for (final entry in route.extra.entries) {
      buffer.writeln('    ${entry.key}: ${_scalar(entry.value)}');
    }
  }
  buffer.writeln('  - service: ${_scalar(catchAll)}');
  File(path).writeAsStringSync(buffer.toString());
}

String _scalar(Object? value) {
  if (value == null) return 'null';
  if (value is num || value is bool) return value.toString();
  final text = value.toString();
  if (text.isEmpty) return '""';
  final needsQuote =
      RegExp(r'''^[\s\-?:,\[\]{}#&*!|>'"%@`]|[:#]\s|\s$''').hasMatch(text) ||
          text.contains('\n') ||
          text == 'true' ||
          text == 'false' ||
          text == 'null' ||
          num.tryParse(text) != null;
  if (!needsQuote) return text;
  return '"${text.replaceAll('\\', '\\\\').replaceAll('"', '\\"')}"';
}

bool _isScalar(Object? value) =>
    value == null || value is String || value is num || value is bool;
