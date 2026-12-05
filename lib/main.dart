import 'dart:io';

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'src/core/models.dart';
import 'src/core/paths.dart';
import 'src/core/settings_store.dart';
import 'src/core/single_instance.dart';
import 'src/core/tunnel_manager.dart';
import 'src/ui/app_actions.dart';
import 'src/ui/shell.dart';
import 'src/ui/theme.dart';
import 'src/ui/tray_service.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  Paths.ensureDirs();

  final minimized = args.contains('--minimized');
  final uninstall = args.contains('--uninstall');

  final settings = SettingsStore.load();
  final theme = ThemeController.instance..attach(settings);
  final manager = TunnelManager(settings);

  final acquired = await SingleInstance.acquire(onShow: () => AppActions.showWindow());
  if (!acquired) exit(0);

  await windowManager.ensureInitialized();
  final options = WindowOptions(
    size: const Size(1180, 760),
    minimumSize: const Size(940, 600),
    center: true,
    title: 'TunnelDeck',
    backgroundColor: theme.mode == ThemeMode.dark
        ? AppColors.dark.bg
        : (theme.mode == ThemeMode.light
            ? AppColors.light.bg
            : const Color(0xFFF5F5F2)),
    titleBarStyle: TitleBarStyle.hidden,
  );
  await windowManager.waitUntilReadyToShow(options, () async {
    await windowManager.setPreventClose(true);
    if (minimized && !uninstall) {
      await windowManager.hide();
    } else {
      await windowManager.show();
      await windowManager.focus();
    }
  });

  await manager.initialize();

  final tray = TrayService(manager);
  await tray.init();

  runApp(TunnelDeckApp(
    manager: manager,
    settings: settings,
    startUninstall: uninstall,
  ));
}

class TunnelDeckApp extends StatelessWidget {
  const TunnelDeckApp({
    super.key,
    required this.manager,
    required this.settings,
    this.startUninstall = false,
  });

  final TunnelManager manager;
  final AppSettings settings;
  final bool startUninstall;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ThemeController.instance,
      builder: (context, _) {
        return MaterialApp(
          title: 'TunnelDeck',
          debugShowCheckedModeBanner: false,
          navigatorKey: AppActions.navigatorKey,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: ThemeController.instance.mode,
          home: AppShell(
            manager: manager,
            settings: settings,
            startUninstall: startUninstall,
          ),
        );
      },
    );
  }
}
