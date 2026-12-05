import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/tunnel_manager.dart';
import 'dialogs.dart';
import 'kit.dart';
import 'theme.dart';

class TunnelsPage extends StatefulWidget {
  const TunnelsPage({super.key, required this.manager, required this.onOpenSettings});

  final TunnelManager manager;
  final VoidCallback onOpenSettings;

  @override
  State<TunnelsPage> createState() => _TunnelsPageState();
}

class _TunnelsPageState extends State<TunnelsPage> {
  final Set<String> _busy = {};

  Future<void> _run(String id, Future<void> Function() action, {String? success}) async {
    if (!mounted) return;
    setState(() => _busy.add(id));
    try {
      await action();
      if (success != null && mounted) showToast(context, success);
    } catch (e) {
      if (mounted) {
        showToast(context, e.toString().replaceFirst('Exception: ', ''), error: true);
      }
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _refresh() async {
    try {
      await widget.manager.refreshCloudflared();
      await widget.manager.loadTunnels();
      if (mounted) showToast(context, '已刷新');
    } catch (e) {
      if (mounted) showToast(context, '刷新失败：$e', error: true);
    }
  }

  Future<void> _delete(TunnelInfo tunnel) async {
    final removeRemote = await showDeleteTunnelDialog(context, tunnel);
    if (removeRemote == null || !mounted) return;
    await _run(
      tunnel.id,
      () => widget.manager.delete(tunnel.id, removeRemote: removeRemote),
      success: '已删除 ${tunnel.name}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.manager,
      builder: (context, _) {
        final manager = widget.manager;
        final tunnels = manager.tunnels;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 26, 28, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(manager, tunnels.length),
              const SizedBox(height: 20),
              if (!manager.cloudflaredReady) ...[
                _Banner(
                  color: context.c.red,
                  icon: Icons.warning_amber_rounded,
                  text: '未找到 cloudflared，无法启动隧道。请下载内置版本，或在设置中指定 cloudflared.exe 路径。',
                  actionLabel: '前往设置',
                  onAction: widget.onOpenSettings,
                ),
                const SizedBox(height: 10),
              ],
              if (manager.externalCount > 0) ...[
                _Banner(
                  color: context.c.yellow,
                  icon: Icons.info_outline_rounded,
                  text: '检测到 ${manager.externalCount} 个由外部启动的 cloudflared 进程，它们不受 TunnelDeck 管理。',
                ),
                const SizedBox(height: 10),
              ],
              if (tunnels.isEmpty) _buildEmpty() else _buildList(tunnels),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(TunnelManager manager, int total) {
    final c = context.c;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '隧道',
                style: TextStyle(
                  color: c.text,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '$total 个隧道 · ${manager.runningCount} 个运行中 · ${manager.routeCount} 条域名映射',
                style: TextStyle(color: c.textMuted, fontSize: 12, height: 1.3),
              ),
            ],
          ),
        ),
        AppButton(
          label: '刷新',
          icon: Icons.refresh_rounded,
          variant: ButtonVariant.ghost,
          onPressed: _refresh,
        ),
        const SizedBox(width: 8),
        AppButton(
          label: '新建隧道',
          icon: Icons.add_rounded,
          variant: ButtonVariant.primary,
          onPressed: () => showTunnelEditor(context, manager),
        ),
      ],
    );
  }

