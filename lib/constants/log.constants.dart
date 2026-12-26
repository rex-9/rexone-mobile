/// Constants for the client log/telemetry service.
class LogConstants {
  const LogConstants._();

  static const library = 'library';
  static const flutterFramework = 'flutter_framework';
  static const context = 'context';
  static const summary = 'summary';
  static const source = 'source';
  static const platformDispatcherError = 'PlatformDispatcher.onError';
  static const getStorage = 'GetStorage';
  static const homePage = 'HomePage';
  static const devButton = 'dev_button';
  static const storageIssue = 'storage_issue';
  static const flutterError = 'flutter_error';
  static const platformError = 'platform_error';
  static const severityDebug = 'debug';
  static const severityInfo = 'info';
  static const severityWarning = 'warning';
  static const severityError = 'error';
  static const severityCritical = 'critical';
  static const ios = 'ios';
  static const android = 'android';
  static const mobile = 'mobile';
  static const appleDevice = 'Apple Device';
  static const androidDevice = 'Android Device';
  static const appEvent = 'APP_EVENT';

  // WebSocket / Real-Time Observability
  static const socketService = 'SocketService';
  static const socketController = 'SocketController';
  static const notificationController = 'NotificationController';
  static const speechService = 'SpeechService';
  static const cableEndpoint = '/cable';

  static const wsActionConnect = 'connect';
  static const wsActionSubscribe = 'subscribe';
  static const wsActionParseMessage = 'parse_message';
  static const wsActionDisconnect = 'disconnect';
  static const wsActionReconnectExhausted = 'reconnect_exhausted';
  static const wsActionSend = 'send';
  static const wsActionDispatch = 'dispatch';
  static const wsActionLiveness = 'liveness';

  static const wsConnectFailed = 'ws_connect_failed';
  static const wsSubscribeRejected = 'ws_subscribe_rejected';
  static const wsSubscribeTimeout = 'ws_subscribe_timeout';
  static const wsParseError = 'ws_parse_error';
  static const wsRuntimeError = 'ws_runtime_error';
  static const wsReconnectExhausted = 'ws_reconnect_exhausted';
  static const wsSendFailed = 'ws_send_failed';
  static const wsListenerError = 'ws_listener_error';
  static const wsServerDisconnect = 'ws_server_disconnect';
  static const wsLivenessTimeout = 'ws_liveness_timeout';
}
