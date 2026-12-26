// lib/services/socket.service.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/config/config.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/services/log.service.dart';
import 'package:rexone_mobile/services/network.service.dart';

class SocketMessage {
  final String? id;
  final String? notificationId;
  final String type;
  final String? title;
  final String? message;
  final String? link;
  final String? operationId;
  final String? operationType;
  final String? operationStatus;
  final List<String>? clients;
  final Map<String, dynamic>? data;
  final String? createdAt;
  final String? channel;

  SocketMessage({
    this.id,
    this.notificationId,
    required this.type,
    this.title,
    this.message,
    this.link,
    this.operationId,
    this.operationType,
    this.operationStatus,
    this.clients,
    this.data,
    this.createdAt,
    this.channel,
  });

  factory SocketMessage.fromJson(Map<String, dynamic> json, {String? channel}) {
    List<String>? parsedClients;
    final rawClients = json[NotificationKeys.clients];
    if (rawClients is List) {
      parsedClients = rawClients.map((item) => item.toString()).toList();
    }

    return SocketMessage(
      id: json[ApiKeys.id]?.toString(),
      notificationId: json[NotificationKeys.notificationId]?.toString(),
      type: json[SocketKeys.type]?.toString() ?? '',
      title: json[NotificationKeys.title]?.toString(),
      message: json[SocketKeys.message]?.toString(),
      link: json[NotificationKeys.link]?.toString(),
      operationId: json[NotificationKeys.operationId]?.toString(),
      operationType: json[NotificationKeys.operationType]?.toString(),
      operationStatus: json[NotificationKeys.operationStatus]?.toString(),
      clients: parsedClients,
      data: json[SocketKeys.data] is Map
          ? Map<String, dynamic>.from(json[SocketKeys.data] as Map)
          : null,
      createdAt: json[SocketKeys.createdAt]?.toString(),
      channel: channel,
    );
  }
}

class SocketService extends GetxService with WidgetsBindingObserver {
  WebSocket? _ws;
  StreamSubscription<dynamic>? _wsSub;
  String? _token;
  bool _isConnecting = false;
  final RxBool isConnected = false.obs;
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 5;
  static const Duration _livenessCheckInterval = Duration(seconds: 3);
  static const Duration _livenessTimeout = Duration(seconds: 10);
  static const Duration _resumeStaleThreshold = Duration(seconds: 6);
  Timer? _reconnectTimer;
  Timer? _livenessTimer;
  DateTime? _lastFrameAt;
  bool _isInBackground = false;
  bool _welcomed = false;

  /// While true, a dropped socket is reconnected even in the background.
  bool allowBackgroundReconnect = false;

  /// Optional callback invoked when ActionCable sends a disconnect frame with
  /// reason "unauthorized".
  void Function(String reason)? onUnauthorizedDisconnect;

  final StreamController<SocketMessage> _streamController =
      StreamController<SocketMessage>.broadcast();

  final Set<String> _subscribed = <String>{};
  final Map<String, Completer<bool>> _pendingSubs = {};
  final Map<String, String> _identifiers = {};

  bool get isNotificationChannelReady =>
      isConnected.value && _subscribed.contains(SocketKeys.notificationChannel);

  Stream<SocketMessage> get stream => _streamController.stream;

  bool get _isOnline =>
      !Get.isRegistered<NetworkService>() ||
      Get.find<NetworkService>().isOnline.value;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    disconnect();
    _streamController.close();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        // Do NOT treat `inactive` as background on iOS (Control Center / Face ID).
        _isInBackground = true;
        if (allowBackgroundReconnect) {
          if (!isConnected.value && !_isConnecting) {
            _scheduleReconnect();
          }
          break;
        }
        _reconnectTimer?.cancel();
        _reconnectTimer = null;
        _livenessTimer?.cancel();
        _livenessTimer = null;

      case AppLifecycleState.resumed:
        _isInBackground = false;
        if (_token == null) break;
        if (!isConnected.value && !_isConnecting) {
          _reconnectAttempts = 0;
          connect(_token);
        } else if (isConnected.value) {
          final silentFor = _lastFrameAt == null
              ? _resumeStaleThreshold
              : DateTime.now().difference(_lastFrameAt!);
          if (silentFor >= _resumeStaleThreshold) {
            _recycleSocket(resetAttempts: true);
          } else {
            _startLivenessWatchdog();
            if (!_subscribed.contains(SocketKeys.notificationChannel) &&
                _welcomed) {
              unawaited(_subscribeNotificationChannel());
            }
          }
        }

