import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import '../core/tunnel_manager.dart';
import 'kit.dart';
import 'theme.dart';

Future<T?> showAppDialog<T>(
  BuildContext context, {
  required Widget child,
  double width = 520,
}) {
  final c = context.c;
  return showDialog<T>(
    context: context,
    barrierColor: c.dialogBarrier,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width, maxHeight: 720),
        child: Container(
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.borderStrong),
            boxShadow: [
              BoxShadow(
                color: c.isDark ? const Color(0x73000000) : const Color(0x26000000),
                blurRadius: 36,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: Material(color: Colors.transparent, child: child),
        ),
      ),
    ),
  );
}

class DialogHeader extends StatelessWidget {
  const DialogHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 10, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        color: c.text,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        height: 1.3)),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(subtitle!,
                      style: TextStyle(color: c.textMuted, fontSize: 11.8, height: 1.45)),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
          AppIconButton(
            icon: Icons.close_rounded,
            tooltip: '关闭',
            onPressed: () => Navigator.of(context).pop(),
            size: 28,
          ),
        ],
      ),
    );
  }
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmText = '确定',
  String cancelText = '取消',
  bool danger = false,
}) async {
  final result = await showAppDialog<bool>(
    context,
    width: 420,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DialogHeader(title: title),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Text(message,
              style: TextStyle(
                  color: context.c.textMuted, fontSize: 12.3, height: 1.65)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppButton(
                label: cancelText,
                variant: ButtonVariant.ghost,
                onPressed: () => Navigator.of(context).pop(false),
              ),
              const SizedBox(width: 7),
              AppButton(
                label: confirmText,
                variant: danger ? ButtonVariant.danger : ButtonVariant.primary,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  return result ?? false;
}

class _CheckLine extends StatelessWidget {
  const _CheckLine({
    required this.value,
    required this.label,
    required this.onChanged,
    this.danger = false,
  });

  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: Checkbox(
                value: value,
                onChanged: (v) => onChanged(v ?? false),
                activeColor: danger ? c.red : c.accent,
                side: BorderSide(color: c.borderStrong, width: 1.4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(label,
                  style: TextStyle(color: c.textMuted, fontSize: 11.8, height: 1.5)),
            ),
          ],
        ),
      ),
    );
  }
}

