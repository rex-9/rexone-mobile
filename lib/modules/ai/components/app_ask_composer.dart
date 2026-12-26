// lib/modules/ai/components/app_ask_composer.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:rexone_mobile/helpers/helpers.dart';
import 'package:rexone_mobile/models/asset.model.dart';
import 'package:rexone_mobile/modules/ai/components/voice_level_bars.dart';
import 'package:rexone_mobile/modules/ai/models/ai.model.dart';

/// Unified AI chat composer with slash presets palette, attachment chips,
/// live voice dictation waveform + elapsed timer, and send/stop states.
class AppAskComposer extends StatelessWidget {
  const AppAskComposer({
    super.key,
    required this.textController,
    required this.draft,
    required this.selectedCommands,
    required this.presets,
    required this.pendingAssets,
    required this.isUploadingAttachment,
    required this.isProcessing,
    required this.isRecording,
    required this.voiceLevel,
    required this.dictationSeconds,
    required this.onChanged,
    required this.onToggleCommand,
    required this.onRemoveCommand,
    required this.onAttachTap,
    required this.onRemoveAsset,
    required this.onToggleMic,
    required this.onCancelMic,
    required this.onSend,
    this.onStopProcessing,
    this.hintText,
  });

  final TextEditingController textController;
  final RxString draft;
  final RxList<String> selectedCommands;
  final RxList<AiSlashPresetModel> presets;
  final RxList<AssetModel> pendingAssets;
  final RxBool isUploadingAttachment;
  final RxBool isProcessing;
  final RxBool isRecording;
  final RxDouble voiceLevel;
  final RxInt dictationSeconds;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onToggleCommand;
  final ValueChanged<String> onRemoveCommand;
  final VoidCallback onAttachTap;
  final ValueChanged<AssetModel> onRemoveAsset;
  final VoidCallback onToggleMic;
  final VoidCallback onCancelMic;
  final VoidCallback onSend;
  final VoidCallback? onStopProcessing;
  final String? hintText;

