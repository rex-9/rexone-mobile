// lib/design/components/app_image.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:rexone_mobile/helpers/helpers.dart';
import 'package:rexone_mobile/locales/locales.dart';

class AppImage extends StatefulWidget {
  final String? url;
  final String? asset;
  final double? width;
  final double? height;
  final BoxFit fit;
  final AlignmentGeometry alignment;
  final BorderRadius? borderRadius;
  final Widget? placeholder;
  final Widget? fallback;

  const AppImage({
    super.key,
    this.url,
    this.asset,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.borderRadius,
    this.placeholder,
    this.fallback,
  });

  const AppImage.asset(
    this.asset, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.borderRadius,
    this.placeholder,
    this.fallback,
  }) : url = null;

  const AppImage.network(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.borderRadius,
    this.placeholder,
    this.fallback,
  }) : asset = null;

  @override
  State<AppImage> createState() => _AppImageState();
}

class _AppImageState extends State<AppImage> {
  int _retryAttempt = 0;

  void _retryNetworkLoad(String normalizedUrl, Map<String, String> headers) {
    final provider = NetworkImage(
      normalizedUrl,
      headers: headers.isEmpty ? null : headers,
    );
    PaintingBinding.instance.imageCache.evict(provider);
    if (mounted) {
      setState(() => _retryAttempt++);
    }
  }

  Widget _buildLoading() {
    return widget.placeholder ??
        _AppImageLoadingPlaceholder(
          width: widget.width,
          height: widget.height,
          borderRadius: widget.borderRadius,
        );
  }

  Widget _buildError({VoidCallback? onRetry}) {
    return widget.fallback ??
        _AppImageErrorPlaceholder(
          width: widget.width,
          height: widget.height,
          borderRadius: widget.borderRadius,
          onRetry: onRetry,
        );
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final url = widget.url;
    final effectiveAsset =
        widget.asset ?? (url != null && url.startsWith('assets/') ? url : null);

    Widget imageWidget;
    if (effectiveAsset != null && effectiveAsset.trim().isNotEmpty) {
      imageWidget = Image.asset(
        effectiveAsset,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        alignment: widget.alignment,
        errorBuilder: (context, error, stackTrace) => _buildError(),
      );
    } else if (url == null || url.trim().isEmpty) {
      imageWidget = _buildError();
    } else if (url.startsWith('file://') || url.startsWith('/')) {
      String path;
      try {
        path = url.startsWith('file://') ? Uri.parse(url).toFilePath() : url;
      } catch (_) {
        path = '';
      }
      if (path.isEmpty) {
        imageWidget = _buildError();
      } else {
        imageWidget = Image.file(
          File(path),
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          alignment: widget.alignment,
          errorBuilder: (context, error, stackTrace) => _buildError(),
        );
      }
    } else {
      final normalizedUrl = UrlHelper.normalize(url);
      final headers = UrlHelper.headersFor(normalizedUrl);
      imageWidget = Image.network(
        normalizedUrl,
        key: ValueKey('$normalizedUrl#$_retryAttempt'),
        headers: headers.isEmpty ? null : headers,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        alignment: widget.alignment,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || reducedMotion) return child;
          if (frame == null) return _buildLoading();
          return TweenAnimationBuilder<double>(
            key: ValueKey('fade_$normalizedUrl#$_retryAttempt'),
            tween: Tween<double>(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            builder: (context, value, content) =>
                Opacity(opacity: value, child: content),
            child: child,
          );
        },
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return _buildLoading();
        },
        errorBuilder: (context, error, stackTrace) => _buildError(
          onRetry: () => _retryNetworkLoad(normalizedUrl, headers),
        ),
      );
    }

    if (widget.borderRadius != null) {
      return ClipRRect(
        borderRadius: widget.borderRadius!,
        child: imageWidget,
      );
    }

    return imageWidget;
  }
}

class _AppImageLoadingPlaceholder extends StatefulWidget {
  const _AppImageLoadingPlaceholder({
    this.width,
    this.height,
    this.borderRadius,
  });

  final double? width;
  final double? height;
  final BorderRadius? borderRadius;

