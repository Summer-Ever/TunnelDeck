import 'dart:async';
import 'dart:io';

import 'logger.dart';

class SingleInstance {
  static const int _port = 47821;
  static ServerSocket? _server;

  /// 返回 true 表示本进程成为主实例。
  static Future<bool> acquire({required void Function() onShow}) async {
    try {
      _server = await ServerSocket.bind(InternetAddress.loopbackIPv4, _port);
      _server!.listen((socket) {
        socket.listen(
          (data) {
            final command = String.fromCharCodes(data).trim();
            if (command == 'show') onShow();
            socket.destroy();
          },
          onError: (_) => socket.destroy(),
        );
      });
      return true;
    } on SocketException {
      await signalShow();
      return false;
    } catch (e, s) {
      Log.error('single-instance', e, s);
      return true;
    }
  }

  static Future<void> signalShow() async {
    try {
      final socket = await Socket.connect(InternetAddress.loopbackIPv4, _port,
          timeout: const Duration(seconds: 2));
      socket.write('show');
      await socket.flush();
      await socket.close();
    } catch (e) {
      Log.error('single-instance', e);
    }
  }

  static Future<void> dispose() async {
    await _server?.close();
    _server = null;
  }
}
