// lib/design/components/app_tooltip.dart
import 'package:flutter/material.dart';
import '../design.dart';

/// Canonical tooltip component mirroring Web's `Tooltip.tsx`.
///
/// When [child] is omitted, renders the standard info icon (`Design.icons.info`)
/// that triggers the tooltip on tap or hover.
class AppTooltip extends StatelessWidget {
  const AppTooltip({
    super.key,
    this.content,
    this.child,
    this.iconSize = 14.0,
    this.iconColor,
  });

  final String? content;
  final Widget? child;
  final double iconSize;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final text = content?.trim();
    if (text == null || text.isEmpty) {
      return child ?? const SizedBox.shrink();
    }

    final colors = context.colors;

    return Tooltip(
      message: text,
      triggerMode: TooltipTriggerMode.tap,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(Design.spacing.radiusSmall),
        border: Border.all(color: colors.border),
      ),
      textStyle: context.typo.caption.copyWith(color: colors.textPrimary),
      child:
          child ??
          Icon(
            Design.icons.info,
            size: iconSize,
            color: iconColor ?? colors.textMuted,
          ),
    );
  }
}
