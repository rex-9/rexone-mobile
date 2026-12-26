// lib/modules/ai/controllers/chat_rooms.controller.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:rexone_mobile/helpers/helpers.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/routes/routes.dart';
import 'package:rexone_mobile/services/services.dart';

import '../ai.dart';

class ChatRoomsController extends GetxController {
  final AiService _ai = Get.find<AiService>();
  final SpeechService _speech = Get.find<SpeechService>();
  final MediaService _media = Get.find<MediaService>();
  final PermissionService _permissions = Get.find<PermissionService>();

  final RxList<AiRoomModel> rooms = <AiRoomModel>[].obs;
  final RxList<AiSlashPresetModel> presets = <AiSlashPresetModel>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isLoadingMore = false.obs;
  final RxBool hasMore = false.obs;
  final RxString searchQuery = ''.obs;
  final RxnString activeRoomId = RxnString();

  final RxString draft = ''.obs;
  final RxList<String> selectedCommands = <String>[].obs;
  final RxList<AssetModel> pendingAssets = <AssetModel>[].obs;
  final RxBool isUploadingAttachment = false.obs;
  final RxBool isSending = false.obs;
  final RxInt dictationSeconds = 0.obs;

  final TextEditingController textController = TextEditingController();
  final TextEditingController searchController = TextEditingController();
  late final SlashCommandInputHelper slashHelper;
  VoiceDictationGuard? _dictationGuard;
  Worker? _liveTextWorker;
  Timer? _searchDebounce;
  String _textBeforeListen = '';
  int _page = 1;

  RxBool get isRecording => _speech.isListening;
  RxDouble get voiceLevel => _speech.voiceLevel;

  @override
  void onInit() {
    super.onInit();
    slashHelper = SlashCommandInputHelper(
      textController: textController,
      draft: draft,
      selectedCommands: selectedCommands,
    );
    _dictationGuard = VoiceDictationGuard(
      elapsedSeconds: dictationSeconds,
      onAutoStop: (_) => unawaited(stopListening()),
    );
  }

  @override
  void onReady() {
    super.onReady();
    loadRooms(refresh: true);
    loadPresets();
  }

  @override
  void onClose() {
    _searchDebounce?.cancel();
    _liveTextWorker?.dispose();
    _dictationGuard?.dispose();
    unawaited(_speech.stopListening());
    textController.dispose();
    searchController.dispose();
    super.onClose();
  }

