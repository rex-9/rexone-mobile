// lib/modules/ai/controllers/ai.controller.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/design.dart';
import 'package:rexone_mobile/helpers/helpers.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/services/services.dart';

import '../ai.dart';

class AiController extends GetxController with WidgetsBindingObserver {
  static AiController? active;

  final AiService _ai = Get.find<AiService>();
  final SpeechService _speech = Get.find<SpeechService>();
  final MediaService _media = Get.find<MediaService>();
  final PermissionService _permissions = Get.find<PermissionService>();

  final RxList<AiMessageModel> messages = <AiMessageModel>[].obs;
  final RxList<AiRoomModel> rooms = <AiRoomModel>[].obs;
  final RxList<AiSlashPresetModel> presets = <AiSlashPresetModel>[].obs;
  final RxList<AssetModel> pendingAssets = <AssetModel>[].obs;
  final RxList<String> selectedCommands = <String>[].obs;
  final RxString draft = ''.obs;

  final RxnString currentRoomId = RxnString();
  final RxString currentRoomTitle = AppLocales.ai.title.tr.obs;

  final RxBool isProcessing = false.obs;
  final RxBool isUploadingAttachment = false.obs;
  final RxBool isCancelling = false.obs;
  final RxnString activeTtsMessageId = RxnString();
  final RxBool isTtsLoading = false.obs;
  final RxInt dictationSeconds = 0.obs;
  final RxBool showScrollToBottom = false.obs;

  bool _isSubmitting = false;
  String _textBeforeListen = '';
  Worker? _liveTextWorker;
  Worker? _playbackWorker;
  Worker? _socketReconnectWorker;
  Timer? _watchdogTimer;
  Timer? _ttsLoadingTimeoutTimer;
  VoiceDictationGuard? _dictationGuard;

  RxBool get isRecording => _speech.isListening;
  RxDouble get voiceLevel => _speech.voiceLevel;

  List<AiMessageModel> get displayMessages => stitchChunkedMessages(messages);

  final textController = TextEditingController();
  final scrollController = ScrollController();
  late final SlashCommandInputHelper slashHelper;

  @override
  void onInit() {
    super.onInit();
    active = this;
    WidgetsBinding.instance.addObserver(this);

    slashHelper = SlashCommandInputHelper(
      textController: textController,
      draft: draft,
      selectedCommands: selectedCommands,
    );
    scrollController.addListener(_onScroll);
    _dictationGuard = VoiceDictationGuard(
      elapsedSeconds: dictationSeconds,
      onAutoStop: (_) => unawaited(stopListening()),
    );

    final args = Get.arguments;
    final params = Get.parameters;
    String? initialRoomId = params[AiKeys.roomId];
    String? initialRoomTitle;
    if (args is Map) {
      initialRoomId = args[AiKeys.roomId]?.toString() ?? initialRoomId;
      initialRoomTitle = args[AiKeys.roomTitle]?.toString();
    }
    if (initialRoomId != null && initialRoomId.isNotEmpty) {
      currentRoomId.value = initialRoomId;
    }
    if (initialRoomTitle != null && initialRoomTitle.isNotEmpty) {
      currentRoomTitle.value = initialRoomTitle;
    }

    _playbackWorker = ever(_speech.isPlaying, (playing) {
      if (!playing && !isTtsLoading.value) {
        activeTtsMessageId.value = null;
      }
    });

    if (Get.isRegistered<SocketService>()) {
      _socketReconnectWorker = ever(
        Get.find<SocketService>().isConnected,
        (connected) {
          if (connected && isProcessing.value) {
            unawaited(loadHistory(currentRoomId.value));
          }
        },
      );
    }
  }

  @override
  void onReady() {
    super.onReady();
    loadPresets();
    loadRooms();
    loadHistory(currentRoomId.value);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && currentRoomId.value != null) {
      unawaited(loadHistory(currentRoomId.value));
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    if (identical(active, this)) {
      active = null;
    }
    _stopWatchdog();
    _ttsLoadingTimeoutTimer?.cancel();
    _ttsLoadingTimeoutTimer = null;
    _liveTextWorker?.dispose();
    _playbackWorker?.dispose();
    _socketReconnectWorker?.dispose();
    _dictationGuard?.dispose();
    unawaited(_speech.stopListening());
    unawaited(_speech.stopPlayback());
    textController.dispose();
    scrollController.removeListener(_onScroll);
    scrollController.dispose();
    super.onClose();
  }

