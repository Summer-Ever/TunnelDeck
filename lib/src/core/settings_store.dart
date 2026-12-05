import 'dart:convert';
import 'dart:io';

import 'logger.dart';
import 'models.dart';
import 'paths.dart';

class SettingsStore {
  static AppSettings load() {
    try {
      final file = File(Paths.settingsFile);
      if (!file.existsSync()) return AppSettings();
      final json = jsonDecode(file.readAsStringSync());
      if (json is Map<String, dynamic>) return AppSettings.fromJson(json);
    } catch (e, s) {
      Log.error('settings', e, s);
    }
    return AppSettings();
  }

  static void save(AppSettings settings) {
    try {
      File(Paths.settingsFile)
          .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(settings.toJson()));
    } catch (e, s) {
      Log.error('settings', e, s);
    }
  }
}

class MetaStore {
  static List<ManagedMeta> load() {
    try {
      final file = File(Paths.metaFile);
      if (!file.existsSync()) return [];
      final json = jsonDecode(file.readAsStringSync());
      if (json is! List) return [];
      return [
        for (final item in json)
          if (item is Map<String, dynamic>) ManagedMeta.fromJson(item),
      ];
    } catch (e, s) {
      Log.error('meta', e, s);
      return [];
    }
  }

  static void save(List<ManagedMeta> metas) {
    try {
      File(Paths.metaFile).writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert([for (final m in metas) m.toJson()]));
    } catch (e, s) {
      Log.error('meta', e, s);
    }
  }
}
