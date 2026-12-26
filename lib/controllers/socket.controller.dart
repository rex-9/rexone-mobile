// lib/controllers/socket.controller.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/design/components/components.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/routes/routes.dart';
import 'package:rexone_mobile/services/services.dart';
import '../modules/ai/ai.dart';
import '../modules/auth/auth.dart';
import '../modules/payment/payment.dart';
import '../modules/notification/notification.dart';

/// Single, permanent socket event router.
///
/// Subscribes to [SocketService.stream] once for the lifetime of the app.
/// All snackbar display and per-controller data refresh go here.
/// No other controller should call `socket.stream.listen`.
///
/// To add a new notification type: edit [_showSnackbar] and/or [_dispatch].
/// SpeechLiveChannel events are forwarded to [SpeechService].
class SocketController extends GetxController {
  late final SocketService _socket;
  StreamSubscription<SocketMessage>? _sub;

  @override
  void onInit() {
    super.onInit();
    _socket = Get.find<SocketService>();
    _socket.onUnauthorizedDisconnect = _handleUnauthorizedDisconnect;
    _sub = _socket.stream.listen(
      _handleEvent,
      onError: (Object error, StackTrace stackTrace) {
        if (Get.isRegistered<LogService>()) {
          unawaited(
            Get.find<LogService>().logError(
              'SocketController stream error',
              error: error,
              stackTrace: stackTrace,
              severity: LogConstants.severityError,
              metadata: LogMetadata(
                component: LogConstants.socketController,
                action: LogConstants.wsActionDispatch,
                endpoint: LogConstants.cableEndpoint,
                errorType: LogConstants.wsListenerError,
              ),
            ),
          );
        }
      },
    );
  }

  void _handleUnauthorizedDisconnect(String _) {
    if (Get.isRegistered<AuthController>()) {
      unawaited(Get.find<AuthController>().getCurrentUser());
    }
  }

  @override
  void onClose() {
    _sub?.cancel();
    super.onClose();
  }

  // ============================================================
  // ENTRY POINT
  // ============================================================

  Future<void> _handleEvent(SocketMessage event) async {
    if (event.channel == SpeechKeys.channel ||
        ((event.channel == null || event.channel!.isEmpty) &&
            _isSpeechPayload(event))) {
      _handleSpeechEvent(event);
      return;
    }

    if (event.type != SocketKeys.notification) return;

    final eventType = EWsEventType.fromString(
      event.data?[SocketKeys.type]?.toString() ?? '',
    );
    final message = event.message ?? '';

    debugPrint('🔔 [SocketController] type=$eventType | message="$message"');

    // When IAM roles or access entitlements are revoked or changed, invalidate session so user re-authenticates fresh
    if (eventType == EWsEventType.iamUpdated ||
        eventType == EWsEventType.accessRevoked ||
        eventType == EWsEventType.accessUpdated ||
        eventType == EWsEventType.sessionExpired ||
        eventType == EWsEventType.sessionInvalidated) {
      _showSnackbar(
        event,
        eventType,
        message.isNotEmpty
            ? message
            : 'Your access has changed. Please sign in again.',
      );
      if (Get.isRegistered<AuthController>()) {
        Get.find<AuthController>().handleSessionExpired();
      }
      return;
    }

    await _dispatch(event, eventType);
    _showSnackbar(event, eventType, message);
  }

  void _handleSpeechEvent(SocketMessage event) {
    final eventType = ESpeechEventType.fromString(
      event.data?[SocketKeys.type]?.toString() ?? '',
    );
    debugPrint(
      '🎤 [SocketController] speech=$eventType | message="${event.message}"',
    );

    if (Get.isRegistered<SpeechService>()) {
      Get.find<SpeechService>().onSpeechEvent(event, eventType);
    }

    if (eventType == ESpeechEventType.error) {
      final message = event.message ?? '';
      if (message.isNotEmpty) {
        AppSnackbar.error(message);
      }
    }
  }

  bool _isSpeechPayload(SocketMessage event) {
    final dataType = event.data?[SocketKeys.type]?.toString() ?? '';
    return dataType == SpeechKeys.partial ||
        dataType == SpeechKeys.finalPhrase ||
        dataType == SpeechKeys.error;
  }

  // ============================================================
  // SNACKBAR - single source of truth for all socket toasts
  // ============================================================

  bool _isIntermediateAiEvent(SocketMessage event, EWsEventType eventType) {
    if (eventType != EWsEventType.aiResponseReady) return false;
    final opStatus = event.operationStatus?.toLowerCase();
    return opStatus == NotificationConstants.statusQueued ||
        opStatus == NotificationConstants.statusProcessing;
  }

  bool _isViewedInActiveAiRoom(SocketMessage event) {
    final ai = AiController.active;
    if (Get.currentRoute != AppRoutes.ai || ai == null) return false;
    final roomId = event.data?[AiKeys.roomId]?.toString() ?? '';
    return roomId.isEmpty || roomId == ai.currentRoomId.value;
  }