  // ============================================================
  // SOCKET EVENT HANDLER
  // ============================================================

  Future<void> onSocketEvent(
    EWsEventType eventType,
    String? roomId, {
    String? messageId,
    Map<String, dynamic>? data,
  }) async {
    final matchesRoom =
        roomId == null || roomId.isEmpty || roomId == currentRoomId.value;
    switch (eventType) {
      case EWsEventType.chatRoomStatus:
        if (matchesRoom) {
          final processing = data?[AiKeys.processing] == true;
          isProcessing.value = processing;
          if (processing) {
            _startWatchdog();
          } else {
            _stopWatchdog();
            await loadHistory(currentRoomId.value ?? roomId);
          }
        }
      case EWsEventType.ttsReady:
        if (matchesRoom) {
          await loadHistory(currentRoomId.value ?? roomId);
        }
        _clearTtsQueue(messageId);
      case EWsEventType.ttsFailed:
        _clearTtsQueue(messageId);
      case EWsEventType.aiResponseReady:
      case EWsEventType.aiResponseFailed:
        if (matchesRoom) {
          await loadHistory(currentRoomId.value ?? roomId);
        }
      default:
        return;
    }
  }

  void _clearTtsQueue(String? messageId) {
    if (messageId != null && activeTtsMessageId.value != messageId) return;
    _ttsLoadingTimeoutTimer?.cancel();
    _ttsLoadingTimeoutTimer = null;
    isTtsLoading.value = false;
    if (!_speech.isPlaying.value) {
      activeTtsMessageId.value = null;
    }
  }

