// lib/design/components/app_button.dart
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/design.dart';

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.onPressed,
    this.type = EButtonType.primary,
    this.isExpanded = false,
    this.text,
    this.icon,
    this.tooltip,
    this.color,
  });

  final VoidCallback? onPressed;
  final EButtonType type;
  final bool isExpanded;
  final String? text;
  final IconData? icon;
  final String? tooltip;
  final Color? color;

  static bool get isIOS => GetPlatform.isIOS;

  @override
  Widget build(BuildContext context) {
    final button = _buildButton(context);

    return isExpanded
        ? SizedBox(width: double.infinity, child: button)
        : button;
  }

  Widget _buildButton(BuildContext context) {
    final child = _buildContent(context);

    switch (type) {
      case EButtonType.primary:
        return _InteractivePrimaryButton(onPressed: onPressed, child: child);

      case EButtonType.neon:
        return _InteractiveNeonButton(onPressed: onPressed, child: child);

      case EButtonType.secondary:
        return _InteractiveSecondaryButton(onPressed: onPressed, child: child);

      case EButtonType.tertiary:
      case EButtonType.text:
        return osTextButton(onPressed: onPressed, child: child);

      case EButtonType.icon:
        return osIconButton(
          onPressed: onPressed,
          icon: icon!,
          tooltip: tooltip,
          color: color,
        );

      case EButtonType.google:
        return osGoogleButton(onPressed: onPressed, child: child);
    }
  }

  Widget _buildContent(BuildContext context) {
    if (type == EButtonType.google) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppImage.asset(
            Design.media.googleLogo,
            height: Design.spacing.iconMedium,
            width: Design.spacing.iconMedium,
          ),
          SizedBox(width: Design.spacing.sm),
          Text(
            text ?? AppLocales.auth.initial.continueWithGoogle.tr,
            style: context.typo.bodyMedium,
          ),
        ],
      );
    }

    if (icon != null && text != null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18),
          SizedBox(width: Design.spacing.sm),
          Text(text!, style: Design.typo.button),
        ],
      );
    }

    return Text(text ?? '', style: Design.typo.button);
  }

  static Widget osTextButton({
    required VoidCallback? onPressed,
    required Widget child,
  }) {
    if (isIOS) {
      final fgColor = Get.theme.colorScheme.primary;
      return CupertinoButton(
        onPressed: onPressed,
        padding: EdgeInsets.symmetric(
          horizontal: Design.spacing.sm,
          vertical: Design.spacing.sm,
        ),
        child: IconTheme.merge(
          data: IconThemeData(color: fgColor),
          child: DefaultTextStyle(
            style: Design.typo.labelLarge.copyWith(color: fgColor),
            child: child,
          ),
        ),
      );
    }
    return TextButton(
      onPressed: onPressed,
      style: Design.styles.buttonText,
      child: child,
    );
  }

  static Widget osIconButton({
    required VoidCallback? onPressed,
    required IconData icon,
    String? tooltip,
    Color? color,
  }) {
    final iconColor = color ?? Get.theme.colorScheme.onSurface;
    if (isIOS) {
      return CupertinoButton(
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        child: Icon(icon, color: iconColor),
      );
    }
    return IconButton(
      onPressed: onPressed,
      icon: Icon(icon, color: iconColor),
      tooltip: tooltip,
    );
  }

  static Widget osGoogleButton({
    required VoidCallback? onPressed,
    required Widget child,
  }) {
    if (isIOS) {
      return Container(
        height: Design.spacing.buttonHeight,
        decoration: BoxDecoration(
          color: Get.theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(Design.spacing.radiusMedium),
          border: Border.all(color: Get.theme.colorScheme.outline),
        ),
        child: CupertinoButton(
          onPressed: onPressed,
          padding: EdgeInsets.symmetric(
            horizontal: Design.spacing.xl,
            vertical: Design.spacing.md,
          ),
          child: child,
        ),
      );
    }
    return SizedBox(
      height: Design.spacing.buttonHeight,
      child: OutlinedButton(
        onPressed: onPressed,
        style: Design.styles.buttonGoogle,
        child: child,
      ),
    );
  }
}

/// Interactive Primary Button with crisp solid idle state and touch Press & Hold neon glow reaction
class _InteractivePrimaryButton extends StatefulWidget {
  const _InteractivePrimaryButton({
    required this.onPressed,
    required this.child,
  });

  final VoidCallback? onPressed;
  final Widget child;

  @override
  State<_InteractivePrimaryButton> createState() =>
      _InteractivePrimaryButtonState();
}