  @visibleForTesting
  bool shouldSuppressToast(SocketMessage event, EWsEventType eventType) {
    if (eventType == EWsEventType.chatRoomStatus) return true;
    if (event.data?[NotificationKeys.silent] == true) return true;
    if (_isIntermediateAiEvent(event, eventType)) return true;

    if (eventType == EWsEventType.aiResponseReady ||
        eventType == EWsEventType.aiResponseFailed) {
      return _isViewedInActiveAiRoom(event);
    }

    final opStatus = event.operationStatus?.toLowerCase();
    final isFailed = opStatus == NotificationConstants.statusFailed;
    if (isFailed) return false;

    switch (eventType) {
      case EWsEventType.assetCompressing:
      case EWsEventType.assetCompressed:
        return true;

      case EWsEventType.ttsReady:
        final ai = AiController.active;
        if (Get.currentRoute != AppRoutes.ai || ai == null) return false;
        final roomId = event.data?[AiKeys.roomId]?.toString() ?? '';
        return roomId.isEmpty || roomId == ai.currentRoomId.value;

      default:
        return false;
    }
  }

  void _openAiFromSnackbar(SocketMessage event) {
    final link = event.link?.trim();
    if (link != null && link.isNotEmpty) {
      unawaited(AppRoutes.handleDeepLink(link));
      return;
    }

    final roomId = event.data?[AiKeys.roomId]?.toString();
    final ai = AiController.active;
    if (ai != null && Get.currentRoute == AppRoutes.ai) {
      unawaited(ai.loadHistory(roomId ?? ai.currentRoomId.value));
      return;
    }

    AppRoutes.toAi(roomId: roomId);
  }

  void _showSnackbar(
    SocketMessage event,
    EWsEventType eventType,
    String message,
  ) {
    if (message.trim().isEmpty || shouldSuppressToast(event, eventType)) {
      return;
    }

    switch (eventType) {
      case EWsEventType.paymentSuccess:
      case EWsEventType.subscriptionCreated:
      case EWsEventType.subscriptionResumed:
      case EWsEventType.welcome:
      case EWsEventType.assetCompressed:
      case EWsEventType.ttsReady:
        AppSnackbar.success(message);
        break;

      case EWsEventType.aiResponseReady:
        AppSnackbar.success(
          message,
          onTap: () => _openAiFromSnackbar(event),
        );
        break;

      case EWsEventType.aiResponseFailed:
        AppSnackbar.error(
          message,
          onTap: () => _openAiFromSnackbar(event),
        );
        break;

      case EWsEventType.paymentFailed:
      case EWsEventType.subscriptionCanceled:
      case EWsEventType.assetCompressionFailed:
      case EWsEventType.ttsFailed:
        AppSnackbar.error(message);
        break;

      case EWsEventType.assetCompressing:
      case EWsEventType.signInAlert:
        AppSnackbar.info(message);
        break;

      case EWsEventType.iamUpdated:
      case EWsEventType.accessRevoked:
      case EWsEventType.sessionExpired:
        AppSnackbar.warning(message);
        break;

      default:
        AppSnackbar.info(message);
        break;
    }
  }

  // ============================================================
  // DISPATCH - per-controller data refresh / navigation
  // ============================================================

  Future<void> _guardDispatch(Type target, FutureOr<void> Function() fn) async {
    try {
      await fn();
    } catch (error, stackTrace) {
      debugPrint('[SocketController] Dispatch error in $target: $error');
      if (Get.isRegistered<LogService>()) {
        unawaited(
          Get.find<LogService>().logError(
            'Socket event dispatch failed ($target)',
            error: error,
            stackTrace: stackTrace,
            severity: LogConstants.severityError,
            metadata: LogMetadata(
              component: LogConstants.socketController,
              action: LogConstants.wsActionDispatch,
              endpoint: LogConstants.cableEndpoint,
              errorType: LogConstants.wsListenerError,
            ),
          ),
        );
      }
    }
  }

  Future<void> _dispatch(SocketMessage event, EWsEventType eventType) async {
    await _guardDispatch(PaymentController, () async {
      if (Get.isRegistered<PaymentController>()) {
        await Get.find<PaymentController>().onSocketEvent(
          eventType,
          event.message,
        );
      }
    });

    final isIntermediateAi = _isIntermediateAiEvent(event, eventType);
    final isChatRoomStatus = eventType == EWsEventType.chatRoomStatus;

    await _guardDispatch(ChatRoomsController, () {
      if (isChatRoomStatus && Get.isRegistered<ChatRoomsController>()) {
        final roomId = event.data?[AiKeys.roomId]?.toString();
        if (roomId != null && roomId.isNotEmpty) {
          Get.find<ChatRoomsController>().applyRoomStatus(
            roomId: roomId,
            processing: event.data?[AiKeys.processing] == true,
          );
        }
      }
    });

    await _guardDispatch(AiController, () async {
      if (Get.isRegistered<AiController>() && !isIntermediateAi) {
        final roomId = event.data?[AiKeys.roomId]?.toString();
        final messageId = event.data?[AiKeys.messageId]?.toString();
        await Get.find<AiController>().onSocketEvent(
          eventType,
          roomId,
          messageId: messageId,
          data: event.data,
        );
      }
    });

    await _guardDispatch(NotificationController, () {
      if (Get.isRegistered<NotificationController>() &&
          !isIntermediateAi &&
          !isChatRoomStatus) {
        final viewedInActiveAiRoom =
            (eventType == EWsEventType.aiResponseReady ||
                eventType == EWsEventType.aiResponseFailed) &&
            _isViewedInActiveAiRoom(event);
        Get.find<NotificationController>().onSocketNotification(
          event,
          markReadImmediately: viewedInActiveAiRoom,
        );
      }
    });
  }
}