  void _startWatchdog() {
    if (_watchdogTimer != null) return;
    _watchdogTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!isProcessing.value) {
        _stopWatchdog();
        return;
      }
      unawaited(loadHistory(currentRoomId.value));
    });
  }

  void _stopWatchdog() {
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
  }

  // ============================================================
  // PRESETS & HISTORY
  // ============================================================

  Future<void> loadPresets() async {
    try {
      final list = await _ai.getPresets();
      presets.assignAll(list);
    } catch (e) {
      debugPrint('[AiController] Error loading presets: $e');
    }
  }

  Future<void> loadHistory([String? roomId]) async {
    try {
      final targetRoomId = roomId ?? currentRoomId.value;
      final result = await _ai.getHistory(roomId: targetRoomId);
      if (result.success) {
        if (result.records.isEmpty) {
          messages.assignAll([
            AiMessageModel(
              id: 'welcome',
              role: EChatRole.assistant.name,
              content: AppLocales.ai.defaultGreeting.tr,
              createdAt: AppDateTime.toUtcIso(DateTime.now())!,
            ),
          ]);
        } else {
          final rId = result.records.first.roomId;
          if (rId != null && rId.isNotEmpty) {
            currentRoomId.value = rId;
          }
          messages.assignAll(result.records);
        }

        final processing = result.records.any((m) => m.isProcessing);
        isProcessing.value = processing;
        if (processing) {
          _startWatchdog();
        } else {
          _stopWatchdog();
        }
      }
    } catch (e) {
      debugPrint('[AiController] Error loading history: $e');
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
        type: AssetKeys.typeAttachment,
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

  Future<void> sendMessage(
    String text, {
    List<AssetModel> attachments = const [],
  }) async {
    final clean = text.trim();
    if (clean.isEmpty || _isSubmitting || isProcessing.value) return;
    if (!requireOnline()) return;

    _isSubmitting = true;

    final optimisticMessage = AiMessageModel(
      id: 'optimistic_${DateTime.now().millisecondsSinceEpoch}',
      role: EChatRole.user.name,
      content: clean,
      assets: attachments,
      createdAt: AppDateTime.toUtcIso(DateTime.now())!,
    );

    messages.removeWhere((m) => m.id == 'welcome');
    messages.add(optimisticMessage);
    isProcessing.value = true;
    _startWatchdog();
    scrollToBottom(force: true);

    try {
      final response = await _ai.chat(
        AiChatRequest(
          message: clean,
          roomId: currentRoomId.value,
          assetIds: attachments.map((a) => a.id).toList(),
          locale: Get.locale?.languageCode ?? AppConstants.localeEn,
        ),
      );
      if (response.success && response.data != null) {
        final message = response.data!;
        final roomId =
            response.meta?[AiKeys.roomId]?.toString() ?? message.roomId;
        if (roomId != null && roomId.isNotEmpty) {
          currentRoomId.value = roomId;
        }
        final rawRoom = response.meta?[AiKeys.room];
        if (rawRoom is Map) {
          final parsedRoom = AiRoomModel.fromJson(
            Map<String, dynamic>.from(rawRoom),
          );
          if (parsedRoom.title.isNotEmpty) {
            currentRoomTitle.value = parsedRoom.title;
          }
          if (Get.isRegistered<ChatRoomsController>()) {
            Get.find<ChatRoomsController>().upsertRoom(parsedRoom);
          }
        }

        final idx = messages.indexOf(optimisticMessage);
        final rawMessages = response.meta?[AiKeys.messages];
        if (rawMessages is List && rawMessages.isNotEmpty) {
          final parsed = rawMessages
              .whereType<Map>()
              .map(
                (m) => AiMessageModel.fromJson(Map<String, dynamic>.from(m)),
              )
              .toList();
          if (idx != -1) {
            messages.removeAt(idx);
            messages.insertAll(idx, parsed);
          } else {
            messages.addAll(parsed);
          }
        } else if (idx != -1) {
          messages[idx] = message;
        } else {
          messages.add(message);
        }
      } else {
        messages.remove(optimisticMessage);
        AppSnackbar.error(
          response.isNetworkError
              ? response.message
              : (response.error ?? AppLocales.ai.aiSendMessageFailed.tr),
        );
        isProcessing.value = false;
        _stopWatchdog();
      }
    } catch (e) {
      messages.remove(optimisticMessage);
      AppSnackbar.error(
        friendlyNetworkError(e, fallback: AppLocales.ai.aiResponseFailed.tr),
      );
      isProcessing.value = false;
      _stopWatchdog();
    } finally {
      _isSubmitting = false;
    }
  }

  Future<void> cancelProcessing() async {
    final roomId = currentRoomId.value;
    if (roomId == null || roomId.isEmpty || isCancelling.value) return;
    isCancelling.value = true;
    try {
      final res = await _ai.cancelRoom(roomId);
      if (res.success) {
        isProcessing.value = false;
        _stopWatchdog();
        await loadHistory(roomId);
      } else {
        AppSnackbar.error(res.error ?? res.message);
      }
    } catch (_) {
      AppSnackbar.error('Unable to stop response.');
    } finally {
      isCancelling.value = false;
    }
  }

  Future<void> retryMessage(AiMessageModel msg) async {
    if (isProcessing.value) return;
    await sendMessage(msg.content, attachments: msg.nonTtsAssets);
  }

  Future<void> copyMessage(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    AppSnackbar.success('Copied to clipboard');
  }

  // ============================================================
  // ROOM MANAGEMENT
  // ============================================================

  Future<void> loadRooms() async {
    try {
      final response = await _ai.getRooms();
      if (response.success) {
        rooms.assignAll(response.records);
      }
    } catch (e) {
      debugPrint('[AiController] Error loading rooms: $e');
    }
  }

  void selectRoom(AiRoomModel room) {
    currentRoomId.value = room.id;
    currentRoomTitle.value = room.title;
    loadHistory(room.id);
  }

  Future<void> createNewRoom([String? title]) async {
    try {
      final roomTitle = title ?? AppLocales.ai.newChat.tr;
      final response = await _ai.createRoom(
        CreateRoomRequest(title: roomTitle),
      );
      if (response.success && response.data != null) {
        final newRoom = response.data!;
        rooms.insert(0, newRoom);
        selectRoom(newRoom);
      }
    } catch (e) {
      debugPrint('[AiController] Error creating room: $e');
    }
  }

  Future<void> deleteRoom(String roomId) async {
    try {
      final response = await _ai.deleteRoom(roomId);
      if (response.success) {
        rooms.removeWhere((r) => r.id == roomId);
        if (currentRoomId.value == roomId) {
          currentRoomId.value = null;
          currentRoomTitle.value = AppLocales.ai.title.tr;
          loadHistory();
        }
      }
    } catch (e) {
      debugPrint('[AiController] Error deleting room: $e');
    }
  }

  Future<void> clearHistory() async {
    if (!requireOnline()) return;
    try {
      final response = await _ai.clearHistory(roomId: currentRoomId.value);
      if (response.success) {
        loadHistory(currentRoomId.value);
        AppSnackbar.success(AppLocales.ai.aiHistoryCleared.tr);
      }
    } catch (_) {
      AppSnackbar.error(AppLocales.ai.aiClearHistoryFailed.tr);
    }
  }

  // ============================================================
  // UI HELPERS
  // ============================================================

  void _onScroll() {
    if (!scrollController.hasClients) return;
    final distanceFromBottom =
        scrollController.position.maxScrollExtent - scrollController.offset;
    showScrollToBottom.value = distanceFromBottom > 120;
  }

  void scrollToBottom({bool force = false}) {
    if (!force && showScrollToBottom.value) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: Design.timers.short,
          curve: Curves.easeOut,
        );
        if (force) {
          showScrollToBottom.value = false;
        }
      }
    });
  }

  void handleSend() {
    if (isRecording.value || activeTtsMessageId.value != null) return;
    final prompt = slashHelper.buildOutgoingPrompt();
    if (prompt.isEmpty) return;
    final attachments = List<AssetModel>.from(pendingAssets);
    slashHelper.clearAll();
    pendingAssets.clear();
    sendMessage(prompt, attachments: attachments);
  }

  // ============================================================
  // LIVE SPEECH
  // ============================================================

  Future<void> toggleListening() async {
    if (_speech.isListenSessionActive) {
      await stopListening();
    } else {
      await startListening();
    }
  }

  Future<void> startListening() async {
    if (isProcessing.value || activeTtsMessageId.value != null) return;
    if (!requireOnline()) return;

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
      sessionId: currentRoomId.value,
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

  // ============================================================
  // TEXT-TO-SPEECH (preserved)
  // ============================================================

  Future<void> speakMessage(AiMessageModel msg) async {
    if (activeTtsMessageId.value == msg.id && _speech.isPlaying.value) {
      await stopSpeaking();
      return;
    }

    await stopSpeaking();

    final audioUrl = msg.audioUrl;
    if (audioUrl != null) {
      activeTtsMessageId.value = msg.id;
      try {
        await _speech.playUrl(audioUrl);
      } catch (e) {
        debugPrint('[AiController] Error playing TTS: $e');
        AppSnackbar.error(AppLocales.ai.aiTtsFailed.tr);
        activeTtsMessageId.value = null;
      }
      return;
    }

    if (msg.content.trim().isEmpty) {
      AppSnackbar.error(AppLocales.ai.aiTtsEmpty.tr);
      return;
    }
    if (!requireOnline()) return;

    activeTtsMessageId.value = msg.id;
    isTtsLoading.value = true;
    _ttsLoadingTimeoutTimer?.cancel();
    _ttsLoadingTimeoutTimer = Timer(const Duration(seconds: 25), () {
      if (activeTtsMessageId.value == msg.id && isTtsLoading.value) {
        isTtsLoading.value = false;
        activeTtsMessageId.value = null;
        AppSnackbar.warning(AppLocales.common.connectionInterrupted.tr);
      }
    });

    try {
      final response = await _speech.textToSpeech(msg.id);
      if (!response.success) {
        _ttsLoadingTimeoutTimer?.cancel();
        AppSnackbar.error(response.error ?? response.message);
        activeTtsMessageId.value = null;
        isTtsLoading.value = false;
        return;
      }

      if (activeTtsMessageId.value != msg.id) {
        _ttsLoadingTimeoutTimer?.cancel();
        isTtsLoading.value = false;
        return;
      }

      if (response.message.isNotEmpty) {
        AppSnackbar.info(response.message);
      }
    } catch (e) {
      debugPrint('[AiController] Error queueing TTS: $e');
      _ttsLoadingTimeoutTimer?.cancel();
      AppSnackbar.error(
        friendlyNetworkError(e, fallback: AppLocales.ai.aiTtsFailed.tr),
      );
      activeTtsMessageId.value = null;
      isTtsLoading.value = false;
    }
  }

  Future<void> renameRoom(String roomId, String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;

    final response = await _ai.renameRoom(roomId, trimmed);
    if (!response.success) {
      AppSnackbar.error(response.error ?? response.message);
      return;
    }

    final updatedTitle = response.data?.title.trim().isNotEmpty == true
        ? response.data!.title.trim()
        : trimmed;
    final idx = rooms.indexWhere((r) => r.id == roomId);
    if (idx != -1) {
      rooms[idx] = rooms[idx].copyWith(title: updatedTitle);
      rooms.refresh();
    }
    if (currentRoomId.value == roomId) {
      currentRoomTitle.value = updatedTitle;
    }
  }

  Future<void> stopSpeaking() async {
    _ttsLoadingTimeoutTimer?.cancel();
    await _speech.stopPlayback();
    isTtsLoading.value = false;
    activeTtsMessageId.value = null;
  }
}
