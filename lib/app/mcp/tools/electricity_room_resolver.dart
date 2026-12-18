import 'package:chilleast_core/chilleast_core.dart';

import '../../../features/workspace/services/electricity_service.dart';

class ElectricityRoomAmbiguousException implements Exception {
  final List<ElectricityRoom> candidates;
  final String query;
  ElectricityRoomAmbiguousException(this.candidates, this.query);

  @override
  String toString() =>
      '模糊匹配到候选房间: ${candidates.map((c) => c.name).join(", ")}';
}

/// 解析房间，确保 targetRoomId 是服务端需要的 ID (可能为32位Hash)，
/// 并解析出人类可读的友好房间名 (如 "302")
Future<({String roomId, String roomName, String mertype})>
    resolveElectricityRoom({
  required ElectricityService service,
  required String areaName,
  required String buildingName,
  required String inputRoomId,
  String? inputRoomName,
  String fallbackMertype = 'yk',
  SavedElectricityRoom? saved,
}) async {
  String resolvedId = inputRoomId;
  String resolvedName = inputRoomName ?? '';
  String resolvedMertype = fallbackMertype;

  // 如果已有保存的房间且 ID 匹配且有非哈希的友好名称
  if (saved != null &&
      saved.roomId == inputRoomId &&
      saved.roomName.isNotEmpty &&
      !RegExp(r'^[A-Fa-f0-9]{32}$').hasMatch(saved.roomName)) {
    resolvedName = saved.roomName;
  }

  final rooms = await service.getRooms(areaName, buildingName);
  if (rooms.isNotEmpty) {
    // 1. 精确匹配 ID
    var matched = rooms.where((r) => r.id == inputRoomId).firstOrNull;
    // 2. 精确匹配名称
    matched ??= rooms.where((r) => r.name == inputRoomId).firstOrNull;
    if (matched == null && inputRoomName != null && inputRoomName.isNotEmpty) {
      matched = rooms.where((r) => r.name == inputRoomName).firstOrNull;
    }

    // 3. 若无精确匹配，检查是否存在包含该关键词的候选房间
    if (matched == null) {
      final query = (inputRoomName != null && inputRoomName.isNotEmpty)
          ? inputRoomName
          : inputRoomId;
      final candidates = rooms
          .where((r) => r.name.contains(query) || r.id.contains(query))
          .toList();
      if (candidates.isNotEmpty) {
        throw ElectricityRoomAmbiguousException(candidates, query);
      }
    }

    if (matched != null) {
      resolvedId = matched.id;
      resolvedName = matched.name;
      resolvedMertype = matched.mertype;

      // 如果持久化记录中的名称是空或哈希，自动自愈更新
      if (saved != null &&
          saved.roomId == matched.id &&
          (saved.roomName.isEmpty ||
              saved.roomName == saved.roomId ||
              RegExp(r'^[A-Fa-f0-9]{32}$').hasMatch(saved.roomName))) {
        await service.saveSavedRoom(
          SavedElectricityRoom(
            areaName: areaName,
            buildingName: buildingName,
            roomId: matched.id,
            roomName: matched.name,
            mertype: matched.mertype,
          ),
        );
      }
    }
  }

  if (resolvedName.isEmpty ||
      RegExp(r'^[A-Fa-f0-9]{32}$').hasMatch(resolvedName)) {
    resolvedName = (inputRoomName != null && inputRoomName.isNotEmpty)
        ? inputRoomName
        : inputRoomId;
  }

  return (
    roomId: resolvedId,
    roomName: resolvedName,
    mertype: resolvedMertype,
  );
}
