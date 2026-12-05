import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/settings_store.dart';

const String kUiFont = 'Noto Sans SC';
const List<String> kUiFontFallback = [
  'Microsoft YaHei UI',
  'Microsoft YaHei',
  'Segoe UI',
  'Arial',
];

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.panel,
    required this.card,
    required this.inset,
    required this.hover,
    required this.border,
    required this.borderStrong,
    required this.text,
    required this.textMuted,
    required this.textFaint,
    required this.accent,
    required this.accentHover,
    required this.accentSoft,
    required this.onAccent,
    required this.green,
    required this.greenSoft,
    required this.red,
    required this.redSoft,
    required this.yellow,
    required this.yellowSoft,
    required this.blue,
    required this.blueSoft,
  });

  final Color bg;
  final Color panel;
  final Color card;
  final Color inset;
  final Color hover;
  final Color border;
  final Color borderStrong;
  final Color text;
  final Color textMuted;
  final Color textFaint;
  final Color accent;
  final Color accentHover;
  final Color accentSoft;
  final Color onAccent;
  final Color green;
  final Color greenSoft;
  final Color red;
  final Color redSoft;
  final Color yellow;
  final Color yellowSoft;
  final Color blue;
  final Color blueSoft;

  bool get isDark => bg.computeLuminance() < 0.4;

  Color get dialogBarrier => isDark ? const Color(0xCC000000) : const Color(0x66000000);

  static const light = AppColors(
    bg: Color(0xFFF5F5F2),
    panel: Color(0xFFFAFAF8),
    card: Color(0xFFFFFFFF),
    inset: Color(0xFFF5F5F1),
    hover: Color(0xFFEFEFEA),
    border: Color(0xFFE7E7E1),
    borderStrong: Color(0xFFD5D5CD),
    text: Color(0xFF191A1C),
    textMuted: Color(0xFF5E6368),
    textFaint: Color(0xFF8C9197),
    accent: Color(0xFFE4580B),
    accentHover: Color(0xFFC94C08),
    accentSoft: Color(0xFFFCEFE5),
    onAccent: Color(0xFFFFFFFF),
    green: Color(0xFF1B7F4F),
    greenSoft: Color(0xFFE9F6EF),
    red: Color(0xFFC23B32),
    redSoft: Color(0xFFFBECEA),
    yellow: Color(0xFFA15C07),
    yellowSoft: Color(0xFFFBF3E3),
    blue: Color(0xFF2F6BDE),
    blueSoft: Color(0xFFEBF1FD),
  );

  static const dark = AppColors(
    bg: Color(0xFF0C0D0F),
    panel: Color(0xFF111215),
    card: Color(0xFF16181C),
    inset: Color(0xFF0E0F12),
    hover: Color(0xFF1D2025),
    border: Color(0xFF26282E),
    borderStrong: Color(0xFF353941),
    text: Color(0xFFECEEF1),
    textMuted: Color(0xFFA2A7AF),
    textFaint: Color(0xFF6E747C),
    accent: Color(0xFFFF7A1A),
    accentHover: Color(0xFFFF8F3D),
    accentSoft: Color(0xFF26170E),
    onAccent: Color(0xFF1A1209),
    green: Color(0xFF3DD68C),
    greenSoft: Color(0xFF10251B),
    red: Color(0xFFF0716B),
    redSoft: Color(0xFF2A1515),
    yellow: Color(0xFFE8B45C),
    yellowSoft: Color(0xFF251D10),
    blue: Color(0xFF7FA4FF),
    blueSoft: Color(0xFF141C2E),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(covariant AppColors? other, double t) => other == null || t < 0.5 ? this : other;
}

extension AppColorsContext on BuildContext {
  AppColors get c => Theme.of(this).extension<AppColors>()!;
}

class ThemeController extends ChangeNotifier {
  ThemeController._();

  static final ThemeController instance = ThemeController._();

  ThemeMode _mode = ThemeMode.light;
  AppSettings? _settings;

  ThemeMode get mode => _mode;

  void attach(AppSettings settings) {
    _settings = settings;
    _mode = parse(settings.themeMode);
  }

  Future<void> setMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    final settings = _settings;
    if (settings != null) {
      settings.themeMode = mode.name;
      SettingsStore.save(settings);
    }
  }

  static ThemeMode parse(String? value) => switch (value) {
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => ThemeMode.light,
      };
}

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.light ? AppColors.light : AppColors.dark;
  final base = ThemeData(
    brightness: brightness,
    useMaterial3: true,
    fontFamily: kUiFont,
    fontFamilyFallback: kUiFontFallback,
  );
  return base.copyWith(
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    dividerColor: c.border,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
    extensions: [c],
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: c.onAccent,
      secondary: c.green,
      onSecondary: c.card,
      error: c.red,
      onError: c.card,
      surface: c.card,
      onSurface: c.text,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.accent,
      selectionColor: c.accent.withValues(alpha: 0.25),
      selectionHandleColor: c.accent,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: const WidgetStatePropertyAll(8),
      radius: const Radius.circular(8),
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => c.textFaint.withValues(
          alpha: states.contains(WidgetState.hovered) ? 0.45 : 0.22,
        ),
      ),
      trackColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: c.isDark ? const Color(0xFF23262C) : const Color(0xFF23262C),
        borderRadius: BorderRadius.circular(6),
      ),
      textStyle: const TextStyle(
        fontFamily: kUiFont,
        fontFamilyFallback: kUiFontFallback,
        color: Color(0xFFF2F3F5),
        fontSize: 11.5,
      ),
      waitDuration: const Duration(milliseconds: 450),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.card,
      contentTextStyle: TextStyle(
        fontFamily: kUiFont,
        fontFamilyFallback: kUiFontFallback,
        color: c.text,
        fontSize: 12.5,
      ),
    ),
  );
}

BoxDecoration surfaceDecoration(
  BuildContext context, {
  double radius = 14,
  bool raised = false,
  Color? color,
  Color? borderColor,
}) {
  final c = context.c;
  return BoxDecoration(
    color: color ?? c.card,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: borderColor ?? c.border),
    boxShadow: raised
        ? [
            BoxShadow(
              color: c.isDark ? const Color(0x40000000) : const Color(0x12000000),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ]
        : null,
  );
}

TextStyle monoStyle(
  BuildContext context, {
  double size = 11.5,
  Color? color,
  FontWeight weight = FontWeight.w400,
}) {
  return TextStyle(
    fontFamily: 'Cascadia Mono',
    fontFamilyFallback: const ['Consolas', kUiFont, 'Microsoft YaHei UI'],
    fontSize: size,
    color: color ?? context.c.textMuted,
    letterSpacing: 0,
    height: 1.45,
    fontWeight: weight,
  );
}
