// lib/design/components/app_markdown.dart
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:url_launcher/url_launcher.dart';

/// Theme-aware Markdown renderer for AI chat responses.
class AppMarkdown extends StatelessWidget {
  const AppMarkdown({
    super.key,
    required this.data,
    this.textColor,
    this.selectable = true,
  });

  final String data;
  final Color? textColor;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final typo = context.typo;
    final baseColor = textColor ?? colors.textPrimary;

    final styleSheet = MarkdownStyleSheet(
      p: typo.bodyMedium.copyWith(color: baseColor, height: 1.48),
      h1: typo.headline2.copyWith(color: baseColor, height: 1.3),
      h2: typo.headline3.copyWith(color: baseColor, height: 1.35),
      h3: typo.bodyLarge.copyWith(
        color: baseColor,
        fontWeight: FontWeight.w700,
        height: 1.35,
      ),
      strong: typo.bodyMedium.copyWith(
        color: baseColor,
        fontWeight: FontWeight.w700,
      ),
      em: typo.bodyMedium.copyWith(
        color: baseColor,
        fontStyle: FontStyle.italic,
      ),
      listBullet: typo.bodyMedium.copyWith(color: colors.primary),
      blockquote: typo.bodyMedium.copyWith(
        color: colors.textSecondary,
        fontStyle: FontStyle.italic,
      ),
      blockquoteDecoration: BoxDecoration(
        color: colors.surfaceVariant.withValues(alpha: 0.45),
        border: Border(
          left: BorderSide(color: colors.primary, width: 3),
        ),
        borderRadius: BorderRadius.circular(Design.spacing.radiusSmall),
      ),
      code: typo.bodySmall.copyWith(
        color: colors.primary,
        fontFamily: 'monospace',
        backgroundColor: colors.surfaceVariant.withValues(alpha: 0.65),
      ),
      codeblockPadding: EdgeInsets.all(Design.spacing.md),
      codeblockDecoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(Design.spacing.radiusSmall),
        border: Border.all(color: colors.border),
      ),
      tableBorder: TableBorder.all(color: colors.border, width: 1),
      tableHead: typo.bodySmall.copyWith(
        color: baseColor,
        fontWeight: FontWeight.w700,
      ),
      tableBody: typo.bodySmall.copyWith(color: baseColor),
      tableCellsPadding: EdgeInsets.symmetric(
        horizontal: Design.spacing.sm,
        vertical: Design.spacing.xs,
      ),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colors.divider, width: 1),
        ),
      ),
      a: typo.bodyMedium.copyWith(
        color: colors.primary,
        decoration: TextDecoration.underline,
      ),
    );

    return MarkdownBody(
      data: data,
      selectable: selectable,
      softLineBreak: true,
      styleSheet: styleSheet,
      onTapLink: (_, href, _) {
        if (href == null || href.trim().isEmpty) return;
        final uri = Uri.tryParse(href.trim());
        if (uri != null) {
          launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
    );
  }
}