  Widget _buildList(List<TunnelInfo> tunnels) {
    final c = context.c;
    return Container(
      decoration: surfaceDecoration(context, radius: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
            decoration: BoxDecoration(
              color: c.isDark ? c.inset : const Color(0xFFFAFAF8),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              border: Border(bottom: BorderSide(color: c.border)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text('状态',
                      style: TextStyle(
                          color: c.textFaint,
                          fontSize: 10.8,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.2)),
                ),
                Expanded(
                  flex: 3,
                  child: Text('隧道',
                      style: TextStyle(
                          color: c.textFaint,
                          fontSize: 10.8,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.2)),
                ),
                Expanded(
                  flex: 5,
                  child: Text('域名 → 本地服务',
                      style: TextStyle(
                          color: c.textFaint,
                          fontSize: 10.8,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.2)),
                ),
                SizedBox(
                  width: 236,
                  child: Text('自启 / 操作',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                          color: c.textFaint,
                          fontSize: 10.8,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.2)),
                ),
              ],
            ),
          ),
          for (var i = 0; i < tunnels.length; i++)
            _TunnelRow(
              tunnel: tunnels[i],
              last: i == tunnels.length - 1,
              busy: _busy.contains(tunnels[i].id),
              onToggle: () => _run(tunnels[i].id, () => widget.manager.toggle(tunnels[i].id)),
              onEdit: () => showTunnelEditor(context, widget.manager, tunnel: tunnels[i]),
              onLogs: () => showLogsDialog(context, widget.manager, tunnels[i]),
              onInfo: () => showInfoDialog(context, widget.manager, tunnels[i]),
              onDelete: () => _delete(tunnels[i]),
              onAutoStart: (value) => widget.manager.setAutoStart(tunnels[i].id, value),
            ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 56),
      decoration: surfaceDecoration(context, radius: 12),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(Icons.cloud_queue_rounded, size: 22, color: c.accent),
          ),
          const SizedBox(height: 16),
          Text('还没有隧道',
              style: TextStyle(
                  color: c.text, fontSize: 14.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(
            '创建一个 Cloudflare 隧道，把本地服务映射到公网域名。',
            style: TextStyle(color: c.textMuted, fontSize: 12, height: 1.5),
          ),
          const SizedBox(height: 18),
          AppButton(
            label: '新建第一个隧道',
            icon: Icons.add_rounded,
            variant: ButtonVariant.primary,
            onPressed: () => showTunnelEditor(context, widget.manager),
          ),
        ],
      ),
    );
  }
}

class _TunnelRow extends StatefulWidget {
  const _TunnelRow({
    required this.tunnel,
    required this.last,
    required this.busy,
    required this.onToggle,
    required this.onEdit,
    required this.onLogs,
    required this.onInfo,
    required this.onDelete,
    required this.onAutoStart,
  });

  final TunnelInfo tunnel;
  final bool last;
  final bool busy;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onLogs;
  final VoidCallback onInfo;
  final VoidCallback onDelete;
  final ValueChanged<bool> onAutoStart;

  @override
  State<_TunnelRow> createState() => _TunnelRowState();
}

