// lib/models/log.model.dart
import 'package:rexone_mobile/constants/constants.dart';

class LogMetadata {
  final String? appVersion;
  final String? component;
  final String? action;
  final String? endpoint;
  final int? attempt;
  final String? userId;
  final int? statusCode;
  final String? errorType;

  const LogMetadata({
    this.appVersion,
    this.component,
    this.action,
    this.endpoint,
    this.attempt,
    this.userId,
    this.statusCode,
    this.errorType,
  });

  factory LogMetadata.fromJson(Map<String, dynamic> json) {
    return LogMetadata(
      appVersion: json[LogKeys.appVersion]?.toString(),
      component: json[LogKeys.component]?.toString(),
      action: json[LogKeys.action]?.toString(),
      endpoint: json[LogKeys.endpoint]?.toString(),
      attempt: (json[LogKeys.attempt] as num?)?.toInt(),
      userId: json[LogKeys.userId]?.toString(),
      statusCode: (json[LogKeys.statusCode] as num?)?.toInt(),
      errorType: json[LogKeys.errorType]?.toString(),
    );
  }

  LogMetadata copyWith({
    String? appVersion,
    String? component,
    String? action,
    String? endpoint,
    int? attempt,
    String? userId,
    int? statusCode,
    String? errorType,
  }) {
    return LogMetadata(
      appVersion: appVersion ?? this.appVersion,
      component: component ?? this.component,
      action: action ?? this.action,
      endpoint: endpoint ?? this.endpoint,
      attempt: attempt ?? this.attempt,
      userId: userId ?? this.userId,
      statusCode: statusCode ?? this.statusCode,
      errorType: errorType ?? this.errorType,
    );
  }

  Map<String, dynamic> toJson() => {
    if (appVersion != null) LogKeys.appVersion: appVersion,
    if (component != null) LogKeys.component: component,
    if (action != null) LogKeys.action: action,
    if (endpoint != null) LogKeys.endpoint: endpoint,
    if (attempt != null) LogKeys.attempt: attempt,
    if (userId != null) LogKeys.userId: userId,
    if (statusCode != null) LogKeys.statusCode: statusCode,
    if (errorType != null) LogKeys.errorType: errorType,
  };
}

class LogModel {
  final String message;
  final String severity;
  final String platform;
  final String environment;
  final String appVersion;
  final String os;
  final String osVersion;
  final String device;
  final String url;
  final String method;
  final List<String> stackTrace;
  final List<String> localStorageKeys;
  final LogMetadata metadata;

  LogModel({
    required this.message,
    this.severity = LogConstants.severityError,
    required this.platform,
    required this.environment,
    required this.appVersion,
    required this.os,
    required this.osVersion,
    required this.device,
    required this.url,
    this.method = LogConstants.appEvent,
    this.stackTrace = const [],
    this.localStorageKeys = const [],
    this.metadata = const LogMetadata(),
  });

  Map<String, dynamic> toJson() => {
    LogKeys.message: message,
    LogKeys.severity: severity,
    LogKeys.platform: platform,
    LogKeys.environment: environment,
    LogKeys.appVersion: appVersion,
    LogKeys.os: os,
    LogKeys.osVersion: osVersion,
    LogKeys.device: device,
    LogKeys.url: url,
    LogKeys.method: method,
    LogKeys.stackTrace: stackTrace,
    LogKeys.localStorageKeys: localStorageKeys,
    LogKeys.metadata: metadata.toJson(),
  };
}
