// lib/modules/ai/pages/ai.page.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:rexone_mobile/models/asset.model.dart';

import '../ai.dart';

class AiPage extends StatefulWidget {
  const AiPage({super.key});

  @override
  State<AiPage> createState() => _AiPageState();
}

class _AiPageState extends State<AiPage> {
  late final AiController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.isRegistered<AiController>()
        ? Get.find<AiController>()
        : Get.put(AiController());
  }

  void _openImageLightbox(BuildContext context, AssetModel asset) {
    Get.dialog(
      Dialog(
        backgroundColor: Design.colors.black,
        insetPadding: EdgeInsets.all(Design.spacing.md),
        child: Stack(
          children: [
            InteractiveViewer(
              child: Center(
                child: Image.network(asset.url, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: Design.spacing.sm,
              right: Design.spacing.sm,
              child: IconButton(
                icon: Icon(Design.icons.close, color: Design.colors.white),
                onPressed: () => Get.back(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => AppPage(
        title: controller.currentRoomTitle.value,
        showBackButton: true,
        padding: EdgeInsets.zero,
        actions: [
          AppButton(
            type: EButtonType.icon,
            icon: Design.icons.deleteSweep,
            onPressed: () async {
              final ok = await AppDialog.confirm(
                context: context,
                title: AppLocales.setting.clearHistoryTitle.tr,
                message: AppLocales.setting.clearHistoryConfirmMsg.tr,
                confirmLabel: AppLocales.setting.confirmClear.tr,
              );
              if (ok) controller.clearHistory();
            },
          ),
        ],
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Obx(() {
                    final items = controller.displayMessages;
                    if (items.isEmpty && !controller.isProcessing.value) {
                      return _buildEmptyState(context);
                    }
                    return ListView.builder(
                      controller: controller.scrollController,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.all(Design.spacing.lg),
                      itemCount:
                          items.length + (controller.isProcessing.value ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == items.length &&
                            controller.isProcessing.value) {
                          return _buildThinkingBubble(context);
                        }
                        return _buildMessageBubble(context, items[index]);
                      },
                    );
                  }),
                  Positioned(
                    right: Design.spacing.md,
                    bottom: Design.spacing.md,
                    child: Obx(() {
                      final visible = controller.showScrollToBottom.value;
                      final colors = context.colors;
                      return IgnorePointer(
                        ignoring: !visible,
                        child: AnimatedOpacity(
                          opacity: visible ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 180),
                          child: AnimatedScale(
                            scale: visible ? 1.0 : 0.85,
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutCubic,
                            child: Material(
                              color: colors.surface,
                              shape: CircleBorder(
                                side: BorderSide(color: colors.border),
                              ),
                              elevation: 2,
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () =>
                                    controller.scrollToBottom(force: true),
                                child: SizedBox(
                                  width: 40,
                                  height: 40,
                                  child: Icon(
                                    Design.icons.chevronDown,
                                    size: 20,
                                    color: colors.primary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
            AppAskComposer(
              textController: controller.textController,
              draft: controller.draft,
              selectedCommands: controller.selectedCommands,
              presets: controller.presets,
              pendingAssets: controller.pendingAssets,
              isUploadingAttachment: controller.isUploadingAttachment,
              isProcessing: controller.isProcessing,
              isRecording: controller.isRecording,
              voiceLevel: controller.voiceLevel,
              dictationSeconds: controller.dictationSeconds,
              onChanged: controller.slashHelper.handleTextChanged,
              onToggleCommand: (cmd) => controller.slashHelper.toggleCommand(
                cmd,
                stripLeadingSlashQuery: true,
              ),
              onRemoveCommand: controller.slashHelper.removeCommand,
              onAttachTap: () => controller.pickAndUploadAttachment(context),
              onRemoveAsset: (asset) => controller.pendingAssets.remove(asset),
              onToggleMic: controller.toggleListening,
              onCancelMic: controller.cancelListening,
              onSend: controller.handleSend,
              onStopProcessing: controller.cancelProcessing,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(Design.spacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: colors.primary.withValues(alpha: 0.24),
                ),
              ),
              child: Icon(
                Design.icons.sparkles,
                size: 26,
                color: colors.primary,
              ),
            ),
            SizedBox(height: Design.spacing.md),
            Text(
              AppLocales.ai.title.tr,
              textAlign: TextAlign.center,
              style: context.typo.headline4.copyWith(
                color: colors.textPrimary,
              ),
            ),
            SizedBox(height: Design.spacing.xs),
            Text(
              AppLocales.ai.defaultGreeting.tr,
              textAlign: TextAlign.center,
              style: context.typo.bodyMedium.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(BuildContext context, AiMessageModel msg) {
    final isUser = msg.isUser;
    final colors = context.colors;
    final attachments = msg.nonTtsAssets;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(bottom: Design.spacing.md),
        padding: EdgeInsets.symmetric(
          horizontal: Design.spacing.lg,
          vertical: Design.spacing.md,
        ),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.84,
        ),
        decoration: BoxDecoration(
          color: isUser ? colors.primary : colors.surface,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(Design.spacing.radiusMedium),
            bottomLeft: Radius.circular(Design.spacing.radiusMedium),
            bottomRight: Radius.circular(Design.spacing.radiusMedium),
            topRight: Radius.circular(
              isUser ? Design.spacing.radiusSmall : Design.spacing.radiusMedium,
            ),
          ),
          border: isUser ? null : Border.all(color: colors.border),
          boxShadow: isUser
              ? Design.colors.shadows.neon
              : Design.colors.shadows.sm,
        ),
        child: Column(
          crossAxisAlignment:
              isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (attachments.isNotEmpty) ...[
              Wrap(
                spacing: Design.spacing.xs,
                runSpacing: Design.spacing.xs,
                children: [
                  for (final asset in attachments)
                    if (asset.isImageMedia)
                      GestureDetector(
                        onTap: () => _openImageLightbox(context, asset),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(
                            Design.spacing.radiusSmall,
                          ),
                          child: Image.network(
                            asset.url,
                            width: 140,
                            height: 100,
                            fit: BoxFit.cover,
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: Design.spacing.sm,
                          vertical: Design.spacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: isUser
                              ? Design.colors.black.withValues(alpha: 0.14)
                              : colors.surfaceVariant.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(
                            Design.spacing.radiusSmall,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              asset.isAudioMedia
                                  ? Design.icons.audioTrack
                                  : Design.icons.document,
                              size: 16,
                              color: isUser
                                  ? colors.colorScheme.onPrimary
                                  : colors.textSecondary,
                            ),
                            SizedBox(width: Design.spacing.xs),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 160),
                              child: Text(
                                asset.title ?? asset.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.typo.caption.copyWith(
                                  color: isUser
                                      ? colors.colorScheme.onPrimary
                                      : colors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
              SizedBox(height: Design.spacing.sm),
            ],
            if (isUser)
              SelectableText(
                msg.content,
                style: context.typo.bodyMedium.copyWith(
                  color: colors.colorScheme.onPrimary,
                ),
              )
            else
              AppMarkdown(data: msg.content),
            if (msg.isFailed) ...[
              SizedBox(height: Design.spacing.xs),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppLocales.ai.aiResponseFailed.tr,
                    style: context.typo.caption.copyWith(
                      color: isUser
                          ? colors.colorScheme.onPrimary
                          : colors.error,
                    ),
                  ),
                  SizedBox(width: Design.spacing.xs),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.symmetric(
                        horizontal: Design.spacing.xs,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => controller.retryMessage(msg),
                    child: Text(
                      AppLocales.ai.retry.tr,
                      style: context.typo.caption.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isUser
                            ? colors.colorScheme.onPrimary
                            : colors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ] else if (msg.isCancelled) ...[
              SizedBox(height: Design.spacing.xs),
              Text(
                AppLocales.ai.stopped.tr,
                style: context.typo.caption.copyWith(
                  color: isUser
                      ? colors.colorScheme.onPrimary.withValues(alpha: 0.85)
                      : colors.textSecondary,
                ),
              ),
            ],
            if (!isUser && msg.content.trim().isNotEmpty) ...[
              SizedBox(height: Design.spacing.xs),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints(
                      minWidth: Design.spacing.xxxl,
                      minHeight: Design.spacing.xxxl,
                    ),
                    icon: Icon(
                      Design.icons.copy,
                      size: Design.spacing.iconSmall,
                      color: colors.textSecondary,
                    ),
                    tooltip: AppLocales.ai.copy.tr,
                    onPressed: () => controller.copyMessage(msg.content),
                  ),
                  Obx(() => _buildTtsButton(context, msg)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTtsButton(BuildContext context, AiMessageModel msg) {
    final colors = context.colors;
    final isActive = controller.activeTtsMessageId.value == msg.id;
    final isDisabled =
        controller.isRecording.value ||
        (controller.activeTtsMessageId.value != null && !isActive);

    if (isActive && controller.isTtsLoading.value) {
      return Padding(
        padding: EdgeInsets.all(Design.spacing.xs),
        child: const AppLoading(
          type: LoadingType.dots,
          size: LoadingSize.small,
        ),
      );
    }

    final iconColor = isDisabled
        ? colors.textMuted
        : isActive
            ? colors.primary
            : colors.textSecondary;

    final icon = isActive && !controller.isTtsLoading.value && msg.hasAudio
        ? Design.icons.stop
        : msg.hasAudio
            ? Design.icons.play
            : Design.icons.speaker;

    return IconButton(
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints(
        minWidth: Design.spacing.xxxl,
        minHeight: Design.spacing.xxxl,
      ),
      icon: Icon(icon, size: Design.spacing.iconSmall, color: iconColor),
      onPressed: isDisabled && !isActive
          ? null
          : () => controller.speakMessage(msg),
      tooltip: AppLocales.ai.listen.tr,
    );
  }

  Widget _buildThinkingBubble(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(bottom: Design.spacing.md),
        padding: EdgeInsets.symmetric(
          horizontal: Design.spacing.lg,
          vertical: Design.spacing.md,
        ),
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(Design.spacing.radiusMedium),
          border: Border.all(color: context.colors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AiThinkingBadge(label: AppLocales.ai.thinkingShort.tr),
            SizedBox(width: Design.spacing.sm),
            TextButton(
              style: TextButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: Design.spacing.xs),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: controller.cancelProcessing,
              child: Text(
                AppLocales.ai.stop.tr,
                style: context.typo.caption.copyWith(
                  color: context.colors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