  void onSearchChanged(String value) {
    searchQuery.value = value;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      loadRooms(refresh: true);
    });
  }

  Future<void> loadPresets() async {
    try {
      final list = await _ai.getPresets();
      presets.assignAll(list);
    } catch (e) {
      debugPrint('[ChatRoomsController] loadPresets error: $e');
    }
  }

  Future<void> loadRooms({bool refresh = false}) async {
    if (isLoading.value && !refresh) return;
    isLoading.value = true;
    _page = 1;
    try {
      final res = await _ai.getRooms(
        page: 1,
        limit: 20,
        search: searchQuery.value,
      );
      if (res.success) {
        rooms.assignAll(res.records);
        hasMore.value = res.pagination?.hasNextPage ?? false;
      }
    } catch (e) {
      debugPrint('[ChatRoomsController] loadRooms error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadMore() async {
    if (isLoadingMore.value || !hasMore.value || isLoading.value) return;
    isLoadingMore.value = true;
    final nextPage = _page + 1;
    try {
      final res = await _ai.getRooms(
        page: nextPage,
        limit: 20,
        search: searchQuery.value,
      );
      if (res.success) {
        rooms.addAll(res.records);
        hasMore.value = res.pagination?.hasNextPage ?? false;
        _page = nextPage;
      }
    } finally {
      isLoadingMore.value = false;
    }
  }

  void upsertRoom(AiRoomModel room) {
    final idx = rooms.indexWhere((r) => r.id == room.id);
    if (idx == -1) {
      rooms.insert(0, room);
    } else {
      rooms.removeAt(idx);
      rooms.insert(0, room);
    }
  }

  void applyRoomStatus({required String roomId, required bool processing}) {
    final idx = rooms.indexWhere((r) => r.id == roomId);
    if (idx == -1) {
      unawaited(loadRooms(refresh: true));
      return;
    }
    rooms[idx] = rooms[idx].copyWith(processing: processing);
  }

  void openRoom(AiRoomModel room) {
    activeRoomId.value = room.id;
    AppRoutes.toAi(roomId: room.id, roomTitle: room.title);
  }

  Future<void> createNewRoomAndOpen() async {
    try {
      final res = await _ai.createRoom(
        CreateRoomRequest(title: AppLocales.ai.newChat.tr),
      );
      if (res.success && res.data != null) {
        upsertRoom(res.data!);
        openRoom(res.data!);
      }
    } catch (e) {
      AppSnackbar.error(AppLocales.ai.aiSendMessageFailed.tr);
    }
  }

  Future<void> renameRoom(String roomId, String title) async {
    final clean = title.trim();
    if (clean.isEmpty) return;
    final res = await _ai.renameRoom(roomId, clean);
    if (res.success && res.data != null) {
      upsertRoom(res.data!);
    }
  }

  Future<void> deleteRoom(String roomId) async {
    final res = await _ai.deleteRoom(roomId);
    if (res.success) {
      rooms.removeWhere((r) => r.id == roomId);
    } else {
      AppSnackbar.error(res.error ?? res.message);
    }
  }

  Future<void> pickAndUploadAttachment(BuildContext context) async {
    if (pendingAssets.length >= MediaUploadHelper.maxAttachmentsPerMessage) {
      AppSnackbar.info(
        'Up to ${MediaUploadHelper.maxAttachmentsPerMessage} attachments per message.',
      );
      return;
    }
    final source = await AppMediaSourceSheet.show(context);
    if (source == null) return;
    final picked = await MediaPickerHelper.pick(source);
    if (picked == null) return;

    isUploadingAttachment.value = true;
    try {
      final uploaded = await _media.uploadFile(
        filePath: picked.path,
        filename: picked.name,
        type: 'attachment',
        showLoading: false,
      );
      if (uploaded.success && uploaded.data != null) {
        pendingAssets.add(uploaded.data!);
      } else {
        AppSnackbar.error(uploaded.error ?? 'Failed to upload attachment.');
      }
    } catch (_) {
      AppSnackbar.error('Failed to upload attachment.');
    } finally {
      isUploadingAttachment.value = false;
    }
  }

  Future<void> sendNewChat() async {
    if (isRecording.value || isSending.value) return;
    final prompt = slashHelper.buildOutgoingPrompt();
    if (prompt.isEmpty) return;

    isSending.value = true;
    final assetIds = pendingAssets.map((a) => a.id).toList();
    try {
      final res = await _ai.chat(
        AiChatRequest(
          message: prompt,
          assetIds: assetIds,
          locale: Get.locale?.languageCode ?? AppConstants.localeEn,
        ),
      );
      if (res.success) {
        slashHelper.clearAll();
        pendingAssets.clear();
        final roomId = res.meta?[AiKeys.roomId]?.toString() ?? res.data?.roomId;
        final rawRoom = res.meta?[AiKeys.room];
        String? roomTitle;
        if (rawRoom is Map) {
          final parsedRoom = AiRoomModel.fromJson(
            Map<String, dynamic>.from(rawRoom),
          );
          roomTitle = parsedRoom.title;
          upsertRoom(parsedRoom);
        }
        if (roomId != null && roomId.isNotEmpty) {
          AppRoutes.toAi(roomId: roomId, roomTitle: roomTitle);
        }
      } else {
        AppSnackbar.error(res.error ?? AppLocales.ai.aiSendMessageFailed.tr);
      }
    } catch (_) {
      AppSnackbar.error(AppLocales.ai.aiSendMessageFailed.tr);
    } finally {
      isSending.value = false;
    }
  }

  Future<void> toggleListening() async {
    if (_speech.isListenSessionActive) {
      await stopListening();
    } else {
      await startListening();
    }
  }

  Future<void> startListening() async {
    _textBeforeListen = slashHelper.cleanText;
    _liveTextWorker?.dispose();
    _liveTextWorker = ever(_speech.liveText, (text) {
      _dictationGuard?.noteSpeechActivity();
      slashHelper.setText(text);
    });
    _dictationGuard?.start();

    final result = await _speech.startListening(
      seed: slashHelper.cleanText,
      language: _speech.sttLanguage,
    );
    if (result == ESpeechListenResult.started) return;

    _dictationGuard?.stop();
    _liveTextWorker?.dispose();
    _liveTextWorker = null;

    switch (result) {
      case ESpeechListenResult.disconnected:
        AppSnackbar.warning(AppLocales.common.connectionInterrupted.tr);
      case ESpeechListenResult.permissionDenied:
        await _permissions.promptMicrophoneSettings();
      case ESpeechListenResult.failed:
        AppSnackbar.error(AppLocales.ai.aiStartRecordingFailed.tr);
      case ESpeechListenResult.alreadyListening:
      case ESpeechListenResult.started:
        break;
    }
  }

  Future<void> stopListening() async {
    _dictationGuard?.stop();
    _liveTextWorker?.dispose();
    _liveTextWorker = null;
    await _speech.stopListening();
  }

  Future<void> cancelListening() async {
    _dictationGuard?.stop();
    _liveTextWorker?.dispose();
    _liveTextWorker = null;
    await _speech.cancelListening();
    slashHelper.setText(_textBeforeListen);
  }
}
