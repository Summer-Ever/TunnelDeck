import 'dart:async';

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../core/installer.dart';
import '../core/models.dart';
import '../core/tunnel_manager.dart';
import 'app_actions.dart';
import 'dialogs.dart';
import 'kit.dart';
import 'settings_page.dart';
import 'theme.dart';
import 'tunnels_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.manager,
    required this.settings,
    this.startUninstall = false,
  });

  final TunnelManager manager;
  final AppSettings settings;
  final bool startUninstall;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WindowListener {
  int _page = 0;
  bool _maximized = false;
  bool _uninstallHandled = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    windowManager.isMaximized().then((value) {
      if (mounted) setState(() => _maximized = value);
    });
    if (widget.startUninstall) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _handleUninstall());
    }
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  Future<void> _handleUninstall() async {
    if (_uninstallHandled || !mounted) return;
    _uninstallHandled = true;
    final purge = await showUninstallDialog(context);
    if (purge == null) {
      if (mounted) setState(() => _page = 1);
      return;
    }
    try {
      await Installer.uninstall(
        purgeData: purge,
        stopAll: () async {
          for (final tunnel in widget.manager.tunnels.where((t) => t.running).toList()) {
            await widget.manager.stop(tunnel.id);
          }
        },
      );
      await AppActions.quit(manager: widget.manager, confirm: false);
    } catch (e) {
      if (!mounted) return;
      showToast(context, e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  @override
  void onWindowClose() async {
    if (widget.settings.closeToTray) {
      await windowManager.hide();
    } else {
      await AppActions.quit(manager: widget.manager);
    }
  }

  @override
  void onWindowMaximize() {
    if (mounted) setState(() => _maximized = true);
  }

  @override
  void onWindowUnmaximize() {
    if (mounted) setState(() => _maximized = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AnimatedBuilder(
      animation: widget.manager,
      builder: (context, _) => Scaffold(
        backgroundColor: c.bg,
        body: Column(
          children: [
            _buildTitleBar(),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSidebar(),
                  Expanded(
                    child: ColoredBox(
                      color: c.bg,
                      child: IndexedStack(
                        index: _page,
                        children: [
                          TunnelsPage(
                            manager: widget.manager,
                            onOpenSettings: () => setState(() => _page = 1),
                          ),
                          SettingsPage(
                            manager: widget.manager,
                            settings: widget.settings,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTitleBar() {
    final c = context.c;
    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: c.bg,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: DragToMoveArea(
              child: Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Row(
                  children: [
                    Image.asset('assets/icon_256.png', width: 16, height: 16),
                    const SizedBox(width: 8),
                    Text(
                      'TunnelDeck',
                      style: TextStyle(
                        color: c.text,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          _CaptionButton(
            icon: Icons.remove_rounded,
            tooltip: '最小化',
            onPressed: () => windowManager.minimize(),
          ),
          _CaptionButton(
            icon: _maximized ? Icons.filter_none_rounded : Icons.crop_square_rounded,
            iconSize: 11.5,
            tooltip: _maximized ? '还原' : '最大化',
            onPressed: () async {
              if (_maximized) {
                await windowManager.unmaximize();
              } else {
                await windowManager.maximize();
              }
            },
          ),
          _CaptionButton(
            icon: Icons.close_rounded,
            tooltip: '关闭',
            close: true,
            onPressed: () => windowManager.close(),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar() {
    final c = context.c;
    return Container(
      width: 200,
      decoration: BoxDecoration(
        color: c.panel,
        border: Border(right: BorderSide(color: c.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: c.border),
                  ),
                  child: Image.asset('assets/icon_256.png'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('TunnelDeck',
                          style: TextStyle(
                              color: c.text,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1.2)),
                      const SizedBox(height: 2),
                      Text('本地隧道管理',
                          style: TextStyle(
                              color: c.textFaint, fontSize: 10.5, height: 1.2)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              children: [
                _NavItem(
                  icon: Icons.hub_outlined,
                  label: '隧道',
                  selected: _page == 0,
                  badge: widget.manager.runningCount > 0
                      ? '${widget.manager.runningCount}'
                      : null,
                  onTap: () => setState(() => _page = 0),
                ),
                const SizedBox(height: 2),
                _NavItem(
                  icon: Icons.settings_outlined,
                  label: '设置',
                  selected: _page == 1,
                  onTap: () => setState(() => _page = 1),
                ),
              ],
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child: _RuntimeChip(
              manager: widget.manager,
              onTap: () => setState(() => _page = 1),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
            child: Text(
              'v1.0.0',
              style: TextStyle(color: c.textFaint, fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }
}

class _RuntimeChip extends StatelessWidget {
  const _RuntimeChip({required this.manager, required this.onTap});

  final TunnelManager manager;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ready = manager.cloudflaredReady;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: ready ? c.green : c.red,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  ready ? 'cloudflared ${manager.cloudflaredVersion ?? ''}' : '未找到 cloudflared',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: ready ? c.textMuted : c.red,
                      fontSize: 10.8,
                      height: 1.2),
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 14, color: c.textFaint),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final selected = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: selected
                ? c.accentSoft
                : (_hover ? c.hover : Colors.transparent),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Row(
            children: [
              Icon(
                widget.icon,
                size: 15.5,
                color: selected ? c.accent : c.textMuted,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  widget.label,
                  style: TextStyle(
                    color: selected ? c.text : c.textMuted,
                    fontSize: 12.3,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    height: 1.2,
                  ),
                ),
              ),
              if (widget.badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: c.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    widget.badge!,
                    style: TextStyle(
                        color: c.accent,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        height: 1.2),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CaptionButton extends StatefulWidget {
  const _CaptionButton({
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.close = false,
    this.iconSize = 13,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;
  final bool close;
  final double iconSize;

  @override
  State<_CaptionButton> createState() => _CaptionButtonState();
}

class _CaptionButtonState extends State<_CaptionButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final child = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          width: 44,
          height: 42,
          color: _hover
              ? (widget.close ? const Color(0xFFD13438) : c.hover)
              : Colors.transparent,
          child: Icon(
            widget.icon,
            size: widget.iconSize,
            color: _hover ? (widget.close ? Colors.white : c.text) : c.textMuted,
          ),
        ),
      ),
    );
    if (widget.tooltip == null) return child;
    return Tooltip(message: widget.tooltip!, child: child);
  }
}
