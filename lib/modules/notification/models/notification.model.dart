// lib/modules/notification/models/notification.model.dart
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/helpers/helpers.dart';

class NotificationMetadata {
  final String? type;
  final String? source;
  final String? userName;
  final String? time;
  final String? ctaText;
  final String? error;
  final List<dynamic>? assets;
  final String? productName;
  final String? activeUntil;
  final String? amount;
  final String? currency;
  final String? assetId;
  final String? status;
  final int? sizeBytes;
  final String? url;
  final String? messageId;
  final List<String>? messageIds;
  final String? roomId;
  final String? orderId;
  final String? channel;
  final dynamic thumbnail;

  const NotificationMetadata({
    this.type,
    this.source,
    this.userName,
    this.time,
    this.ctaText,
    this.error,
    this.assets,
    this.productName,
    this.activeUntil,
    this.amount,
    this.currency,
    this.assetId,
    this.status,
    this.sizeBytes,
    this.url,
    this.messageId,
    this.messageIds,
    this.roomId,
    this.orderId,
    this.channel,
    this.thumbnail,
  });

  factory NotificationMetadata.fromJson(Map<String, dynamic> json) {
    return NotificationMetadata(
      type: json[NotificationKeys.type]?.toString(),
      source: json[NotificationKeys.source]?.toString(),
      userName: json[NotificationKeys.userName]?.toString(),
      time: json[NotificationKeys.time]?.toString(),
      ctaText: json[NotificationKeys.ctaText]?.toString(),
      error: json[NotificationKeys.error]?.toString(),
      assets: json[NotificationKeys.assets] is List
          ? List<dynamic>.from(json[NotificationKeys.assets] as List)
          : null,
      productName: json[NotificationKeys.productName]?.toString(),
      activeUntil: json[NotificationKeys.activeUntil]?.toString(),
      amount: json[NotificationKeys.amount]?.toString(),
      currency: json[NotificationKeys.currency]?.toString(),
      assetId: json[NotificationKeys.assetId]?.toString(),
      status: json[NotificationKeys.status]?.toString(),
      sizeBytes: (json[NotificationKeys.sizeBytes] as num?)?.toInt(),
      url: json[NotificationKeys.url]?.toString(),
      messageId: json[NotificationKeys.messageId]?.toString(),
      messageIds: json[NotificationKeys.messageIds] is List
          ? (json[NotificationKeys.messageIds] as List)
                .map((e) => e.toString())
                .toList()
          : null,
      roomId: json[NotificationKeys.roomId]?.toString(),
      orderId: json[NotificationKeys.orderId]?.toString(),
      channel: json[NotificationKeys.channel]?.toString(),
      thumbnail: json[NotificationKeys.thumbnail],
    );
  }

  Map<String, dynamic> toJson() => {
    if (type != null) NotificationKeys.type: type,
    if (source != null) NotificationKeys.source: source,
    if (userName != null) NotificationKeys.userName: userName,
    if (time != null) NotificationKeys.time: time,
    if (ctaText != null) NotificationKeys.ctaText: ctaText,
    if (error != null) NotificationKeys.error: error,
    if (assets != null) NotificationKeys.assets: assets,
    if (productName != null) NotificationKeys.productName: productName,
    if (activeUntil != null) NotificationKeys.activeUntil: activeUntil,
    if (amount != null) NotificationKeys.amount: amount,
    if (currency != null) NotificationKeys.currency: currency,
    if (assetId != null) NotificationKeys.assetId: assetId,
    if (status != null) NotificationKeys.status: status,
    if (sizeBytes != null) NotificationKeys.sizeBytes: sizeBytes,
    if (url != null) NotificationKeys.url: url,
    if (messageId != null) NotificationKeys.messageId: messageId,
    if (messageIds != null) NotificationKeys.messageIds: messageIds,
    if (roomId != null) NotificationKeys.roomId: roomId,
    if (orderId != null) NotificationKeys.orderId: orderId,
    if (channel != null) NotificationKeys.channel: channel,
    if (thumbnail != null) NotificationKeys.thumbnail: thumbnail,
  };
}

/// Representation of an in-app user notification in the mobile client.
class NotificationModel {
  final String id;
  final String title;
  final String message;
  final String? link;
  final List<String> clients;
  final NotificationMetadata metadata;
  final String? operationId;
  final String? operationType;
  final String? operationStatus;
  final bool read;
  final DateTime? readAt;
  final String? notificationId;
  final DateTime createdAt;
  final DateTime? updatedAt;

  NotificationModel({
    required this.id,
    required this.title,
    required this.message,
    this.link,
    this.clients = const [
      AppConstants.platformWeb,
      AppConstants.platformMobile,
    ],
    this.metadata = const NotificationMetadata(),
    this.operationId,
    this.operationType,
    this.operationStatus,
    this.read = false,
    this.readAt,
    this.notificationId,
    required this.createdAt,
    this.updatedAt,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json[ApiKeys.id]?.toString() ?? '',
      title: json[NotificationKeys.title]?.toString() ?? '',
      message: json[NotificationKeys.message]?.toString() ?? '',
      link: json[NotificationKeys.link]?.toString(),
      clients: json[NotificationKeys.clients] is List
          ? List<String>.from(json[NotificationKeys.clients] as List)
          : const [AppConstants.platformWeb, AppConstants.platformMobile],
      metadata: json[NotificationKeys.metadata] is Map
          ? NotificationMetadata.fromJson(
              Map<String, dynamic>.from(json[NotificationKeys.metadata] as Map),
            )
          : const NotificationMetadata(),
      operationId: json[NotificationKeys.operationId]?.toString(),
      operationType: json[NotificationKeys.operationType]?.toString(),
      operationStatus: json[NotificationKeys.operationStatus]?.toString(),
      read: json[NotificationKeys.read] as bool? ?? false,
      readAt: AppDateTime.fromUtc(json[NotificationKeys.readAt]),
      notificationId: json[NotificationKeys.notificationId]?.toString(),
      createdAt:
          AppDateTime.fromUtc(json[NotificationKeys.createdAt]) ??
          DateTime.now(),
      updatedAt: AppDateTime.fromUtc(json[NotificationKeys.updatedAt]),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      ApiKeys.id: id,
      NotificationKeys.title: title,
      NotificationKeys.message: message,
      NotificationKeys.link: link,
      NotificationKeys.clients: clients,
      NotificationKeys.metadata: metadata.toJson(),
      NotificationKeys.operationId: operationId,
      NotificationKeys.operationType: operationType,
      NotificationKeys.operationStatus: operationStatus,
      NotificationKeys.read: read,
      NotificationKeys.readAt: AppDateTime.toUtcIso(readAt),
      NotificationKeys.notificationId: notificationId,
      NotificationKeys.createdAt: AppDateTime.toUtcIso(createdAt),
      NotificationKeys.updatedAt: AppDateTime.toUtcIso(updatedAt),
    };
  }

  NotificationModel copyWith({
    String? id,
    String? title,
    String? message,
    String? link,
    List<String>? clients,
    NotificationMetadata? metadata,
    String? operationId,
    String? operationType,
    String? operationStatus,
    bool? read,
    DateTime? readAt,
    String? notificationId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      link: link ?? this.link,
      clients: clients ?? this.clients,
      metadata: metadata ?? this.metadata,
      operationId: operationId ?? this.operationId,
      operationType: operationType ?? this.operationType,
      operationStatus: operationStatus ?? this.operationStatus,
      read: read ?? this.read,
      readAt: readAt ?? this.readAt,
      notificationId: notificationId ?? this.notificationId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
