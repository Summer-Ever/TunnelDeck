import 'dart:io';

import 'package:flutter/material.dart';

import '../core/autostart.dart';
import '../core/installer.dart';
import '../core/models.dart';
import '../core/paths.dart';
import '../core/settings_store.dart';
import '../core/tunnel_manager.dart';
import 'app_actions.dart';
import 'dialogs.dart';
import 'kit.dart';
import 'theme.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.manager, required this.settings});

  final TunnelManager manager;
  final AppSettings settings;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _autostart = false;
  bool _autostartLoaded = false;
  bool _downloading = false;
  double _progress = 0;
  bool _loggingIn = false;
  bool _installing = false;
  bool _uninstalling = false;

  @override
  void initState() {
    super.initState();
    _loadAutostart();
  }

  Future<void> _loadAutostart() async {
    bool enabled = false;
    try {
      enabled = await Autostart.isEnabled();
    } catch (_) {
      enabled = false;
    }
    if (mounted) {
      setState(() {
        _autostart = enabled;
        _autostartLoaded = true;
      });
    }
  }

  void _saveSettings() {
    SettingsStore.save(widget.settings);
    setState(() {});
  }

  Future<void> _toggleAutostart(bool value) async {
    try {
      await Autostart.set(value);
      if (mounted) setState(() => _autostart = value);
      if (mounted) showToast(context, value ? '已开启开机自启' : '已关闭开机自启');
    } catch (e) {
      if (mounted) {
        showToast(context, e.toString().replaceFirst('Exception: ', ''), error: true);
      }
    }
  }

  Future<void> _downloadCloudflared() async {
    setState(() {
      _downloading = true;
      _progress = 0;
    });
    try {
      await widget.manager.downloadCloudflared((progress) {
        if (mounted) setState(() => _progress = progress);
      });
      if (mounted) showToast(context, 'cloudflared 已下载并启用');
    } catch (e) {
      if (mounted) {
        showToast(context, e.toString().replaceFirst('Exception: ', ''), error: true);
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _login() async {
    setState(() => _loggingIn = true);
    try {
      final ok = await widget.manager.login();
      if (mounted) {
        showToast(context, ok ? '已登录 Cloudflare' : '登录未完成，请重试', error: !ok);
      }
    } catch (e) {
      if (mounted) {
        showToast(context, e.toString().replaceFirst('Exception: ', ''), error: true);
      }
    } finally {
      if (mounted) setState(() => _loggingIn = false);
    }
  }

  Future<void> _pickPath() async {
    final controller = TextEditingController(text: widget.settings.cloudflaredPath ?? '');
    final result = await showAppDialog<String>(
      context,
      width: 540,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const DialogHeader(title: '指定 cloudflared 路径', subtitle: '留空并应用可恢复自动查找'),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: AppTextField(
              controller: controller,
              hint: r'C:\Users\you\cloudflared.exe',
              monospace: true,
              autofocus: true,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Text(
              '自动查找顺序：自定义路径 → 应用内下载目录 → ~/.cloudflared → 系统 PATH。',
              style: TextStyle(color: context.c.textFaint, fontSize: 11.3, height: 1.5),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AppButton(
                  label: '清除自定义',
                  variant: ButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(''),
                ),
                const SizedBox(width: 7),
                AppButton(
                  label: '取消',
                  variant: ButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 7),
                AppButton(
                  label: '应用',
                  variant: ButtonVariant.primary,
                  onPressed: () => Navigator.of(context).pop(controller.text),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || !mounted) return;
    await widget.manager.setCloudflaredPath(result.trim().isEmpty ? null : result.trim());
    if (mounted) showToast(context, '已更新 cloudflared 路径');
  }

  Future<void> _install() async {
    final ok = await showConfirmDialog(
      context,
      title: '安装到本机',
      message: '将把程序复制到 ${Paths.installDir}，创建开始菜单快捷方式，并写入卸载信息。安装无需管理员权限。',
      confirmText: '安装',
    );
    if (!ok || !mounted) return;
    setState(() => _installing = true);
    try {
      await Installer.install();
      if (mounted) showToast(context, '安装完成，可从开始菜单启动 TunnelDeck');
    } catch (e) {
      if (mounted) {
        showToast(context, e.toString().replaceFirst('Exception: ', ''), error: true);
      }
    } finally {
      if (mounted) setState(() => _installing = false);
    }
  }

  Future<void> _uninstall() async {
    final purge = await showUninstallDialog(context);
    if (purge == null || !mounted) return;
    setState(() => _uninstalling = true);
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
      if (mounted) {
        setState(() => _uninstalling = false);
        showToast(context, e.toString().replaceFirst('Exception: ', ''), error: true);
      }
    }
  }

  Future<void> _openFolder(String path) async {
    try {
      Directory(path).createSync(recursive: true);
      await Process.start('explorer.exe', [path], mode: ProcessStartMode.detached);
    } catch (e) {
      if (mounted) showToast(context, '无法打开目录：$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.manager,
      builder: (context, _) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 26, 28, 32),
          child: Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '设置',
                    style: TextStyle(
                      color: context.c.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '外观、cloudflared 运行时与应用安装',
                    style: TextStyle(color: context.c.textMuted, fontSize: 12),
                  ),
                  const SizedBox(height: 20),
                  _buildAppearance(),
                  const SizedBox(height: 12),
                  _buildGeneral(),
                  const SizedBox(height: 12),
                  _buildCloudflared(),
                  const SizedBox(height: 12),
                  _buildApplication(),
                  const SizedBox(height: 12),
                  _buildAbout(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAppearance() {
    final mode = ThemeController.instance.mode;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle(title: '外观', subtitle: '界面主题'),
          const SizedBox(height: 14),
          Row(
            children: [
              _ThemeOption(
                label: '浅色',
                icon: Icons.light_mode_outlined,
                selected: mode == ThemeMode.light,
                onTap: () => ThemeController.instance.setMode(ThemeMode.light),
              ),
              const SizedBox(width: 8),
              _ThemeOption(
                label: '深色',
                icon: Icons.dark_mode_outlined,
                selected: mode == ThemeMode.dark,
                onTap: () => ThemeController.instance.setMode(ThemeMode.dark),
              ),
              const SizedBox(width: 8),
              _ThemeOption(
                label: '跟随系统',
                icon: Icons.brightness_auto_outlined,
                selected: mode == ThemeMode.system,
                onTap: () => ThemeController.instance.setMode(ThemeMode.system),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGeneral() {
    final settings = widget.settings;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle(title: '常规', subtitle: '托盘行为与启动选项'),
          const SizedBox(height: 4),
          _SettingRow(
            title: '关闭窗口时最小化到托盘',
            subtitle: '点击关闭后继续在后台运行，可从托盘菜单重新打开',
            trailing: AppToggle(
              value: settings.closeToTray,
              onChanged: (value) {
                settings.closeToTray = value;
                _saveSettings();
              },
            ),
          ),
          _SettingRow(
            title: '开机自启',
            subtitle: '登录 Windows 后自动启动（--minimized），仅当前用户生效',
            trailing: !_autostartLoaded
                ? const SizedBox(
                    width: 34,
                    height: 20,
                    child: Center(
                      child: SizedBox(
                        width: 11,
                        height: 11,
                        child: CircularProgressIndicator(strokeWidth: 1.5),
                      ),
                    ),
                  )
                : AppToggle(value: _autostart, onChanged: _toggleAutostart),
          ),
          if (!Installer.isInstalled)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                '当前从构建目录运行，开启自启会指向临时路径，建议先「安装到本机」。',
                style: TextStyle(color: context.c.yellow, fontSize: 11.2, height: 1.5),
              ),
            ),
          _SettingRow(
            title: '启动时自动运行隧道',
            subtitle: '仅启动在隧道列表中标记了「自启」的隧道',
            trailing: AppToggle(
              value: settings.startTunnelsOnLaunch,
              onChanged: (value) {
                settings.startTunnelsOnLaunch = value;
                _saveSettings();
              },
            ),
            last: true,
          ),
        ],
      ),
    );
  }

  Widget _buildCloudflared() {
    final manager = widget.manager;
    final c = context.c;
    final ready = manager.cloudflaredReady;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            title: 'cloudflared',
            subtitle: '隧道运行时 · 版本与登录状态',
            trailing: StatusPill(
              label: ready ? '可用' : '未找到',
              color: ready ? c.green : c.red,
              background: ready ? c.greenSoft : c.redSoft,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: c.isDark ? c.inset : const Color(0xFFFAFAF8),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.terminal_rounded, size: 14, color: c.textFaint),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SelectableText(
                        manager.cloudflaredPath ?? '未找到 cloudflared.exe',
                        maxLines: 1,
                        style: monoStyle(
                          context,
                          size: 11,
                          color: ready ? c.text : c.red,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _MetaChip(
                      label: manager.cloudflaredVersion == null
                          ? '版本未知'
                          : 'v${manager.cloudflaredVersion}',
                      color: c.blue,
                      background: c.blueSoft,
                    ),
                    _MetaChip(
                      label: manager.cloudflaredSource,
                      color: c.textMuted,
                      background: c.isDark ? c.hover : const Color(0xFFF1F1EC),
                    ),
                    _MetaChip(
                      label: manager.certExists ? '已登录 Cloudflare' : '未登录 Cloudflare',
                      color: manager.certExists ? c.green : c.yellow,
                      background: manager.certExists ? c.greenSoft : c.yellowSoft,
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_downloading) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: _progress > 0 ? _progress : null,
                minHeight: 4,
                backgroundColor: c.border,
                valueColor: AlwaysStoppedAnimation(c.accent),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '正在下载 cloudflared… ${(_progress * 100).clamp(0, 100).toStringAsFixed(0)}%',
              style: TextStyle(color: c.textMuted, fontSize: 11),
            ),
          ],
          const SizedBox(height: 13),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AppButton(
                label: ready ? '下载 / 更新' : '下载 cloudflared',
                icon: Icons.download_rounded,
                variant: ButtonVariant.primary,
                loading: _downloading,
                onPressed: _downloading ? null : _downloadCloudflared,
              ),
              AppButton(
                label: '登录 Cloudflare',
                icon: Icons.login_rounded,
                loading: _loggingIn,
                onPressed: _loggingIn ? null : _login,
              ),
              AppButton(
                label: '指定路径',
                icon: Icons.folder_open_rounded,
                onPressed: _pickPath,
              ),
              AppButton(
                label: '重新检测',
                icon: Icons.refresh_rounded,
                variant: ButtonVariant.ghost,
                onPressed: () async {
                  await manager.refreshCloudflared();
                  await manager.loadTunnels();
                  if (mounted) showToast(context, '已重新检测');
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '下载来源为 GitHub 上 cloudflare/cloudflared 的最新 windows-amd64 版本，保存到 %APPDATA%\\TunnelDeck\\bin。'
            '登录会在浏览器中打开授权页，证书保存为 ~/.cloudflared/cert.pem。',
            style: TextStyle(color: c.textFaint, fontSize: 11, height: 1.6),
          ),
        ],
      ),
    );
  }

  Widget _buildApplication() {
    final c = context.c;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            title: '应用',
            subtitle: '安装、目录与卸载',
            trailing: StatusPill(
              label: Installer.isInstalled ? '已安装' : '便携运行',
              color: Installer.isInstalled ? c.green : c.textMuted,
              background: Installer.isInstalled
                  ? c.greenSoft
                  : (c.isDark ? c.hover : const Color(0xFFF1F1EC)),
            ),
          ),
          const SizedBox(height: 4),
          _SettingRow(
            title: Installer.isInstalled ? '已安装到本机' : '安装到本机',
            subtitle: Installer.isInstalled
                ? Paths.installDir
                : '复制到 %LOCALAPPDATA%\\Programs\\TunnelDeck，创建开始菜单快捷方式与卸载项，无需管理员权限',
            trailing: Installer.isInstalled
                ? const SizedBox.shrink()
                : AppButton(
                    label: '安装',
                    icon: Icons.install_desktop_rounded,
                    small: true,
                    loading: _installing,
                    onPressed: _installing ? null : _install,
                  ),
          ),
          _PathRow(
            label: '数据目录',
            path: Paths.dataDir,
            onOpen: () => _openFolder(Paths.dataDir),
          ),
          _PathRow(
            label: '隧道配置',
            path: Paths.tunnelsDir,
            onOpen: () => _openFolder(Paths.tunnelsDir),
          ),
          _PathRow(
            label: '运行日志',
            path: Paths.logsDir,
            onOpen: () => _openFolder(Paths.logsDir),
            last: !Installer.isInstalled,
          ),
          if (Installer.isInstalled)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '卸载会停止所有隧道，并在退出后删除程序目录。',
                      style: TextStyle(color: c.textMuted, fontSize: 11.5),
                    ),
                  ),
                  AppButton(
                    label: '卸载 TunnelDeck',
                    icon: Icons.delete_forever_outlined,
                    variant: ButtonVariant.danger,
                    small: true,
                    loading: _uninstalling,
                    onPressed: _uninstalling ? null : _uninstall,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAbout() {
    final c = context.c;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle(title: '关于'),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  color: c.isDark ? c.inset : const Color(0xFFFAFAF8),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.border),
                ),
                child: Image.asset('assets/icon_256.png'),
              ),
              const SizedBox(width: 11),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('TunnelDeck',
                      style: TextStyle(
                          color: c.text,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          height: 1.3)),
                  const SizedBox(height: 2),
                  Text('v1.0.0 · Flutter Windows · 本地管理模式',
                      style: TextStyle(color: c.textFaint, fontSize: 11)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            '直接管理 cloudflared 的本地配置（config.yml + 凭据文件），不依赖 Zero Trust 远程管理。'
            '隧道配置保存在数据目录的 tunnels 子目录，兼容 cloudflared 命令行；应用退出时会停止它启动的所有隧道。',
            style: TextStyle(color: c.textMuted, fontSize: 11.6, height: 1.7),
          ),
        ],
      ),
    );
  }
}

