// lib/modules/ai/pages/chat_rooms.page.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/design.dart';

import '../ai.dart';

class ChatRoomsPage extends StatefulWidget {
  const ChatRoomsPage({super.key});

  @override
  State<ChatRoomsPage> createState() => _ChatRoomsPageState();
}

class _ChatRoomsPageState extends State<ChatRoomsPage> {
  late final ChatRoomsController controller;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    controller = Get.isRegistered<ChatRoomsController>()
        ? Get.find<ChatRoomsController>()
        : Get.put(ChatRoomsController());
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      controller.loadMore();
    }
  }

  Future<void> _promptRename(BuildContext context, AiRoomModel room) async {
    final editController = TextEditingController(text: room.title);
    final updated = await Get.dialog<String>(
      AlertDialog(
        title: Text(AppLocales.ai.renameChat.tr, style: context.typo.headline3),
        content: AppInputField(
          controller: editController,
          hint: AppLocales.ai.chatTitle.tr,
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: Text(AppLocales.common.cancel.tr),
          ),
          TextButton(
            onPressed: () => Get.back(result: editController.text.trim()),
            child: Text(AppLocales.common.save.tr),
          ),
        ],
      ),
    );
    editController.dispose();
    if (updated != null && updated.isNotEmpty) {
      await controller.renameRoom(room.id, updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return AppPage(
      title: AppLocales.ai.rooms.tr,
      showBackButton: true,
      padding: EdgeInsets.zero,
      actions: [
        IconButton(
          icon: Icon(Design.icons.addChat, color: colors.primary),
          tooltip: AppLocales.ai.newChat.tr,
          onPressed: controller.createNewRoomAndOpen,
        ),
      ],
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              Design.spacing.md,
              Design.spacing.sm,
              Design.spacing.md,
              Design.spacing.xs,
            ),
            child: AppSearchBar(
              searchController: controller.searchController,
              hint: AppLocales.ai.searchChats.tr,
              onSearchChanged: controller.onSearchChanged,
            ),
          ),
          Expanded(
            child: Obx(() {
              if (controller.isLoading.value && controller.rooms.isEmpty) {
                return const Center(
                  child: AppLoading(type: LoadingType.dots),
                );
              }
              if (controller.rooms.isEmpty) {
                return Center(
                  child: Padding(
                    padding: EdgeInsets.all(Design.spacing.xl),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Design.icons.forum,
                          size: 48,
                          color: colors.textMuted,
                        ),
                        SizedBox(height: Design.spacing.md),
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

              return RefreshIndicator(
                onRefresh: () => controller.loadRooms(refresh: true),
                child: ListView.separated(
                  controller: _scrollController,
                  padding: EdgeInsets.symmetric(
                    horizontal: Design.spacing.md,
                    vertical: Design.spacing.sm,
                  ),
                  itemCount: controller.rooms.length +
                      (controller.isLoadingMore.value ? 1 : 0),
                  separatorBuilder: (_, _) =>
                      SizedBox(height: Design.spacing.xs),
                  itemBuilder: (context, index) {
                    if (index >= controller.rooms.length) {
                      return Padding(
                        padding: EdgeInsets.all(Design.spacing.md),
                        child: const Center(
                          child: AppLoading(
                            type: LoadingType.dots,
                            size: LoadingSize.small,
                          ),
                        ),
                      );
                    }
                    final room = controller.rooms[index];
                    return AppCard(
                      padding: EdgeInsets.symmetric(
                        horizontal: Design.spacing.md,
                        vertical: Design.spacing.sm,
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(
                          Design.spacing.radiusMedium,
                        ),
                        onTap: () => controller.openRoom(room),
                        child: Row(
                          children: [
                            Icon(
                              Design.icons.chat,
                              color: room.processing
                                  ? colors.primary
                                  : colors.textSecondary,
                            ),
                            SizedBox(width: Design.spacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          room.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: context.typo.bodyLarge
                                              .copyWith(
                                                fontWeight: FontWeight.w600,
                                                color: colors.textPrimary,
                                              ),
                                        ),
                                      ),
                                      if (room.processing) ...[
                                        SizedBox(width: Design.spacing.xs),
                                        const AiThinkingBadge(),
                                      ],
                                    ],
                                  ),
                                  SizedBox(height: Design.spacing.xs / 2),
                                  Text(
                                    room.lastMessage?.trim().isNotEmpty == true
                                        ? room.lastMessage!.trim()
                                        : AppLocales.ai.messagesCount.trParams({
                                            'count': '${room.messageCount}',
                                          }),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.typo.caption.copyWith(
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              icon: Icon(
                                Design.icons.moreVert,
                                color: colors.textSecondary,
                              ),
                              onSelected: (value) async {
                                if (value == 'rename') {
                                  await _promptRename(context, room);
                                } else if (value == 'delete') {
                                  final ok = await AppDialog.confirm(
                                    context: context,
                                    title:
                                        AppLocales.setting.deleteRoomTitle.tr,
                                    message: AppLocales
                                        .setting
                                        .deleteRoomConfirmMsg
                                        .tr,
                                    confirmLabel:
                                        AppLocales.setting.confirmDelete.tr,
                                  );
                                  if (ok) {
                                    await controller.deleteRoom(room.id);
                                  }
                                }
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'rename',
                                  child: Text(AppLocales.ai.rename.tr),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(
                                    AppLocales.setting.confirmDelete.tr,
                                    style: TextStyle(color: colors.error),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            }),
          ),
          AppAskComposer(
            textController: controller.textController,
            draft: controller.draft,
            selectedCommands: controller.selectedCommands,
            presets: controller.presets,
            pendingAssets: controller.pendingAssets,
            isUploadingAttachment: controller.isUploadingAttachment,
            isProcessing: controller.isSending,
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
            onSend: controller.sendNewChat,
            hintText: AppLocales.ai.startNewChatHint.tr,
          ),
        ],
      ),
    );
  }
}
