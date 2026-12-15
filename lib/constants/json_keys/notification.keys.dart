// lib/constants/json_keys/notification.keys.dart

/// JSON keys for notification payloads, API responses, and socket events.
class NotificationKeys {
  const NotificationKeys._();

  static const String title = 'title';
  static const String message = 'message';
  static const String link = 'link';
  static const String ctaText = 'cta_text';
  static const String clients = 'clients';
  static const String metadata = 'metadata';
  static const String data = 'data';
  static const String type = 'type';
  static const String read = 'read';
  static const String readAt = 'read_at';
  static const String notificationId = 'notification_id';
  static const String createdAt = 'created_at';
  static const String updatedAt = 'updated_at';
  static const String unreadCount = 'unread_count';
  static const String filter = 'filter';
  static const String updatedCount = 'updated_count';

  // Top-level operation tracking keys
  static const String operationId = 'operation_id';
  static const String operationType = 'operation_type';
  static const String operationStatus = 'operation_status';

  // Canonical UserNotification::Metadata keys (Law U15)
  static const String source = 'source';
  static const String userName = 'user_name';
  static const String time = 'time';
  static const String error = 'error';
  static const String assets = 'assets';
  static const String productName = 'product_name';
  static const String activeUntil = 'active_until';
  static const String amount = 'amount';
  static const String currency = 'currency';
  static const String assetId = 'asset_id';
  static const String status = 'status';
  static const String sizeBytes = 'size_bytes';
  static const String url = 'url';
  static const String messageId = 'message_id';
  static const String messageIds = 'message_ids';
  static const String roomId = 'room_id';
  static const String orderId = 'order_id';
  static const String channel = 'channel';
  static const String thumbnail = 'thumbnail';
  static const String silent = 'silent';
}