/// 返回 null = 取消，false = 仅删除本地，true = 同时删除云端隧道。
Future<bool?> showDeleteTunnelDialog(BuildContext context, TunnelInfo tunnel) {
  var removeRemote = false;
  final c = context.c;
  return showAppDialog<bool>(
    context,
    width: 450,
    child: StatefulBuilder(
      builder: (context, setState) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DialogHeader(title: '删除隧道', subtitle: tunnel.name),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Text(
              '将停止该隧道并删除本地配置、日志与元数据。此操作不可撤销。',
              style: TextStyle(color: c.textMuted, fontSize: 12.3, height: 1.65),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 20, 0),
            child: _CheckLine(
              value: removeRemote,
              danger: true,
              label: '同时从 Cloudflare 云端删除该隧道',
              onChanged: (v) => setState(() => removeRemote = v),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AppButton(
                  label: '取消',
                  variant: ButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 7),
                AppButton(
                  label: '删除',
                  variant: ButtonVariant.danger,
                  onPressed: () => Navigator.of(context).pop(removeRemote),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// 返回 null = 取消；false = 保留数据；true = 同时清除数据。
Future<bool?> showUninstallDialog(BuildContext context) {
  var purge = false;
  final c = context.c;
  return showAppDialog<bool>(
    context,
    width: 450,
    child: StatefulBuilder(
      builder: (context, setState) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const DialogHeader(
            title: '卸载 TunnelDeck',
            subtitle: '将从本机移除程序、开始菜单快捷方式与注册表项',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Text(
              '卸载会停止所有正在运行的隧道。程序目录将在应用退出后自动删除。',
              style: TextStyle(color: c.textMuted, fontSize: 12.3, height: 1.65),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 20, 0),
            child: _CheckLine(
              value: purge,
              danger: true,
              label: '同时删除所有隧道配置、日志与设置（不可恢复）',
              onChanged: (v) => setState(() => purge = v),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AppButton(
                  label: '取消',
                  variant: ButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 7),
                AppButton(
                  label: '卸载',
                  variant: ButtonVariant.danger,
                  onPressed: () => Navigator.of(context).pop(purge),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _RouteRow {
  _RouteRow({String hostname = '', String service = ''})
      : hostname = TextEditingController(text: hostname),
        service = TextEditingController(text: service);

  final TextEditingController hostname;
  final TextEditingController service;

  void dispose() {
    hostname.dispose();
    service.dispose();
  }
}

class _TunnelEditor extends StatefulWidget {
  const _TunnelEditor({required this.manager, this.tunnel});

  final TunnelManager manager;
  final TunnelInfo? tunnel;

  @override
  State<_TunnelEditor> createState() => _TunnelEditorState();
}

class _TunnelEditorState extends State<_TunnelEditor> {
  late final TextEditingController _name;
  final List<_RouteRow> _routes = [];
  bool _routeDns = true;
  bool _saving = false;
  String? _error;

  bool get _isCreate => widget.tunnel == null;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.tunnel?.name ?? '');
    final existing = widget.tunnel?.routes ?? const <TunnelRoute>[];
    if (existing.isEmpty) {
      _routes.add(_RouteRow());
    } else {
      for (final route in existing) {
        _routes.add(_RouteRow(hostname: route.hostname, service: route.service));
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    for (final row in _routes) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final routes = <TunnelRoute>[];
    for (final row in _routes) {
      final hostname = row.hostname.text.trim();
      final service = row.service.text.trim();
      if (hostname.isEmpty && service.isEmpty) continue;
      if (hostname.isEmpty || service.isEmpty) {
        setState(() => _error = '每条路由都需要填写域名与服务地址');
        return;
      }
      routes.add(TunnelRoute(hostname: hostname, service: service));
    }
    if (routes.isEmpty) {
      setState(() => _error = '至少需要一条路由');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_isCreate) {
        await widget.manager.create(
          name: _name.text.trim(),
          routes: routes,
          routeDns: _routeDns,
        );
      } else {
        await widget.manager.update(widget.tunnel!.id, routes: routes);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tunnel = widget.tunnel;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DialogHeader(
          title: _isCreate ? '新建隧道' : '编辑隧道',
          subtitle: _isCreate ? '创建 Cloudflare 隧道并生成本地配置与凭据' : tunnel!.name,
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_isCreate) ...[
                  _label(context, '隧道名称'),
                  const SizedBox(height: 6),
                  AppTextField(
                    controller: _name,
                    hint: '例如 my-app（小写字母、数字、中划线）',
                    monospace: true,
                    autofocus: true,
                  ),
                  const SizedBox(height: 16),
                ] else if (!tunnel!.managed) ...[
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: c.yellowSoft,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: c.yellow.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      '这是 cloudflared 的默认配置（~/.cloudflared/config.yml）。保存会直接写入该文件，并保留其中的其他字段。',
                      style: TextStyle(color: c.yellow, fontSize: 11.5, height: 1.55),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Row(
                  children: [
                    _label(context, '域名路由'),
                    const Spacer(),
                    AppButton(
                      label: '添加路由',
                      icon: Icons.add_rounded,
                      small: true,
                      variant: ButtonVariant.ghost,
                      onPressed: () => setState(() => _routes.add(_RouteRow())),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                for (var i = 0; i < _routes.length; i++) ...[
                  _RouteEditorRow(
                    row: _routes[i],
                    onRemove: _routes.length == 1
                        ? null
                        : () => setState(() {
                              _routes.removeAt(i).dispose();
                            }),
                  ),
                  const SizedBox(height: 7),
                ],
                const SizedBox(height: 5),
                Text(
                  '域名需已在 Cloudflare 托管。服务地址示例：http://localhost:8080',
                  style: TextStyle(color: c.textFaint, fontSize: 11, height: 1.5),
                ),
                if (_isCreate) ...[
                  const SizedBox(height: 12),
                  _CheckLine(
                    value: _routeDns,
                    label: '自动创建 DNS 记录（cloudflared tunnel route dns）',
                    onChanged: (v) => setState(() => _routeDns = v),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: c.redSoft,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: c.red.withValues(alpha: 0.3)),
                    ),
                    child: Text(_error!,
                        style: TextStyle(color: c.red, fontSize: 11.8, height: 1.55)),
                  ),
                ],
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.border)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppButton(
                label: '取消',
                variant: ButtonVariant.ghost,
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 7),
              AppButton(
                label: _isCreate ? '创建隧道' : '保存更改',
                variant: ButtonVariant.primary,
                loading: _saving,
                onPressed: _saving ? null : _save,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Widget _label(BuildContext context, String text) => Text(
      text,
      style: TextStyle(
          color: context.c.text, fontSize: 12, fontWeight: FontWeight.w600),
    );

class _RouteEditorRow extends StatelessWidget {
  const _RouteEditorRow({required this.row, this.onRemove});

  final _RouteRow row;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 5,
          child: AppTextField(
            controller: row.hostname,
            hint: 'app.example.com',
            monospace: true,
            fontSize: 12,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7),
          child: Icon(Icons.arrow_right_alt_rounded,
              size: 15, color: context.c.textFaint),
        ),
        Expanded(
          flex: 6,
          child: AppTextField(
            controller: row.service,
            hint: 'http://localhost:8080',
            monospace: true,
            fontSize: 12,
          ),
        ),
        const SizedBox(width: 2),
        AppIconButton(
          icon: Icons.remove_circle_outline,
          tooltip: '移除这条路由',
          onPressed: onRemove,
          color: context.c.red,
          size: 28,
        ),
      ],
    );
  }
}

Future<void> showTunnelEditor(
  BuildContext context,
  TunnelManager manager, {
  TunnelInfo? tunnel,
}) async {
  final changed = await showAppDialog<bool>(
    context,
    width: 620,
    child: _TunnelEditor(manager: manager, tunnel: tunnel),
  );
  if (changed == true && context.mounted) {
    showToast(context, tunnel == null ? '隧道已创建' : '配置已保存');
  }
}

class _LogsDialog extends StatefulWidget {
  const _LogsDialog({required this.manager, required this.tunnel});

  final TunnelManager manager;
  final TunnelInfo tunnel;

  @override
  State<_LogsDialog> createState() => _LogsDialogState();
}

class _LogsDialogState extends State<_LogsDialog> {
  Timer? _timer;
  bool _paused = false;
  List<String> _lines = [];

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!_paused) _load();
    });
  }

  void _load() {
    final text = widget.manager.readLog(widget.tunnel.id);
    final lines = text.isEmpty ? <String>[] : text.split('\n');
    if (!mounted) return;
    setState(() => _lines = lines);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      height: 600,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DialogHeader(
            title: '运行日志',
            subtitle: '${widget.tunnel.name} · 每 2 秒刷新',
            trailing: Row(
              children: [
                AppButton(
                  label: _paused ? '继续' : '暂停',
                  icon: _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  small: true,
                  variant: ButtonVariant.ghost,
                  onPressed: () => setState(() => _paused = !_paused),
                ),
                AppButton(
                  label: '清空',
                  icon: Icons.delete_outline_rounded,
                  small: true,
                  variant: ButtonVariant.ghost,
                  onPressed: () {
                    widget.manager.clearLog(widget.tunnel.id);
                    _load();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              decoration: BoxDecoration(
                color: c.isDark ? const Color(0xFF090A0C) : const Color(0xFF1A1C20),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: c.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: _lines.isEmpty
                  ? const Center(
                      child: Text('暂无日志',
                          style: TextStyle(color: Color(0xFF7B818B), fontSize: 12)),
                    )
                  : SelectionArea(
                      child: ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(13),
                        itemCount: _lines.length,
                        itemBuilder: (context, index) {
                          final line = _lines[_lines.length - 1 - index];
                          return Text(
                            line,
                            style: monoStyle(context, size: 11.2, color: _lineColor(line))
                                .copyWith(height: 1.6),
                          );
                        },
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Color _lineColor(String line) {
    final lower = line.toLowerCase();
    if (line.contains(' ERR ') || lower.contains('level=error')) return const Color(0xFFFF8B84);
    if (lower.contains('warn')) return const Color(0xFFE9BE72);
    if (lower.contains('registered tunnel connection')) return const Color(0xFF6EDCA6);
    if (line.startsWith('---')) return const Color(0xFF6A7078);
    return const Color(0xFFC6CBD3);
  }
}

Future<void> showLogsDialog(
  BuildContext context,
  TunnelManager manager,
  TunnelInfo tunnel,
) {
  return showAppDialog<void>(
    context,
    width: 800,
    child: _LogsDialog(manager: manager, tunnel: tunnel),
  );
}

class _InfoDialog extends StatelessWidget {
  const _InfoDialog({required this.manager, required this.tunnel});

  final TunnelManager manager;
  final TunnelInfo tunnel;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final entries = manager.infoOf(tunnel.id).entries.toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DialogHeader(title: '隧道信息', subtitle: tunnel.name),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Column(
              children: [
                for (final entry in entries)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: c.border.withValues(alpha: 0.8)),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 76,
                          child: Text(entry.key,
                              style: TextStyle(color: c.textFaint, fontSize: 11.5)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SelectableText(
                            entry.value,
                            style: monoStyle(
                              context,
                              size: 11.3,
                              color: entry.key == '状态' && tunnel.running
                                  ? c.green
                                  : c.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.border)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppButton(
                label: '复制信息',
                icon: Icons.copy_rounded,
                variant: ButtonVariant.ghost,
                onPressed: () {
                  final text = entries.map((e) => '${e.key}: ${e.value}').join('\n');
                  Clipboard.setData(ClipboardData(text: text));
                  showToast(context, '已复制到剪贴板');
                },
              ),
              const SizedBox(width: 7),
              AppButton(
                label: '关闭',
                variant: ButtonVariant.secondary,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> showInfoDialog(
  BuildContext context,
  TunnelManager manager,
  TunnelInfo tunnel,
) {
  return showAppDialog<void>(
    context,
    width: 600,
    child: _InfoDialog(manager: manager, tunnel: tunnel),
  );
}
