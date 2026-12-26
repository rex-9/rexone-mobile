// lib/modules/ai/components/ai_thinking_badge.dart
import 'package:flutter/material.dart';
import 'package:rexone_mobile/design/design.dart';

/// Quiet, compact indicator shown on processing chat rooms and active turns.
class AiThinkingBadge extends StatelessWidget {
  const AiThinkingBadge({super.key, this.label = 'Thinking...'});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: Design.spacing.sm,
        vertical: Design.spacing.xs / 2,
      ),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(Design.spacing.radiusSmall),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 10,
            height: 10,
            child: CircularProgressIndicator(
              strokeWidth: 1.6,
              valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
            ),
          ),
          SizedBox(width: Design.spacing.xs),
          Text(
            label,
            style: context.typo.caption.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