class _ThemeOption extends StatefulWidget {
  const _ThemeOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_ThemeOption> createState() => _ThemeOptionState();
}

class _ThemeOptionState extends State<_ThemeOption> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: widget.selected ? c.accentSoft : (_hover ? c.hover : c.card),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: widget.selected ? c.accent.withValues(alpha: 0.45) : c.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon,
                  size: 15, color: widget.selected ? c.accent : c.textMuted),
              const SizedBox(width: 8),
              Text(
                widget.label,
                style: TextStyle(
                  color: widget.selected ? c.text : c.textMuted,
                  fontSize: 12,
                  fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.title,
    required this.subtitle,
    this.trailing,
    this.last = false,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: c.border.withValues(alpha: 0.8)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        color: c.text,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        height: 1.3)),
                const SizedBox(height: 3),
                Text(subtitle,
                    style: TextStyle(color: c.textFaint, fontSize: 11.2, height: 1.5)),
              ],
            ),
          ),
          const SizedBox(width: 16),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _PathRow extends StatelessWidget {
  const _PathRow({
    required this.label,
    required this.path,
    required this.onOpen,
    this.last = false,
  });

  final String label;
  final String path;
  final VoidCallback onOpen;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.border.withValues(alpha: 0.8))),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 70,
            child: Text(label,
                style: TextStyle(color: c.textFaint, fontSize: 11.3)),
          ),
          Expanded(
            child: Tooltip(
              message: path,
              child: Text(
                path,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: monoStyle(context, size: 10.6, color: c.textMuted),
              ),
            ),
          ),
          const SizedBox(width: 6),
          AppIconButton(
            icon: Icons.open_in_new_rounded,
            tooltip: '在资源管理器中打开',
            onPressed: onOpen,
            size: 26,
          ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label, required this.color, required this.background});

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 10.2, fontWeight: FontWeight.w500, height: 1.3)),
    );
  }
}
