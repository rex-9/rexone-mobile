import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/models/asset.model.dart';

class AiMessageMetadata {
  final String? status;
  final String? ttsStatus;
  final String? ttsError;
  final String? systemPrompt;
  final double? temperature;
  final int? maxTokens;
  final String? error;
  final String? assistantMessageId;
  final Map<String, dynamic>? usage;
  final String? model;
  final String? splitId;
  final int? chunkIndex;
  final int? totalChunks;

  const AiMessageMetadata({
    this.status,
    this.ttsStatus,
    this.ttsError,
    this.systemPrompt,
    this.temperature,
    this.maxTokens,
    this.error,
    this.assistantMessageId,
    this.usage,
    this.model,
    this.splitId,
    this.chunkIndex,
    this.totalChunks,
  });

  factory AiMessageMetadata.fromJson(Map<String, dynamic> json) {
    return AiMessageMetadata(
      status: json[AiKeys.status]?.toString(),
      ttsStatus: json[AiKeys.ttsStatus]?.toString(),
      ttsError: json[AiKeys.ttsError]?.toString(),
      systemPrompt: json[AiKeys.systemPrompt]?.toString(),
      temperature: (json[AiKeys.temperature] as num?)?.toDouble(),
      maxTokens: (json[AiKeys.maxTokens] as num?)?.toInt(),
      error: json[AiKeys.error]?.toString(),
      assistantMessageId: json[AiKeys.assistantMessageId]?.toString(),
      usage: json[AiKeys.usage] is Map
          ? Map<String, dynamic>.from(json[AiKeys.usage] as Map)
          : null,
      model: json[AiKeys.model]?.toString(),
      splitId: json[AiKeys.splitId]?.toString(),
      chunkIndex: (json[AiKeys.chunkIndex] as num?)?.toInt(),
      totalChunks: (json[AiKeys.totalChunks] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
    if (status != null) AiKeys.status: status,
    if (ttsStatus != null) AiKeys.ttsStatus: ttsStatus,
    if (ttsError != null) AiKeys.ttsError: ttsError,
    if (systemPrompt != null) AiKeys.systemPrompt: systemPrompt,
    if (temperature != null) AiKeys.temperature: temperature,
    if (maxTokens != null) AiKeys.maxTokens: maxTokens,
    if (error != null) AiKeys.error: error,
    if (assistantMessageId != null)
      AiKeys.assistantMessageId: assistantMessageId,
    if (usage != null) AiKeys.usage: usage,
    if (model != null) AiKeys.model: model,
    if (splitId != null) AiKeys.splitId: splitId,
    if (chunkIndex != null) AiKeys.chunkIndex: chunkIndex,
    if (totalChunks != null) AiKeys.totalChunks: totalChunks,
  };
}

class AiMessageModel {
  final String id;
  final String role; // EChatRole.name // "user" | "assistant"
  final String content;
  final String? roomId;
  final String?
  status; // EAiMessageStatus.name //"queued" | "processing" | "completed" | "failed"
  final String? ttsStatus;
  final AiMessageMetadata? metadata;
  final List<AssetModel> assets;
  final String createdAt;

  AiMessageModel({
    required this.id,
    required this.role,
    required this.content,
    this.roomId,
    this.status,
    this.ttsStatus,
    this.metadata,
    this.assets = const [],
    required this.createdAt,
  });

  factory AiMessageModel.fromJson(Map<String, dynamic> json) {
    final metadata = json[AiKeys.metadata] is Map
        ? AiMessageMetadata.fromJson(
            Map<String, dynamic>.from(json[AiKeys.metadata] as Map),
          )
        : null;
    final rawAssets = json[AiKeys.assets];
    final assets = rawAssets is List
        ? rawAssets
              .whereType<Map>()
              .map(
                (item) => AssetModel.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList()
        : const <AssetModel>[];

    return AiMessageModel(
      id: json[ApiKeys.id]?.toString() ?? '',
      role: json[AiKeys.role]?.toString() ?? EChatRole.user.name,
      content: json[AiKeys.content]?.toString() ?? '',
      roomId: json[AiKeys.roomId]?.toString(),
      status: metadata?.status,
      ttsStatus: metadata?.ttsStatus,
      metadata: metadata,
      assets: assets,
      createdAt: json[AiKeys.createdAt]?.toString() ?? '',
    );
  }

  bool get isUser => role == EChatRole.user.name;
  bool get isAssistant => role == EChatRole.assistant.name;
  bool get isSystem => role == EChatRole.system.name;

  bool get isCompleted => status == EAiMessageStatus.completed.name;
  bool get isProcessing =>
      status == EAiMessageStatus.queued.name ||
      status == EAiMessageStatus.processing.name;
  bool get isQueued => status == EAiMessageStatus.queued.name;
  bool get isFailed => status == EAiMessageStatus.failed.name;
  bool get isCancelled => status == EAiMessageStatus.cancelled.name;

  List<AssetModel> get nonTtsAssets => assets
      .where((asset) => asset.type != AiKeys.tts && asset.url.isNotEmpty)
      .toList(growable: false);

  String? get audioUrl {
    for (final asset in assets) {
      if ((asset.type == AiKeys.tts || asset.isAudioMedia) &&
          asset.url.isNotEmpty) {
        return asset.url;
      }
    }
    return null;
  }

  bool get hasAudio => audioUrl != null;

  AiMessageModel copyWith({
    String? id,
    String? role,
    String? content,
    String? roomId,
    String? status,
    String? ttsStatus,
    AiMessageMetadata? metadata,
    List<AssetModel>? assets,
    String? createdAt,
  }) {
    return AiMessageModel(
      id: id ?? this.id,
      role: role ?? this.role,
      content: content ?? this.content,
      roomId: roomId ?? this.roomId,
      status: status ?? this.status,
      ttsStatus: ttsStatus ?? this.ttsStatus,
      metadata: metadata ?? this.metadata,
      assets: assets ?? this.assets,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    ApiKeys.id: id,
    AiKeys.role: role,
    AiKeys.content: content,
    if (roomId != null) AiKeys.roomId: roomId,
    if (status != null) AiKeys.status: status,
    if (ttsStatus != null) AiKeys.ttsStatus: ttsStatus,
    if (metadata != null) AiKeys.metadata: metadata!.toJson(),
    AiKeys.assets: assets.map((a) => a.toJson()).toList(),
    AiKeys.createdAt: createdAt,
  };
}

class AiRoomMetadata {
  final String? topic;
  final String? contextSummary;

  const AiRoomMetadata({
    this.topic,
    this.contextSummary,
  });

  factory AiRoomMetadata.fromJson(Map<String, dynamic> json) {
    return AiRoomMetadata(
      topic: json[AiKeys.topic]?.toString(),
      contextSummary: json[AiKeys.contextSummary]?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    if (topic != null) AiKeys.topic: topic,
    if (contextSummary != null) AiKeys.contextSummary: contextSummary,
  };
}

class AiRoomModel {
  final String id;
  final String title;
  final AiRoomMetadata? metadata;
  final int messageCount;
  final String? lastMessage;
  final String createdAt;
  final String updatedAt;
  final bool processing;

  AiRoomModel({
    required this.id,
    required this.title,
    this.metadata,
    required this.messageCount,
    this.lastMessage,
    required this.createdAt,
    required this.updatedAt,
    required this.processing,
  });

  factory AiRoomModel.fromJson(Map<String, dynamic> json) {
    return AiRoomModel(
      id: json[ApiKeys.id]?.toString() ?? '',
      title: json[AiKeys.title]?.toString() ?? AppLocales.ai.newChat.tr,
      metadata: json[AiKeys.metadata] is Map
          ? AiRoomMetadata.fromJson(
              Map<String, dynamic>.from(json[AiKeys.metadata] as Map),
            )
          : null,
      messageCount: json[AiKeys.messageCount] is int
          ? json[AiKeys.messageCount] as int
          : int.tryParse(json[AiKeys.messageCount]?.toString() ?? '0') ?? 0,
      lastMessage: json[AiKeys.lastMessage]?.toString(),
      createdAt: json[AiKeys.createdAt]?.toString() ?? '',
      updatedAt: json[AiKeys.updatedAt]?.toString() ?? '',
      processing: json[AiKeys.processing] == true,
    );
  }

  AiRoomModel copyWith({
    String? id,
    String? title,
    AiRoomMetadata? metadata,
    int? messageCount,
    String? lastMessage,
    String? createdAt,
    String? updatedAt,
    bool? processing,
  }) {
    return AiRoomModel(
      id: id ?? this.id,
      title: title ?? this.title,
      metadata: metadata ?? this.metadata,
      messageCount: messageCount ?? this.messageCount,
      lastMessage: lastMessage ?? this.lastMessage,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      processing: processing ?? this.processing,
    );
  }
}

class AiSlashPresetModel {
  final String key;
  final String name;
  final String command;
  final String description;

  const AiSlashPresetModel({
    required this.key,
    required this.name,
    required this.command,
    required this.description,
  });

  factory AiSlashPresetModel.fromJson(Map<String, dynamic> json) {
    final key = json[AiKeys.key]?.toString() ?? '';
    return AiSlashPresetModel(
      key: key,
      name: json[AiKeys.name]?.toString() ?? key,
      command: json[AiKeys.command]?.toString() ?? '/$key',
      description: json[AiKeys.description]?.toString() ?? '',
    );
  }
}
