import 'dart:async';

import 'package:tray_manager/tray_manager.dart';

import '../core/autostart.dart';
import '../core/logger.dart';
import '../core/models.dart';
import '../core/tunnel_manager.dart';
import 'app_actions.dart';
import 'kit.dart';

class TrayService with TrayListener {
  TrayService(this.manager);

  final TunnelManager manager;
  String _signature = '';
  bool _rebuilding = false;
  bool _pendingRebuild = false;

  Future<void> init() async {
    await trayManager.setIcon('assets/icon.ico');
    await trayManager.setToolTip('TunnelDeck');
    trayManager.addListener(this);
    manager.addListener(_onManagerChanged);
    await rebuildMenu();
  }

  void _onManagerChanged() {
    final signature = manager.tunnels.map((t) => '${t.id}:${t.running}').join('|');
    if (signature == _signature) return;
    _signature = signature;
    unawaited(_updateTooltip());
    unawaited(rebuildMenu());
  }

  Future<void> _updateTooltip() async {
    await trayManager.setToolTip(
      'TunnelDeck · ${manager.runningCount}/${manager.tunnels.length} 运行中',
    );
  }

  Future<void> rebuildMenu() async {
    if (_rebuilding) {
      _pendingRebuild = true;
      return;
    }
    _rebuilding = true;
    try {
      final autostart = await Autostart.isEnabled();
      final items = <MenuItem>[
        MenuItem(key: 'show', label: '打开控制面板'),
        MenuItem.separator(),
      ];
      if (manager.tunnels.isEmpty) {
        items.add(MenuItem(key: 'empty', label: '还没有隧道', disabled: true));
      } else {
        for (final tunnel in manager.tunnels) {
          items.add(MenuItem(
            key: 't:${tunnel.id}',
            label: '${tunnel.running ? '●' : '○'}  ${tunnel.name}',
            onClick: (_) => _toggleTunnel(tunnel),
          ));
        }
      }
      items
        ..add(MenuItem.separator())
        ..add(MenuItem.checkbox(
          key: 'autostart',
          label: '开机自启',
          checked: autostart,
          onClick: (_) => _toggleAutostart(autostart),
        ))
        ..add(MenuItem(key: 'quit', label: '退出 TunnelDeck', onClick: (_) => _quit()));
      await trayManager.setContextMenu(Menu(items: items));
    } catch (e, s) {
      Log.error('tray', '重建菜单失败', s);
    } finally {
      _rebuilding = false;
      if (_pendingRebuild) {
        _pendingRebuild = false;
        unawaited(rebuildMenu());
      }
    }
  }

  Future<void> _toggleTunnel(TunnelInfo tunnel) async {
    try {
      await manager.toggle(tunnel.id);
    } catch (e) {
      Log.error('tray', e);
      await AppActions.showWindow();
      final ctx = AppActions.context;
      if (ctx != null && ctx.mounted) {
        showToast(ctx, '${tunnel.name}：$e', error: true);
      }
    }
  }

  Future<void> _toggleAutostart(bool current) async {
    try {
      await Autostart.set(!current);
      await rebuildMenu();
    } catch (e) {
      Log.error('tray', e);
    }
  }

  Future<void> _quit() async {
    await AppActions.quit(manager: manager);
  }

  @override
  void onTrayIconMouseDown() {
    unawaited(AppActions.showWindow());
  }

  @override
  void onTrayIconRightMouseDown() {
    trayManager.popUpContextMenu();
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    if (menuItem.key == 'show') unawaited(AppActions.showWindow());
    if (menuItem.key == 'quit') unawaited(_quit());
  }

  void dispose() {
    manager.removeListener(_onManagerChanged);
    trayManager.removeListener(this);
  }
}
