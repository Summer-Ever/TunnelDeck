import 'package:flutter/material.dart';

import 'theme.dart';

enum ButtonVariant { primary, secondary, ghost, danger }

class AppButton extends StatefulWidget {
  const AppButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.variant = ButtonVariant.secondary,
    this.small = false,
    this.loading = false,
    this.expand = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final ButtonVariant variant;
  final bool small;
  final bool loading;
  final bool expand;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final enabled = widget.onPressed != null && !widget.loading;
    final height = widget.small ? 29.0 : 34.0;
    final hPad = widget.small ? 10.0 : 13.0;

    late Color bg;
    late Color fg;
    Border? border;
    List<BoxShadow>? shadow;

    switch (widget.variant) {
      case ButtonVariant.primary:
        bg = _hover && enabled ? c.accentHover : c.accent;
        fg = c.onAccent;
        shadow = enabled
            ? [
                BoxShadow(
                  color: c.accent.withValues(alpha: c.isDark ? 0.28 : 0.22),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ]
            : null;
      case ButtonVariant.secondary:
        bg = _hover && enabled ? c.hover : c.card;
        fg = enabled ? c.text : c.textFaint;
        border = Border.all(color: _hover && enabled ? c.borderStrong : c.border);
      case ButtonVariant.ghost:
        bg = _hover && enabled ? c.hover : Colors.transparent;
        fg = enabled ? (_hover ? c.text : c.textMuted) : c.textFaint;
      case ButtonVariant.danger:
        bg = _hover && enabled ? c.redSoft : Colors.transparent;
        fg = enabled ? c.red : c.textFaint;
        border = Border.all(color: c.red.withValues(alpha: 0.28));
    }

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: enabled ? widget.onPressed : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          height: height,
          padding: EdgeInsets.symmetric(horizontal: hPad),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(7),
            border: border,
            boxShadow: shadow,
          ),
          child: Row(
            mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.loading)
                SizedBox(
                  width: widget.small ? 11 : 12,
                  height: widget.small ? 11 : 12,
                  child: CircularProgressIndicator(strokeWidth: 1.7, color: fg),
                )
              else if (widget.icon != null)
                Icon(widget.icon, size: widget.small ? 13.5 : 15, color: fg),
              if (widget.loading || widget.icon != null) SizedBox(width: widget.small ? 5 : 6),
              Text(
                widget.label,
                style: TextStyle(
                  color: fg,
                  fontSize: widget.small ? 11.8 : 12.5,
                  fontWeight: FontWeight.w500,
                  height: 1.1,
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AppIconButton extends StatefulWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.color,
    this.size = 30,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? color;
  final double size;

  @override
  State<AppIconButton> createState() => _AppIconButtonState();
}

class _AppIconButtonState extends State<AppIconButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final enabled = widget.onPressed != null;
    final fg = enabled
        ? (_hover ? c.text : (widget.color ?? c.textMuted))
        : c.textFaint;
    final child = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: _hover && enabled ? c.hover : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(widget.icon, size: widget.size * 0.5, color: fg),
        ),
      ),
    );
    if (widget.tooltip == null) return child;
    return Tooltip(message: widget.tooltip!, child: child);
  }
}

class AppToggle extends StatelessWidget {
  const AppToggle({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return MouseRegion(
      cursor: onChanged != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          width: 34,
          height: 20,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: value ? c.accent : (c.isDark ? c.borderStrong : const Color(0xFFD8D8D2)),
            borderRadius: BorderRadius.circular(20),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 2)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.background,
  });

  final String label;
  final Color color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: background ?? color.withValues(alpha: c.isDark ? 0.14 : 0.09),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  color: color,
                  fontSize: 10.8,
                  fontWeight: FontWeight.w500,
                  height: 1)),
        ],
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.child, this.padding = const EdgeInsets.all(20)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: surfaceDecoration(context, radius: 12),
      child: child,
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title, this.subtitle, this.trailing});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      color: c.text,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      height: 1.3)),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(subtitle!,
                    style: TextStyle(color: c.textFaint, fontSize: 11.5, height: 1.4)),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    this.hint,
    this.prefixIcon,
    this.suffix,
    this.onChanged,
    this.enabled = true,
    this.monospace = false,
    this.autofocus = false,
    this.onSubmitted,
    this.fontSize = 12.5,
  });

  final TextEditingController controller;
  final String? hint;
  final IconData? prefixIcon;
  final Widget? suffix;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final bool monospace;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TextField(
      controller: controller,
      enabled: enabled,
      autofocus: autofocus,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      cursorColor: c.accent,
      cursorWidth: 1.5,
      style: TextStyle(
        color: enabled ? c.text : c.textMuted,
        fontSize: fontSize,
        fontFamily: monospace ? 'Cascadia Mono' : null,
        fontFamilyFallback:
            monospace ? const ['Consolas', kUiFont, 'Microsoft YaHei UI'] : null,
        height: 1.35,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: c.textFaint, fontSize: 12.5),
        prefixIcon: prefixIcon == null
            ? null
            : Icon(prefixIcon, size: 15, color: c.textFaint),
        prefixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 18),
        suffixIcon: suffix,
        filled: true,
        fillColor: c.isDark ? c.inset : const Color(0xFFFFFFFF),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(7),
          borderSide: BorderSide(color: c.borderStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(7),
          borderSide: BorderSide(color: c.accent, width: 1.4),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(7),
          borderSide: BorderSide(color: c.border),
        ),
      ),
    );
  }
}

void showToast(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final c = context.c;
  messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(
      duration: Duration(seconds: error ? 6 : 3),
      margin: const EdgeInsets.all(20),
      width: 400,
      elevation: 0,
      backgroundColor: Colors.transparent,
      padding: EdgeInsets.zero,
      content: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: error ? c.red.withValues(alpha: 0.4) : c.borderStrong),
          boxShadow: [
            BoxShadow(
              color: c.isDark ? const Color(0x66000000) : const Color(0x1F000000),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(error ? Icons.error_outline : Icons.check_circle_outline,
                size: 16, color: error ? c.red : c.green),
            const SizedBox(width: 9),
            Expanded(
              child: Text(message,
                  style: TextStyle(color: c.text, fontSize: 12.3, height: 1.45)),
            ),
          ],
        ),
      ),
    ));
}
