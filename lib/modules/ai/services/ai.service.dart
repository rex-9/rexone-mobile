// lib/modules/ai/services/ai.service.dart
import 'package:get/get.dart';
import 'package:rexone_mobile/constants/constants.dart';
import 'package:rexone_mobile/models/models.dart';
import 'package:rexone_mobile/routes/routes.dart';
import 'package:rexone_mobile/services/api.service.dart';

import '../requests/requests.dart';
import '../models/models.dart';

class AiService extends GetxService {
  late final ApiService _api;

  @override
  void onInit() {
    super.onInit();
    _api = Get.find<ApiService>();
  }

  // ============================================================
  // CHAT
  // ============================================================
  Future<ApiResponse<AiMessageModel>> chat(AiChatRequest request) async {
    final response = await _api.post(
      ServerRoutes.aiChat,
      request.toJson(),
      showLoading: false,
    );
    return _api.parseRecord<AiMessageModel>(
      response,
      AiMessageModel.fromJson,
    );
  }

  // ============================================================
  // HISTORY
  // ============================================================
  Future<PaginatedResponse<AiMessageModel>> getHistory({
    String? roomId,
  }) async {
    final query = <String, dynamic>{};
    if (roomId != null && roomId.isNotEmpty) query[AiKeys.roomId] = roomId;
    final response = await _api.get(ServerRoutes.aiHistory, query: query);
    return _api.parsePagyList<AiMessageModel>(
      response,
      AiMessageModel.fromJson,
    );
  }

  Future<ApiResponse<void>> clearHistory({String? roomId}) async {
    final query = <String, dynamic>{};
    if (roomId != null && roomId.isNotEmpty) query[AiKeys.roomId] = roomId;
    final response = await _api.delete(ServerRoutes.aiClear, query: query);
    return _api.parseRecord<void>(response);
  }

  // ============================================================
  // ROOMS
  // ============================================================
  Future<PaginatedResponse<AiRoomModel>> getRooms({
    int? page,
    int? limit,
    String? search,
  }) async {
    final query = <String, dynamic>{};
    if (page != null) query[ApiKeys.page] = page.toString();
    if (limit != null) query[ApiKeys.limit] = limit.toString();
    if (search != null && search.trim().isNotEmpty) {
      query[AiKeys.search] = search.trim();
    }
    final response = await _api.get(
      ServerRoutes.aiRooms,
      query: query,
      showLoading: false,
    );
    return _api.parsePagyList<AiRoomModel>(
      response,
      AiRoomModel.fromJson,
    );
  }

  Future<ApiResponse<AiRoomModel>> cancelRoom(String roomId) async {
    final response = await _api.post(
      ServerRoutes.chatRoomCancel(roomId),
      const <String, dynamic>{},
      showLoading: false,
    );
    return _api.parseRecord<AiRoomModel>(
      response,
      AiRoomModel.fromJson,
    );
  }

  Future<List<AiSlashPresetModel>> getPresets() async {
    final response = await _api.get(
      ServerRoutes.chatPresets,
      showLoading: false,
    );
    final raw = response.body;
    if (raw is Map && raw['data'] is List) {
      return (raw['data'] as List)
          .whereType<Map>()
          .map(
            (item) =>
                AiSlashPresetModel.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList(growable: false);
    }
    return const [];
  }

  Future<ApiResponse<AiRoomModel>> createRoom(CreateRoomRequest request) async {
    final response = await _api.post(ServerRoutes.aiRooms, request.toJson());
    return _api.parseRecord<AiRoomModel>(
      response,
      AiRoomModel.fromJson,
    );
  }

  Future<ApiResponse<AiRoomModel>> renameRoom(String roomId, String title) async {
    final response = await _api.put(
      ServerRoutes.aiRename(roomId),
      {'title': title},
    );
    return _api.parseRecord<AiRoomModel>(
      response,
      AiRoomModel.fromJson,
    );
  }

  Future<ApiResponse<void>> deleteRoom(String roomId) async {
    final response = await _api.delete(ServerRoutes.aiDeleteRoom(roomId));
    return _api.parseRecord<void>(response);
  }
}