  String _formatDuration(int seconds) {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      padding: EdgeInsets.fromLTRB(
        Design.spacing.md,
        Design.spacing.sm,
        Design.spacing.md,
        Design.spacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.divider)),
      ),
      child: SafeArea(
        top: false,
        child: Obx(() {
          final showPalette =
              !isRecording.value &&
              SlashCommandInputHelper.shouldShowPalette(draft.value) &&
              presets.isNotEmpty;
          final filteredPresets = showPalette
              ? SlashCommandInputHelper.filterByDraft<AiSlashPresetModel>(
                  draftText: draft.value,
                  presets: presets,
                  commandOf: (p) => p.command,
                  nameOf: (p) => p.name,
                  descriptionOf: (p) => p.description,
                )
              : const <AiSlashPresetModel>[];

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showPalette && filteredPresets.isNotEmpty)
                Container(
                  constraints: const BoxConstraints(maxHeight: 200),
                  margin: EdgeInsets.only(bottom: Design.spacing.sm),
                  decoration: BoxDecoration(
                    color: colors.background,
                    borderRadius: BorderRadius.circular(
                      Design.spacing.radiusMedium,
                    ),
                    border: Border.all(color: colors.border),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.symmetric(vertical: Design.spacing.xs),
                    itemCount: filteredPresets.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, color: colors.divider),
                    itemBuilder: (context, index) {
                      final preset = filteredPresets[index];
                      return InkWell(
                        onTap: () => onToggleCommand(preset.command),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: Design.spacing.md,
                            vertical: Design.spacing.sm,
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: Design.spacing.sm,
                                  vertical: Design.spacing.xs / 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(
                                    Design.spacing.radiusSmall,
                                  ),
                                ),
                                child: Text(
                                  preset.command,
                                  style: context.typo.caption.copyWith(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              SizedBox(width: Design.spacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      preset.name,
                                      style: context.typo.bodySmall.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: colors.textPrimary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (preset.description.isNotEmpty)
                                      Text(
                                        preset.description,
                                        style: context.typo.caption.copyWith(
                                          color: colors.textSecondary,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              if (selectedCommands.isNotEmpty ||
                  pendingAssets.isNotEmpty ||
                  isUploadingAttachment.value)
                Padding(
                  padding: EdgeInsets.only(bottom: Design.spacing.sm),
                  child: Wrap(
                    spacing: Design.spacing.xs,
                    runSpacing: Design.spacing.xs,
                    children: [
                      for (final cmd in selectedCommands)
                        InputChip(
                          label: Text(cmd),
                          labelStyle: context.typo.caption.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                          backgroundColor: colors.primary.withValues(
                            alpha: 0.12,
                          ),
                          deleteIconColor: colors.primary,
                          onDeleted: () => onRemoveCommand(cmd),
                        ),
                      for (final asset in pendingAssets)
                        InputChip(
                          avatar: Icon(
                            asset.isImageMedia
                                ? Icons.image_outlined
                                : asset.isAudioMedia
                                    ? Icons.audiotrack_outlined
                                    : Icons.description_outlined,
                            size: 16,
                            color: colors.textSecondary,
                          ),
                          label: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 160),
                            child: Text(
                              asset.title ?? asset.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          labelStyle: context.typo.caption.copyWith(
                            color: colors.textPrimary,
                          ),
                          backgroundColor: colors.surfaceVariant.withValues(
                            alpha: 0.55,
                          ),
                          onDeleted: () => onRemoveAsset(asset),
                        ),
                      if (isUploadingAttachment.value)
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: Design.spacing.sm,
                            vertical: Design.spacing.xs,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                ),
                              ),
                              SizedBox(width: Design.spacing.xs),
                              Text(
                                AppLocales.ai.uploading.tr,
                                style: context.typo.caption.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              if (isRecording.value)
                Padding(
                  padding: EdgeInsets.only(bottom: Design.spacing.sm),
                  child: Row(
                    children: [
                      Expanded(child: VoiceLevelBars(level: voiceLevel.value)),
                      SizedBox(width: Design.spacing.sm),
                      Text(
                        _formatDuration(dictationSeconds.value),
                        style: context.typo.caption.copyWith(
                          color: colors.error,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (isRecording.value)
                    IconButton(
                      icon: Icon(
                        Design.icons.close,
                        color: colors.textSecondary,
                      ),
                      onPressed: onCancelMic,
                      tooltip: AppLocales.ai.cancelListening.tr,
                    )
                  else
                    IconButton(
                      icon: Icon(
                        Icons.add_circle_outline_rounded,
                        color: isProcessing.value
                            ? colors.textMuted
                            : colors.textSecondary,
                        size: Design.spacing.iconMedium,
                      ),
                      onPressed:
                          isProcessing.value || isUploadingAttachment.value
                              ? null
                              : onAttachTap,
                      tooltip: AppLocales.ai.attachFile.tr,
                    ),
                  Expanded(
                    child: AppInputField(
                      controller: textController,
                      enabled: !isProcessing.value,
                      readOnly: isRecording.value,
                      minLines: 1,
                      maxLines: AppConstants.chatInputMaxLines,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                      textAlignVertical: TextAlignVertical.top,
                      hint: hintText ?? AppLocales.ai.typeMessage.tr,
                      onChanged: onChanged,
                      suffixIcon: IconButton(
                        onPressed: isProcessing.value ? null : onToggleMic,
                        icon: Icon(
                          isRecording.value
                              ? Design.icons.stop
                              : Design.icons.mic,
                          color: isProcessing.value
                              ? colors.textMuted
                              : isRecording.value
                                  ? colors.error
                                  : colors.primary,
                          size: Design.spacing.iconMedium,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: Design.spacing.xs),
                  if (isProcessing.value && onStopProcessing != null)
                    IconButton(
                      icon: Icon(
                        Icons.stop_circle_rounded,
                        color: colors.error,
                        size: Design.spacing.iconMedium + 4,
                      ),
                      onPressed: onStopProcessing,
                      tooltip: AppLocales.ai.stop.tr,
                    )
                  else
                    IconButton(
                      icon: Icon(
                        Design.icons.send,
                        color: (isRecording.value ||
                                isUploadingAttachment.value ||
                                isProcessing.value)
                            ? colors.textMuted
                            : colors.primary,
                      ),
                      onPressed: (isRecording.value ||
                              isUploadingAttachment.value ||
                              isProcessing.value)
                          ? null
                          : onSend,
                      tooltip: AppLocales.ai.send.tr,
                    ),
                ],
              ),
            ],
          );
        }),
      ),
    );
  }
}
