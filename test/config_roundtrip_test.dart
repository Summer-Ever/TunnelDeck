import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tunnel_deck/src/core/models.dart';
import 'package:tunnel_deck/src/core/yaml_config.dart';

void main() {
  test('配置可往返读写并保留额外字段', () {
    final dir = Directory.systemTemp.createTempSync('tunneldeck_test');
    final path = '${dir.path}${Platform.pathSeparator}test.yml';
    try {
      writeConfig(
        path,
        tunnel: '4d48428e-6f48-4c53-a171-042ca7a18e96',
        credentialsFile: r'C:\Users\me\.cloudflared\4d48.json',
        routes: [
          TunnelRoute(hostname: 'app.example.com', service: 'http://localhost:8080'),
          TunnelRoute(
            hostname: 'api.example.com',
            service: 'https://localhost:8443',
            path: '/v1',
            extra: {'httpHostHeader': 'internal.local'},
          ),
        ],
        extraTop: {'metrics': 'localhost:20241'},
      );

      final parsed = readConfig(path);
      expect(parsed.tunnel, '4d48428e-6f48-4c53-a171-042ca7a18e96');
      expect(parsed.credentialsFile, r'C:\Users\me\.cloudflared\4d48.json');
      expect(parsed.routes.length, 2);
      expect(parsed.routes[0].hostname, 'app.example.com');
      expect(parsed.routes[0].service, 'http://localhost:8080');
      expect(parsed.routes[1].path, '/v1');
      expect(parsed.catchAll, 'http_status:404');
      expect(parsed.extraTop['metrics'], 'localhost:20241');
    } finally {
      dir.deleteSync(recursive: true);
    }
  });
}