  @override
  State<_AppImageLoadingPlaceholder> createState() =>
      _AppImageLoadingPlaceholderState();
}

class _AppImageLoadingPlaceholderState
    extends State<_AppImageLoadingPlaceholder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final baseColor = colors.surface;
    final shimmerColor = Color.lerp(colors.surface, colors.divider, 0.72)!;

    return LayoutBuilder(
      builder: (context, constraints) {
        final resolvedWidth = widget.width ??
            (constraints.hasBoundedWidth ? constraints.maxWidth : 200.0);
        final resolvedHeight = widget.height ??
            (constraints.hasBoundedHeight ? constraints.maxHeight : 160.0);
        final minSide =
            resolvedWidth < resolvedHeight ? resolvedWidth : resolvedHeight;
        final showIcon = minSide >= 24;
        final iconSize = (minSide * 0.28).clamp(14.0, 28.0);

        return AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final shift = -1.5 + (_controller.value * 3.0);
            return Container(
              width: resolvedWidth,
              height: resolvedHeight,
              decoration: BoxDecoration(
                color: baseColor,
                borderRadius: widget.borderRadius,
                gradient: reducedMotion
                    ? null
                    : LinearGradient(
                        begin: Alignment(shift - 0.8, -0.2),
                        end: Alignment(shift + 0.8, 0.2),
                        colors: [baseColor, shimmerColor, baseColor],
                        stops: const [0.0, 0.5, 1.0],
                      ),
              ),
              child: child,
            );
          },
          child: showIcon
              ? Center(
                  child: Icon(
                    Design.icons.image,
                    size: iconSize,
                    color: colors.textMuted.withValues(alpha: 0.65),
                  ),
                )
              : null,
        );
      },
    );
  }
}

class _AppImageErrorPlaceholder extends StatelessWidget {
  const _AppImageErrorPlaceholder({
    this.width,
    this.height,
    this.borderRadius,
    this.onRetry,
  });

  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final resolvedWidth = width ??
            (constraints.hasBoundedWidth ? constraints.maxWidth : 200.0);
        final resolvedHeight = height ??
            (constraints.hasBoundedHeight ? constraints.maxHeight : 160.0);
        final minSide =
            resolvedWidth < resolvedHeight ? resolvedWidth : resolvedHeight;

        final isTiny = minSide < 44;
        final showLabel = resolvedHeight >= 96 && resolvedWidth >= 120;
        final showRetryPill =
            onRetry != null && resolvedHeight >= 128 && resolvedWidth >= 140;

        Widget content;
        if (isTiny) {
          content = Icon(
            Design.icons.brokenImage,
            size: (minSide * 0.48).clamp(12.0, 20.0),
            color: colors.textMuted,
          );
        } else {
          final badgeSize = showLabel ? 36.0 : (minSide * 0.52).clamp(28.0, 40.0);
          final iconSize = showLabel ? 18.0 : (badgeSize * 0.5).clamp(14.0, 20.0);

          content = Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: badgeSize,
                  height: badgeSize,
                  decoration: BoxDecoration(
                    color: colors.error.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Design.icons.brokenImage,
                    size: iconSize,
                    color: colors.error.withValues(alpha: 0.85),
                  ),
                ),
                if (showLabel) ...[
                  const SizedBox(height: 8),
                  Text(
                    AppLocales.common.imageLoadFailed.tr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: context.typo.caption.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (showRetryPill) ...[
                  const SizedBox(height: 8),
                  Container(
                    constraints: const BoxConstraints(minHeight: 32),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: colors.primary.withValues(alpha: 0.28),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Design.icons.refresh,
                          size: 13,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            AppLocales.common.tapToRetry.tr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.typo.caption.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        }

        final box = Container(
          width: resolvedWidth,
          height: resolvedHeight,
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: borderRadius,
            border: Border.all(
              color: colors.border.withValues(alpha: 0.45),
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: content,
        );

        if (onRetry == null) return box;

        return Semantics(
          button: true,
          label: AppLocales.common.tapToRetry.tr,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onRetry,
            child: box,
          ),
        );
      },
    );
  }
}
