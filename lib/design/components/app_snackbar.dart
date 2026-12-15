// lib/design/components/app_snackbar.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import '../design.dart';

/// Top-overlay toast with safe disposal guards, replacing `Get.rawSnackbar`
/// (whose internal swipe-reset timer calls `AnimationController.reset()` after
/// dispose).
class AppSnackbar {
  AppSnackbar._();

  static OverlayEntry? _activeEntry;
  static int _activeGeneration = 0;

  static bool get isIOS => GetPlatform.isIOS;

  static void dismiss() {
    _activeGeneration++;
    final entry = _activeEntry;
    _activeEntry = null;
    if (entry == null) return;
    try {
      entry.remove();
    } catch (_) {}
  }

  static void error(
    String message, {
    dynamic e,
    StackTrace? stk,
    VoidCallback? onTap,
  }) {
    _logError(message, e, stk);
    _show(
      title: AppLocales.common.error.tr,
      message: message,
      background: Design.colors.error.withValues(alpha: 0.12),
      foreground: Design.colors.error,
      icon: Design.icons.error,
      onTap: onTap,
    );
  }

  static void success(String message, {VoidCallback? onTap}) {
    _show(
      title: AppLocales.common.success.tr,
      message: message,
      background: Design.colors.success.withValues(alpha: 0.12),
      foreground: Design.colors.success,
      icon: Design.icons.check,
      onTap: onTap,
    );
  }

  static void warning(String message, {VoidCallback? onTap}) {
    _show(
      title: AppLocales.common.warning.tr,
      message: message,
      background: Design.colors.warning.withValues(alpha: 0.12),
      foreground: Design.colors.warning,
      icon: Design.icons.warning,
      onTap: onTap,
    );
  }

  static void info(String message, {VoidCallback? onTap}) {
    _show(
      title: AppLocales.common.info.tr,
      message: message,
      background: Design.colors.primary.withValues(alpha: 0.12),
      foreground: Design.colors.primary,
      icon: Design.icons.info,
      onTap: onTap,
    );
  }

  static void _show({
    required String title,
    required String message,
    required Color background,
    required Color foreground,
    required IconData icon,
    Duration? duration,
    VoidCallback? onTap,
  }) {
    final context = Get.context;
    if (context == null || !context.mounted) return;

    final overlay =
        Overlay.maybeOf(context, rootOverlay: true) ??
        Get.key.currentState?.overlay;
    if (overlay == null || !overlay.mounted) return;

    dismiss();
    final generation = _activeGeneration;

    void handleDismissed() {
      if (generation != _activeGeneration) return;
      dismiss();
    }

    final resolvedBackground = Color.alphaBlend(
      background,
      Theme.of(context).colorScheme.surface,
    );

    final entry = OverlayEntry(
      builder: (_) => _AppSnackbarBanner(
        title: title,
        message: message,
        background: resolvedBackground,
        foreground: foreground,
        icon: icon,
        duration: duration ?? Design.timers.snackbar,
        onTap: onTap,
        onDismissed: handleDismissed,
      ),
    );
    _activeEntry = entry;
    overlay.insert(entry);
  }

  // ===== PRIVATE LOGGING =====
  static void _logError(String message, dynamic e, StackTrace? stk) {
    if (Get.testMode) return;

    final buffer = StringBuffer();
    buffer.writeln(
      '═══════════════════════════════════════════════════════════',
    );
    buffer.writeln('❌ ERROR ===> $message');
    buffer.writeln(
      '───────────────────────────────────────────────────────────',
    );

    buffer.writeln('📦 Error ===> $e');
    buffer.writeln('📦 Type ===> ${e.runtimeType}');

    if (stk != null) {
      buffer.writeln(
        '───────────────────────────────────────────────────────────',
      );
      buffer.writeln('📚 Stack Trace:');
      buffer.writeln(stk.toString());
    }

    debugPrint(buffer.toString());
  }
}

class _AppSnackbarBanner extends StatefulWidget {
  const _AppSnackbarBanner({
    required this.title,
    required this.message,
    required this.background,
    required this.foreground,
    required this.icon,
    required this.duration,
    this.onTap,
    required this.onDismissed,
  });

  final String title;
  final String message;
  final Color background;
  final Color foreground;
  final IconData icon;
  final Duration duration;
  final VoidCallback? onTap;
  final VoidCallback onDismissed;

  @override
  State<_AppSnackbarBanner> createState() => _AppSnackbarBannerState();
}

class _AppSnackbarBannerState extends State<_AppSnackbarBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  Timer? _autoHideTimer;
  bool _disposed = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 180),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -0.35),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
    );
    _fade = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );

    _controller.forward();
    _autoHideTimer = Timer(widget.duration, _dismissAnimated);
  }

  @override
  void dispose() {
    _disposed = true;
    _autoHideTimer?.cancel();
    _autoHideTimer = null;
    _controller.dispose();
    super.dispose();
  }

  void _dismissAnimated() {
    if (_disposed || _closing || !mounted) return;
    _closing = true;
    _autoHideTimer?.cancel();
    _autoHideTimer = null;
    _controller.reverse().then((_) {
      if (!_disposed && mounted) {
        widget.onDismissed();
      }
    });
  }

  void _dismissImmediate() {
    if (_disposed || _closing || !mounted) return;
    _closing = true;
    _autoHideTimer?.cancel();
    _autoHideTimer = null;
    widget.onDismissed();
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return Positioned(
      top: topInset + Design.spacing.sm,
      left: Design.spacing.lg,
      right: Design.spacing.lg,
      child: Material(
        type: MaterialType.transparency,
        child: FadeTransition(
          opacity: _fade,
          child: SlideTransition(
            position: _slide,
            child: Dismissible(
              key: const ValueKey('app_snackbar_banner'),
              direction: DismissDirection.up,
              onDismissed: (_) => _dismissImmediate(),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  _dismissImmediate();
                  widget.onTap?.call();
                },
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: Design.spacing.lg,
                    vertical: Design.spacing.md,
                  ),
                  decoration: BoxDecoration(
                    color: widget.background,
                    borderRadius: BorderRadius.circular(
                      Design.spacing.radiusMedium,
                    ),
                    border: Border.all(
                      color: widget.foreground.withValues(alpha: 0.25),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(widget.icon, color: widget.foreground, size: 20),
                      SizedBox(width: Design.spacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.title,
                              style: Design.typo.labelLarge.copyWith(
                                color: widget.foreground,
                              ),
                            ),
                            SizedBox(height: Design.spacing.xs),
                            Text(
                              widget.message,
                              style: Design.typo.bodyMedium.copyWith(
                                color: widget.foreground,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
