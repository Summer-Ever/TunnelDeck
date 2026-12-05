import 'dart:io';

import 'package:flutter/material.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import '../core/single_instance.dart';
import '../core/tunnel_manager.dart';
import 'dialogs.dart';

class AppActions {
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  static BuildContext? get context => navigatorKey.currentContext;

  static Future<void> showWindow() async {
    await windowManager.show();
    if (await windowManager.isMinimized()) await windowManager.restore();
    await windowManager.focus();
  }

  static Future<void> quit({required TunnelManager manager, bool confirm = true}) async {
    final ctx = context;
    if (confirm && ctx != null) {
      final ok = await showConfirmDialog(
        ctx,
        title: '退出 TunnelDeck',
        message: '退出后，由 TunnelDeck 启动的隧道都会停止。确定要退出吗？',
        confirmText: '停止并退出',
        danger: true,
      );
      if (!ok) return;
    }
    for (final tunnel in manager.tunnels.where((t) => t.running).toList()) {
      await manager.stop(tunnel.id);
    }
    await trayManager.destroy();
    await windowManager.destroy();
    await SingleInstance.dispose();
    exit(0);
  }
}
