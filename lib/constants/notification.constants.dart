// lib/constants/notification.constants.dart

import 'package:rexone_mobile/config/config.dart';

/// Cross-platform notification filters and socket message types.
class NotificationConstants {
  const NotificationConstants._();

  // Filters
  static const String filterAll = 'all';
  static const String filterUnread = 'unread';
  static const String filterRead = 'read';

  static const List<String> allFilters = [filterAll, filterUnread, filterRead];

  // Operation statuses (matches Core NotificationConstants::OperationStatus)
  static const String statusQueued = 'queued';
  static const String statusProcessing = 'processing';
  static const String statusCompleted = 'completed';
  static const String statusFailed = 'failed';

  // Real-time socket message types
  static const String paymentSuccess = 'payment_success';
  static const String subscriptionCreated = 'subscription_created';
  static const String subscriptionResumed = 'subscription_resumed';
  static const String welcome = 'welcome';
  static const String aiResponseReady = 'ai_response_ready';
  static const String chatRoomStatus = 'chat_room_status';
  static const String assetCompressed = 'asset_compressed';
  static const String paymentFailed = 'payment_failed';
  static const String subscriptionCanceled = 'subscription_canceled';
  static const String aiResponseFailed = 'ai_response_failed';
  static const String assetCompressionFailed = 'asset_compression_failed';
  static const String assetCompressing = 'asset_compressing';
  static const String signInAlert = 'sign_in_alert';
  static const String iamUpdated = 'iam_updated';
  static const String accessUpdated = 'access_updated';
  static const String accessRevoked = 'access_revoked';
  static const String sessionExpired = 'session_expired';
  static const String sessionInvalidated = 'session_invalidated';

  static const String externalLinkScheme = 'https';

  /// App Group shared with iOS Live Activity widget extension.
  static String get iosAppGroupId => 'group.${AppConfig.iosAppId}';

  static String get appUrlScheme => AppConfig.appSlug;

  /// URL scheme registered for Live Activities (must match Info.plist).
  static String get iosLiveActivityUrlScheme => AppConfig.appSlug;
}