      default:
        break;
    }
  }

  void connect(String? token) async {
    if (_isConnecting) return;

    if (token == null || token.trim().isEmpty) {
      disconnect();
      return;
    }

    final cleanToken = token.replaceAll('"', '').trim();
    if (_ws != null && isConnected.value && _token == cleanToken) {
      if (!_subscribed.contains(SocketKeys.notificationChannel) && _welcomed) {
        unawaited(_subscribeNotificationChannel());
      }
      return;
    }

    _cleanup();
    _token = cleanToken;
    _isConnecting = true;

    final wsUrl = '${AppConfig.wsBaseUrl}/cable?token=$_token';
    debugPrint(
      '[SocketService] Connecting to WebSocket: ${AppConfig.wsBaseUrl}/cable?token=[REDACTED]',
    );

    try {
      final socket = await WebSocket.connect(wsUrl)
          .timeout(const Duration(seconds: 10));

      if (_token != cleanToken || !_isConnecting) {
        try {
          await socket.close(WebSocketStatus.normalClosure);
        } catch (_) {}
        return;
      }

      _ws = socket;
      _isConnecting = false;
      isConnected.value = true;
      _reconnectAttempts = 0;
      _welcomed = false;
      _lastFrameAt = DateTime.now();
      _startLivenessWatchdog();

      _wsSub = socket.listen(
        (raw) => _handleMessage(socket, raw),
        onDone: () => _handleDone(socket),
        onError: (Object error, StackTrace stackTrace) =>
            _handleError(socket, error, stackTrace),
        cancelOnError: false,
      );
    } catch (e, stackTrace) {
      debugPrint('[SocketService] WebSocket connection error: $e');
      _isConnecting = false;
      isConnected.value = false;
      final severity = _reconnectAttempts >= _maxReconnectAttempts - 1
          ? LogConstants.severityError
          : LogConstants.severityWarning;
      _reportWsError(
        message: 'WebSocket connection failed',
        action: LogConstants.wsActionConnect,
        errorType: LogConstants.wsConnectFailed,
        severity: severity,
        error: e,
        stackTrace: stackTrace,
      );
      _scheduleReconnect();
    }
  }

  void disconnect() {
    _token = null;
    _isConnecting = false;
    _reconnectAttempts = 0;
    _cleanup();
  }

  void reconnectIfNeeded() {
    final token = _token;
    if (token == null || token.isEmpty) return;
    if (isConnected.value || _isConnecting) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _reconnectAttempts = 0;
    connect(token);
  }

  /// Recycles a potentially half-open WebSocket when the OS switches network
  /// routes (for example Wi-Fi <-> Cellular or VPN toggle) while online.
  void handleNetworkRouteChanged() {
    final token = _token;
    if (token == null || token.isEmpty) return;
    if (!isConnected.value) {
      reconnectIfNeeded();
      return;
    }

    final frameStale =
        _lastFrameAt == null ||
        DateTime.now().difference(_lastFrameAt!) >= const Duration(seconds: 4);
    if (!frameStale) return;

    debugPrint(
      '🔌 [SocketService] Network route switched - recycling socket immediately',
    );
    _recycleSocket(resetAttempts: true);
  }

  void _recycleSocket({bool resetAttempts = false}) {
    final token = _token;
    if (token == null || token.isEmpty) return;
    if (resetAttempts) _reconnectAttempts = 0;
    _isConnecting = false;
    _cleanup();
    connect(token);
  }

  void _cleanup() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _livenessTimer?.cancel();
    _livenessTimer = null;
    _lastFrameAt = null;
    _welcomed = false;
    _failPendingSubs();

    final sub = _wsSub;
    _wsSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }

    final existing = _ws;
    _ws = null;
    if (existing != null) {
      try {
        existing.close(WebSocketStatus.normalClosure);
      } catch (e) {
        debugPrint('[SocketService] Error closing socket: $e');
      }
    }

    isConnected.value = false;
  }

  void _failPendingSubs() {
    for (final completer in _pendingSubs.values) {
      if (!completer.isCompleted) {
        completer.complete(false);
      }
    }
    _pendingSubs.clear();
    _subscribed.clear();
  }

  String _identifierFor(String channel) =>
      _identifiers[channel] ?? jsonEncode({SocketKeys.channel: channel});

  String? _channelFromIdentifier(dynamic identifier) {
    if (identifier == null) return null;
    try {
      final decoded = identifier is String
          ? jsonDecode(identifier)
          : identifier;
      if (decoded is Map) {
        return decoded[SocketKeys.channel]?.toString();
      }
    } catch (e, stackTrace) {
      debugPrint('[SocketService] Error decoding channel identifier: $e');
      _reportWsError(
        message: 'WebSocket channel identifier parse error',
        action: LogConstants.wsActionParseMessage,
        errorType: LogConstants.wsParseError,
        error: e,
        stackTrace: stackTrace,
      );
    }
    return null;
  }

  Future<void> _subscribeNotificationChannel() async {
    final socket = _ws;
    final ok = await subscribe(SocketKeys.notificationChannel);
    if (ok) return;
    if (!identical(socket, _ws) || _token == null) return;
    _recycleSocket();
  }

  Future<bool> subscribe(String channel, {Map<String, dynamic>? params}) async {
    if (!isConnected.value) return false;
    if (_subscribed.contains(channel)) return true;

    final existing = _pendingSubs[channel];
    if (existing != null) return existing.future;

    final completer = Completer<bool>();
    _pendingSubs[channel] = completer;

    _identifiers[channel] = jsonEncode({
      SocketKeys.channel: channel,
      ...?params,
    });
    send({
      SocketKeys.command: SocketKeys.subscribe,
      SocketKeys.identifier: _identifiers[channel],
    });

    try {
      return await completer.future.timeout(const Duration(seconds: 10));
    } on TimeoutException catch (e, stackTrace) {
      _reportWsError(
        message: 'WebSocket subscribe timeout: $channel',
        action: LogConstants.wsActionSubscribe,
        errorType: LogConstants.wsSubscribeTimeout,
        severity: LogConstants.severityWarning,
        error: e,
        stackTrace: stackTrace,
      );
      return false;
    } finally {
      if (_pendingSubs[channel] == completer) {
        _pendingSubs.remove(channel);
      }
    }
  }

  void unsubscribe(String channel) {
    send({
      SocketKeys.command: SocketKeys.unsubscribe,
      SocketKeys.identifier: _identifierFor(channel),
    });
    _identifiers.remove(channel);
    _subscribed.remove(channel);
    final completer = _pendingSubs.remove(channel);
    if (completer != null && !completer.isCompleted) {
      completer.complete(false);
    }
  }

  void perform(String channel, String action, [Map<String, dynamic>? data]) {
    send({
      SocketKeys.command: SocketKeys.message,
      SocketKeys.identifier: _identifierFor(channel),
      SocketKeys.data: jsonEncode({SpeechKeys.action: action, ...?data}),
    });
  }

  void send(Map<String, dynamic> data) {
    final socket = _ws;
    if (socket != null && isConnected.value) {
      try {
        socket.add(jsonEncode(data));
      } catch (e, stackTrace) {
        _reportWsError(
          message: 'WebSocket send failed',
          action: LogConstants.wsActionSend,
          errorType: LogConstants.wsSendFailed,
          error: e,
          stackTrace: stackTrace,
        );
        _handleDone(socket);
      }
    }
  }

  void _completeSubscribe(String? channel, bool success) {
    if (channel == null || channel.isEmpty) return;
    if (success) {
      _subscribed.add(channel);
    } else {
      _subscribed.remove(channel);
    }
    final completer = _pendingSubs.remove(channel);
    if (completer != null && !completer.isCompleted) {
      completer.complete(success);
    }
  }

  void _handleMessage(WebSocket socket, dynamic raw) {
    if (!identical(socket, _ws)) return;
    _lastFrameAt = DateTime.now();
    try {
      final decoded = jsonDecode(raw.toString());
      if (decoded is! Map) {
        throw const FormatException('WebSocket frame is not a JSON object');
      }
      final data = Map<String, dynamic>.from(decoded);
      final frameType = data[SocketKeys.type]?.toString();
      final channel = _channelFromIdentifier(data[SocketKeys.identifier]);

      if (frameType == SocketConstants.welcome) {
        _welcomed = true;
        unawaited(_subscribeNotificationChannel());
        return;
      }

      if (frameType == SocketConstants.ping) return;

      if (frameType == SocketConstants.confirmSubscription) {
        _completeSubscribe(channel, true);
        return;
      }

      if (frameType == SocketConstants.rejectSubscription) {
        _reportWsError(
          message: 'WebSocket subscription rejected: ${channel ?? 'unknown'}',
          action: LogConstants.wsActionSubscribe,
          errorType: LogConstants.wsSubscribeRejected,
          severity: LogConstants.severityError,
        );
        _completeSubscribe(channel, false);
        return;
      }

      if (frameType == 'disconnect') {
        final reason = data['reason']?.toString() ?? 'unknown';
        final shouldReconnect = data['reconnect'] != false;
        _reportWsError(
          message: 'WebSocket server disconnect: $reason',
          action: LogConstants.wsActionDisconnect,
          errorType: LogConstants.wsServerDisconnect,
          severity: reason == 'unauthorized'
              ? LogConstants.severityError
              : LogConstants.severityWarning,
        );
        if (reason == 'unauthorized') {
          onUnauthorizedDisconnect?.call(reason);
          disconnect();
          return;
        }
        _cleanup();
        if (shouldReconnect && _token != null) {
          _scheduleReconnect();
        }
        return;
      }

      if (data[SocketKeys.message] != null && data[SocketKeys.message] is Map) {
        final payload = Map<String, dynamic>.from(
          data[SocketKeys.message] as Map,
        );
        final socketMsg = SocketMessage.fromJson(payload, channel: channel);
        _notifyListeners(socketMsg);
        return;
      }
    } catch (e, stackTrace) {
      debugPrint('[SocketService] JSON parse error: $e');
      _reportWsError(
        message: 'WebSocket inbound frame parse error',
        action: LogConstants.wsActionParseMessage,
        errorType: LogConstants.wsParseError,
        error: e,
        stackTrace: stackTrace,
      );
    }
  }

  void _handleDone(WebSocket socket) {
    if (!identical(socket, _ws)) return;
    final closeCode = socket.closeCode;
    _livenessTimer?.cancel();
    _livenessTimer = null;
    _lastFrameAt = null;
    _welcomed = false;
    final sub = _wsSub;
    _wsSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    _ws = null;
    isConnected.value = false;
    _isConnecting = false;
    _failPendingSubs();

    if (closeCode != null &&
        closeCode != WebSocketStatus.normalClosure &&
        closeCode != WebSocketStatus.goingAway) {
      _reportWsError(
        message: 'WebSocket closed unexpectedly',
        action: LogConstants.wsActionDisconnect,
        errorType: LogConstants.wsRuntimeError,
        severity: LogConstants.severityWarning,
        statusCode: closeCode,
      );
    }

    if (_token != null) {
      _scheduleReconnect();
    }
  }

  void _startLivenessWatchdog() {
    _livenessTimer?.cancel();
    _livenessTimer = Timer.periodic(_livenessCheckInterval, (_) {
      final socket = _ws;
      if (!isConnected.value || socket == null || _lastFrameAt == null) return;
      final silentFor = DateTime.now().difference(_lastFrameAt!);
      if (silentFor <= _livenessTimeout) return;

      _reportWsError(
        message: 'WebSocket liveness timeout',
        action: LogConstants.wsActionLiveness,
        errorType: LogConstants.wsLivenessTimeout,
        severity: LogConstants.severityWarning,
      );
      _handleDone(socket);
      try {
        socket.close(WebSocketStatus.goingAway);
      } catch (_) {}
    });
  }

  void _handleError(WebSocket socket, Object error, StackTrace stackTrace) {
    if (!identical(socket, _ws)) return;
    _reportWsError(
      message: 'WebSocket stream runtime error',
      action: LogConstants.wsActionDisconnect,
      errorType: LogConstants.wsRuntimeError,
      severity: LogConstants.severityWarning,
      error: error,
      stackTrace: stackTrace,
    );
  }

  void _scheduleReconnect() {
    if (_isInBackground && !allowBackgroundReconnect) return;

    final keepTrying = allowBackgroundReconnect;
    if ((keepTrying || _reconnectAttempts < _maxReconnectAttempts) &&
        _token != null) {
      _reconnectAttempts++;
      var delay = Duration(seconds: 2 * _reconnectAttempts);
      if (delay > const Duration(seconds: 10)) {
        delay = const Duration(seconds: 10);
      }
      _reconnectTimer?.cancel();
      _reconnectTimer = Timer(delay, () {
        if (_token != null && (!_isInBackground || allowBackgroundReconnect)) {
          connect(_token);
        }
      });
    } else {
      _isConnecting = false;
      _reportWsError(
        message: 'WebSocket max reconnect attempts reached',
        action: LogConstants.wsActionReconnectExhausted,
        errorType: LogConstants.wsReconnectExhausted,
        severity: LogConstants.severityError,
      );
    }
  }

  void _reportWsError({
    required String message,
    required String action,
    required String errorType,
    String severity = LogConstants.severityError,
    int? statusCode,
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (!_isOnline) return;
    if (_isInBackground && !allowBackgroundReconnect) return;
    if (!Get.isRegistered<LogService>()) return;

    unawaited(
      Get.find<LogService>().logError(
        message,
        error: error,
        stackTrace: stackTrace,
        severity: severity,
        metadata: LogMetadata(
          component: LogConstants.socketService,
          action: action,
          endpoint: LogConstants.cableEndpoint,
          attempt: _reconnectAttempts > 0 ? _reconnectAttempts : null,
          statusCode: statusCode,
          errorType: errorType,
        ),
      ),
    );
  }

  @visibleForTesting
  void debugInjectRawFrame(WebSocket socket, dynamic raw) =>
      _handleMessage(socket, raw);

  @visibleForTesting
  void debugHandleDone(WebSocket socket) => _handleDone(socket);

  @visibleForTesting
  void debugAttachSocketForTest(WebSocket socket, {required String token}) {
    _ws = socket;
    _token = token;
    isConnected.value = true;
    _lastFrameAt = DateTime.now();
  }

  void _notifyListeners(SocketMessage msg) {
    _streamController.add(msg);
  }
}
