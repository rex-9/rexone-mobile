import 'package:rexone_mobile/constants/constants.dart';

class AiChatRequest {
  final String message;
  final String? roomId;
  final String? profileKey;
  final List<String> assetIds;
  final String? locale;
  final Map<String, dynamic>? context;

  const AiChatRequest({
    required this.message,
    this.roomId,
    this.profileKey,
    this.assetIds = const [],
    this.locale,
    this.context,
  });

  Map<String, dynamic> toJson() => {
    ApiKeys.message: message,
    if (roomId != null && roomId!.isNotEmpty) AiKeys.roomId: roomId,
    if (profileKey != null && profileKey!.isNotEmpty)
      AiKeys.profileKey: profileKey,
    if (assetIds.isNotEmpty) AiKeys.assetIds: assetIds,
    if (locale != null && locale!.isNotEmpty) AiKeys.locale: locale,
    if (context != null && context!.isNotEmpty) AiKeys.context: context,
  };
}