class _TunnelRowState extends State<_TunnelRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tunnel = widget.tunnel;
    final running = tunnel.running;

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        decoration: BoxDecoration(
          color: _hover ? (c.isDark ? c.hover : const Color(0xFFFBFAF7)) : Colors.transparent,
          border: widget.last
              ? null
              : Border(bottom: BorderSide(color: c.border.withValues(alpha: 0.7))),
          borderRadius:
              widget.last ? const BorderRadius.vertical(bottom: Radius.circular(12)) : null,
        ),
        padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: StatusPill(
                      label: running ? '运行中' : '已停止',
                      color: running ? c.green : c.textFaint,
                      background: running ? c.greenSoft : (c.isDark ? c.inset : const Color(0xFFF1F1EC)),
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              tunnel.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.text,
                                fontSize: 13.2,
                                fontWeight: FontWeight.w600,
                                height: 1.3,
                              ),
                            ),
                          ),
                          if (!tunnel.managed) ...[
                            const SizedBox(width: 7),
                            _Tag(text: '默认配置', color: c.yellow, background: c.yellowSoft),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        running && tunnel.startedAt != null
                            ? 'PID ${tunnel.pid} · 已运行 ${_uptime(tunnel.startedAt!)}'
                            : (tunnel.uuid?.isNotEmpty == true
                                ? tunnel.uuid!.substring(0, tunnel.uuid!.length.clamp(0, 13))
                                : '本地配置'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: monoStyle(context, size: 10.3, color: c.textFaint),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 5,
                  child: tunnel.routes.isEmpty
                      ? Text('无路由',
                          style: TextStyle(color: c.textFaint, fontSize: 11.5))
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final route in tunnel.routes.take(2))
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 1.5),
                                child: _RouteLine(route: route),
                              ),
                            if (tunnel.routes.length > 2)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text('+${tunnel.routes.length - 2} 条',
                                    style: TextStyle(color: c.textFaint, fontSize: 10.5)),
                              ),
                          ],
                        ),
                ),
                SizedBox(
                  width: 236,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Tooltip(
                        message: 'TunnelDeck 启动时自动运行',
                        child: AppToggle(
                          value: tunnel.autoStart,
                          onChanged: widget.onAutoStart,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(width: 1, height: 16, color: c.border),
                      const SizedBox(width: 8),
                      AppIconButton(
                        icon: Icons.article_outlined,
                        tooltip: '日志',
                        onPressed: widget.onLogs,
                        size: 27,
                      ),
                      AppIconButton(
                        icon: Icons.info_outline_rounded,
                        tooltip: '信息',
                        onPressed: widget.onInfo,
                        size: 27,
                      ),
                      AppIconButton(
                        icon: Icons.edit_outlined,
                        tooltip: '编辑',
                        onPressed: widget.onEdit,
                        size: 27,
                      ),
                      if (tunnel.managed)
                        AppIconButton(
                          icon: Icons.delete_outline_rounded,
                          tooltip: '删除',
                          color: c.red,
                          onPressed: widget.busy ? null : widget.onDelete,
                          size: 27,
                        )
                      else
                        const SizedBox(width: 27),
                      const SizedBox(width: 6),
                      AppButton(
                        label: running ? '停止' : '启动',
                        icon: running ? Icons.stop_rounded : Icons.play_arrow_rounded,
                        small: true,
                        loading: widget.busy,
                        variant: running ? ButtonVariant.danger : ButtonVariant.primary,
                        onPressed: widget.busy ? null : widget.onToggle,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (tunnel.lastError != null)
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: _ErrorLine(message: tunnel.lastError!),
              ),
          ],
        ),
      ),
    );
  }

  String _uptime(DateTime startedAt) {
    final duration = DateTime.now().difference(startedAt);
    if (duration.inMinutes < 1) return '${duration.inSeconds} 秒';
    if (duration.inHours < 1) return '${duration.inMinutes} 分钟';
    if (duration.inDays < 1) return '${duration.inHours} 小时 ${duration.inMinutes % 60} 分';
    return '${duration.inDays} 天 ${duration.inHours % 24} 小时';
  }
}

class _RouteLine extends StatelessWidget {
  const _RouteLine({required this.route});

  final TunnelRoute route;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        Flexible(
          child: Text(
            route.hostname,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: monoStyle(context, size: 11.2, color: c.text),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Icon(Icons.arrow_right_alt_rounded, size: 13, color: c.textFaint),
        ),
        Flexible(
          child: Text(
            route.service,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: monoStyle(context, size: 11.2, color: c.textMuted),
          ),
        ),
      ],
    );
  }
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: c.redSoft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Icons.error_outline_rounded, size: 12.5, color: c.red),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.red, fontSize: 11, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.color,
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  final Color color;
  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 10, 10, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 9),
          Expanded(
            child: Text(text,
                style: TextStyle(color: color, fontSize: 11.6, height: 1.5)),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 8),
            AppButton(
              label: actionLabel!,
              small: true,
              variant: ButtonVariant.ghost,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color, required this.background});

  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text,
          style: TextStyle(
              color: color, fontSize: 9.8, fontWeight: FontWeight.w500, height: 1.3)),
    );
  }
}