class _InteractivePrimaryButtonState extends State<_InteractivePrimaryButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.onPressed != null;

    return AnimatedScale(
      scale: (_isPressed && isEnabled) ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: isEnabled
              ? (_isPressed
                  ? Design.colors.primary.withValues(alpha: 0.9)
                  : Design.colors.primary)
              : Design.colors.primary.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(Design.spacing.radiusMedium),
          boxShadow: (_isPressed && isEnabled)
              ? Design.colors.shadows.neon
              : const [],
        ),
        child: Material(
          color: Design.colors.transparent,
          child: InkWell(
            onTap: widget.onPressed,
            onHighlightChanged: (highlighted) {
              if (isEnabled) {
                setState(() => _isPressed = highlighted);
              }
            },
            borderRadius: BorderRadius.circular(Design.spacing.radiusMedium),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: Design.spacing.xl,
                vertical: Design.spacing.md,
              ),
              child: Center(
                child: IconTheme.merge(
                  data: IconThemeData(
                    color: isEnabled
                        ? context.colors.onPrimary
                        : context.colors.onPrimary.withValues(alpha: 0.6),
                  ),
                  child: DefaultTextStyle(
                    style: Design.typo.button.copyWith(
                      color: isEnabled
                          ? context.colors.onPrimary
                          : context.colors.onPrimary.withValues(alpha: 0.6),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                    child: widget.child,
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

/// Interactive Neon Button with touch Press & Hold animated glow reaction
class _InteractiveNeonButton extends StatefulWidget {
  const _InteractiveNeonButton({
    required this.onPressed,
    required this.child,
  });

  final VoidCallback? onPressed;
  final Widget child;

  @override
  State<_InteractiveNeonButton> createState() => _InteractiveNeonButtonState();
}

class _InteractiveNeonButtonState extends State<_InteractiveNeonButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.onPressed != null;
    final colors = context.colors;

    return AnimatedScale(
      scale: (_isPressed && isEnabled) ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: (_isPressed && isEnabled)
              ? Design.colors.primary
              : colors.glassCard,
          borderRadius: BorderRadius.circular(Design.spacing.radiusMedium),
          border: Border.all(
            color: (_isPressed && isEnabled)
                ? Design.colors.primary
                : colors.glassBorder,
            width: 1,
          ),
          boxShadow: (_isPressed && isEnabled)
              ? Design.colors.shadows.neon
              : colors.cardShadow,
        ),
        child: Material(
          color: Design.colors.transparent,
          child: InkWell(
            onTap: widget.onPressed,
            onHighlightChanged: (highlighted) {
              if (isEnabled) {
                setState(() => _isPressed = highlighted);
              }
            },
            borderRadius: BorderRadius.circular(Design.spacing.radiusMedium),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: Design.spacing.xl,
                vertical: Design.spacing.md,
              ),
              child: Center(
                child: IconTheme.merge(
                  data: IconThemeData(
                    color: (_isPressed && isEnabled)
                        ? colors.onPrimary
                        : (isEnabled ? colors.textPrimary : colors.textMuted),
                  ),
                  child: DefaultTextStyle(
                    style: Design.typo.button.copyWith(
                      color: (_isPressed && isEnabled)
                          ? colors.onPrimary
                          : (isEnabled ? colors.textPrimary : colors.textMuted),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                    child: widget.child,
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

/// Interactive Secondary Button with touch Press & Hold feedback
class _InteractiveSecondaryButton extends StatefulWidget {
  const _InteractiveSecondaryButton({
    required this.onPressed,
    required this.child,
  });

  final VoidCallback? onPressed;
  final Widget child;

  @override
  State<_InteractiveSecondaryButton> createState() =>
      _InteractiveSecondaryButtonState();
}

class _InteractiveSecondaryButtonState
    extends State<_InteractiveSecondaryButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.onPressed != null;

    return AnimatedScale(
      scale: (_isPressed && isEnabled) ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: (_isPressed && isEnabled)
              ? Design.colors.primary.withValues(alpha: 0.15)
              : Design.colors.transparent,
          borderRadius: BorderRadius.circular(Design.spacing.radiusMedium),
          border: Border.all(
            color: isEnabled
                ? Design.colors.primary
                : Design.colors.primary.withValues(alpha: 0.4),
            width: 1.5,
          ),
          boxShadow: (_isPressed && isEnabled)
              ? Design.colors.shadows.neon
              : const [],
        ),
        child: Material(
          color: Design.colors.transparent,
          child: InkWell(
            onTap: widget.onPressed,
            onHighlightChanged: (highlighted) {
              if (isEnabled) {
                setState(() => _isPressed = highlighted);
              }
            },
            borderRadius: BorderRadius.circular(Design.spacing.radiusMedium),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: Design.spacing.xl,
                vertical: Design.spacing.md,
              ),
              child: Center(
                child: IconTheme.merge(
                  data: IconThemeData(
                    color: isEnabled
                        ? Design.colors.primary
                        : Design.colors.primary.withValues(alpha: 0.4),
                  ),
                  child: DefaultTextStyle(
                    style: Design.typo.button.copyWith(
                      color: isEnabled
                          ? Design.colors.primary
                          : Design.colors.primary.withValues(alpha: 0.4),
                      fontWeight: FontWeight.w600,
                    ),
                    child: widget.child,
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
