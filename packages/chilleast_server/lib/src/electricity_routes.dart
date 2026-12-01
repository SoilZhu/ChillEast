import 'package:chilleast_core/chilleast_core.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'middleware.dart';
import 'request_helpers.dart';

final RegExp _roomFloorPattern = RegExp(r'^[A-Za-z]?(\d{1,2})\d{2}(?:\D.*)?$');

/// Registers electricity HTTP endpoints on [router] backed by [gateway].
///
/// Supports both the legacy `/api/v1/electricity/*` paths and the
/// `chilleast-browser`-aligned `/api/campus/electricity/*` paths.
void registerElectricityRoutes(Router router, ElectricityGateway gateway) {
  final handler = _ElectricityRouteHandler(gateway);
  router.get('/api/v1/electricity', handler.handleDefaultBalance);
  router.get('/api/v1/electricity/areas', handler.handleGetAreas);
  router.get('/api/v1/electricity/buildings', handler.handleGetBuildings);
  router.get('/api/v1/electricity/floors', handler.handleGetFloors);
  router.get('/api/v1/electricity/rooms', handler.handleGetRooms);
  router.get('/api/v1/electricity/balance', handler.handleGetBalance);

  // chilleast-browser aligned routes
  router.get('/api/campus/electricity', handler.handleCampusElectricity);
  router.get('/api/campus/electricity/areas', handler.handleGetAreas);
  router.get('/api/campus/electricity/buildings', handler.handleGetBuildings);
  router.get('/api/campus/electricity/floors', handler.handleGetFloors);
  router.get('/api/campus/electricity/rooms', handler.handleGetRooms);
  router.get('/api/campus/electricity/balance', handler.handleGetBalance);
  router.post('/api/campus/electricity/preorder', handler.handlePreOrder);
}

class _ElectricityRouteHandler {
  const _ElectricityRouteHandler(this._gateway);

  final ElectricityGateway _gateway;

  Future<Response> handleGetAreas(Request request) async {
    final areas = await _gateway.getAreas();
    return jsonOkResponse(areas.map((a) => a.toJson()).toList());
  }

  Future<Response> handleGetBuildings(Request request) async {
    final areaId = _requireAnyParam(request, const ['areaName', 'areaId']);
    final buildings = await _gateway.getBuildings(areaId);
    return jsonOkResponse(buildings.map((b) => b.toJson()).toList());
  }

  Future<Response> handleGetFloors(Request request) async {
    final areaId = _requireAnyParam(request, const ['areaName', 'areaId']);
    final buildingId =
        _requireAnyParam(request, const ['buildingName', 'buildingId']);
    final rooms = await _gateway.getRooms(areaId, buildingId);
    final floors = _deriveFloors(rooms);
    return jsonOkResponse(floors.map((f) => f.toJson()).toList());
  }

  Future<Response> handleGetRooms(Request request) async {
    final areaId = _requireAnyParam(request, const ['areaName', 'areaId']);
    final buildingId =
        _requireAnyParam(request, const ['buildingName', 'buildingId']);
    final floorId = _normalizeFloorId(_param(request, 'floorId'));

    final rooms = await _gateway.getRooms(areaId, buildingId);
    final filtered = (floorId == null || floorId == 'all')
        ? rooms
        : rooms.where((room) => _extractFloorId(room) == floorId).toList();
    return jsonOkResponse(filtered.map((r) => r.toJson()).toList());
  }

  Future<Response> handleGetBalance(Request request) async {
    final areaId = _requireAnyParam(request, const ['areaName', 'areaId']);
    final buildingId =
        _requireAnyParam(request, const ['buildingName', 'buildingId']);
    final roomId = _requireAnyParam(request, const ['roomId', 'room']);
    final floorId = _normalizeFloorId(_param(request, 'floorId'));
    final mertype = _param(request, 'mertype');
    final slotIndex = _parseSlotParam(request);

    return _queryAndRespondBalance(
      areaId: areaId,
      buildingId: buildingId,
      floorId: floorId,
      roomId: roomId,
      mertype: mertype,
      slotIndex: slotIndex,
    );
  }

  /// Handles `GET /api/campus/electricity` aligned with `chilleast-browser`.
  ///
  /// When `area`/`areaName`/`areaId`, `building`/`buildingName`/`buildingId`,
  /// or `room`/`roomId` are missing, returns `{isSelection: true, areas: [...]}`.
  Future<Response> handleCampusElectricity(Request request) async {
    final areaName = _anyParam(request, const ['area', 'areaName', 'areaId']);
    final buildingName =
        _anyParam(request, const ['building', 'buildingName', 'buildingId']);
    final roomId = _anyParam(request, const ['roomId', 'room']);
    final roomName = _anyParam(request, const ['room', 'roomName']);
    final mertype = _param(request, 'mertype');
    final slotIndex = _parseSlotParam(request);

    if (areaName == null || buildingName == null || roomId == null) {
      final areas = await _gateway.getAreas();
      return jsonOkResponse(<String, Object?>{
        'isSelection': true,
        'areas': areas.map((a) => a.toJson()).toList(),
      });
    }

    return _queryAndRespondBalance(
      areaId: areaName,
      buildingId: buildingName,
      roomId: roomId,
      roomName: roomName,
      mertype: mertype,
      slotIndex: slotIndex,
    );
  }

  /// Handles `POST /api/campus/electricity/preorder`.
  Future<Response> handlePreOrder(Request request) async {
    final body = await readJsonBody(request);
    final areaName = optionalStringField(body, 'areaName') ??
        optionalStringField(body, 'areaId');
    final buildingName = optionalStringField(body, 'buildingName') ??
        optionalStringField(body, 'buildingId');
    final roomId = optionalStringField(body, 'roomId');
    if (areaName == null || buildingName == null || roomId == null) {
      throw const BadRequestException(
        'Missing required fields: areaName, buildingName, roomId',
        code: 'missing_params',
      );
    }

    final rawAmount = body['amount'];
    if (rawAmount is! int || rawAmount < 1 || rawAmount > 1000) {
      throw const BadRequestException(
        'Recharge amount must be an integer between 1 and 1000',
        code: 'invalid_amount',
      );
    }

    final roomName = optionalStringField(body, 'roomName');
    var mertype = optionalStringField(body, 'mertype');
    if (mertype == null) {
      final rooms = await _gateway.getRooms(areaName, buildingName);
      for (final room in rooms) {
        if (room.id == roomId || room.name == roomId) {
          mertype = room.mertype;
          break;
        }
      }
    }
    mertype ??= 'yk';

    final ok = await _gateway.recharge(
      areaName: areaName,
      buildingName: buildingName,
      roomId: roomId,
      roomName: roomName ?? roomId,
      mertype: mertype,
      amount: rawAmount.toDouble(),
    );

    if (!ok) {
      throw const CampusException(
        'Electricity recharge pre-order failed',
        code: 'preorder_failed',
      );
    }

    return jsonOkResponse(<String, Object?>{
      'success': true,
      'areaName': areaName,
      'buildingName': buildingName,
      'roomId': roomId,
      'amount': rawAmount,
    });
  }

  Future<Response> handleDefaultBalance(Request request) async {
    final areaId = _param(request, 'areaId');
    final buildingId = _param(request, 'buildingId');
    final floorId = _normalizeFloorId(_param(request, 'floorId'));
    final roomId = _param(request, 'roomId');
    final mertype = _param(request, 'mertype');
    final slotIndex = _parseSlotParam(request);

    if (areaId == null && (buildingId != null || roomId != null)) {
      throw const BadRequestException(
        'Query parameter "areaId" is required when "buildingId" or "roomId" is provided',
      );
    }
    if (buildingId == null && roomId != null) {
      throw const BadRequestException(
        'Query parameter "buildingId" is required when "roomId" is provided',
      );
    }

    if (areaId != null) {
      var resolvedBuildingId = buildingId;
      if (resolvedBuildingId == null) {
        final buildings = await _gateway.getBuildings(areaId);
        if (buildings.isEmpty) {
          throw NotFoundException('No buildings found for area: $areaId');
        }
        resolvedBuildingId = buildings.first.id;
      }

      var resolvedRoomId = roomId;
      var resolvedRoomName = roomId;
      var resolvedMertype = mertype;
      if (resolvedRoomId == null) {
        final rooms = await _gateway.getRooms(areaId, resolvedBuildingId);
        final candidates = (floorId == null || floorId == 'all')
            ? rooms
            : rooms.where((r) => _extractFloorId(r) == floorId).toList();
        if (candidates.isEmpty) {
          throw NotFoundException(
            'No rooms found for area "$areaId" and building "$resolvedBuildingId"',
          );
        }
        final picked = candidates.first;
        resolvedRoomId = picked.id;
        resolvedRoomName = picked.name;
        resolvedMertype ??= picked.mertype;
      }

      return _queryAndRespondBalance(
        areaId: areaId,
        buildingId: resolvedBuildingId,
        floorId: floorId,
        roomId: resolvedRoomId,
        roomName: resolvedRoomName,
        mertype: resolvedMertype,
        slotIndex: slotIndex,
      );
    }

    final savedTarget = await _resolveSavedTarget(slotIndex);
    if (savedTarget != null) {
      final balance = await _gateway.getBalance(
        areaName: savedTarget.room.areaName,
        buildingName: savedTarget.room.buildingName,
        roomId: savedTarget.room.roomId,
        mertype: mertype ?? savedTarget.room.mertype,
        slot: savedTarget.slotIndex,
      );
      return jsonOkResponse(<String, Object?>{
        ...balance.toJson(),
        'areaId': savedTarget.room.areaName,
        'buildingId': savedTarget.room.buildingName,
        if (floorId != null) 'floorId': floorId,
        'roomId': savedTarget.room.roomId,
        'roomName': savedTarget.room.roomName,
        'mertype': mertype ?? savedTarget.room.mertype,
        'slot': savedTarget.slotIndex + 1,
      });
    }

    final areas = await _gateway.getAreas();
    if (areas.isEmpty) {
      throw const NotFoundException('No electricity areas available');
    }
    final firstArea = areas.first;

    final buildings = await _gateway.getBuildings(firstArea.id);
    if (buildings.isEmpty) {
      throw NotFoundException(
        'No buildings found for area: ${firstArea.id}',
      );
    }
    final firstBuilding = buildings.first;

    final rooms = await _gateway.getRooms(firstArea.id, firstBuilding.id);
    final candidates = (floorId == null || floorId == 'all')
        ? rooms
        : rooms.where((r) => _extractFloorId(r) == floorId).toList();
    if (candidates.isEmpty) {
      throw NotFoundException(
        'No rooms found for area "${firstArea.id}" and building "${firstBuilding.id}"',
      );
    }
    final firstRoom = candidates.first;

    return _queryAndRespondBalance(
      areaId: firstArea.id,
      buildingId: firstBuilding.id,
      floorId: floorId ?? _extractFloorId(firstRoom),
      roomId: firstRoom.id,
      roomName: firstRoom.name,
      mertype: mertype ?? firstRoom.mertype,
      slotIndex: slotIndex,
    );
  }

  Future<Response> _queryAndRespondBalance({
    required String areaId,
    required String buildingId,
    String? floorId,
    required String roomId,
    String? roomName,
    String? mertype,
    int? slotIndex,
  }) async {
    var resolvedRoomId = roomId;
    var resolvedRoomName = roomName ?? roomId;
    var resolvedMertype = mertype;
    var resolvedFloorId = floorId;

    if (resolvedMertype == null || roomName == null) {
      final rooms = await _gateway.getRooms(areaId, buildingId);
      for (final room in rooms) {
        if (room.id == roomId || room.name == roomId) {
          resolvedRoomId = room.id;
          resolvedRoomName = room.name;
          resolvedMertype ??= room.mertype;
          resolvedFloorId ??= _extractFloorId(room);
          break;
        }
      }
    }
    resolvedMertype ??= 'yk';

    final balance = await _gateway.getBalance(
      areaName: areaId,
      buildingName: buildingId,
      roomId: resolvedRoomId,
      mertype: resolvedMertype,
      slot: slotIndex,
    );

    return jsonOkResponse(<String, Object?>{
      ...balance.toJson(),
      'areaId': areaId,
      'buildingId': buildingId,
      if (resolvedFloorId != null) 'floorId': resolvedFloorId,
      'roomId': resolvedRoomId,
      'roomName': resolvedRoomName,
      'mertype': resolvedMertype,
      if (slotIndex != null) 'slot': slotIndex + 1,
    });
  }

  Future<({SavedElectricityRoom room, int slotIndex})?> _resolveSavedTarget(
    int? requestedSlotIndex,
  ) async {
    if (requestedSlotIndex != null) {
      final saved = await _gateway.getSavedRoom(slot: requestedSlotIndex);
      if (saved != null) {
        return (room: saved, slotIndex: requestedSlotIndex);
      }
      return null;
    }

    for (var i = 0; i < 2; i++) {
      final saved = await _gateway.getSavedRoom(slot: i);
      if (saved != null) {
        return (room: saved, slotIndex: i);
      }
    }
    return null;
  }
}

String? _param(Request request, String name) {
  final value = request.url.queryParameters[name]?.trim();
  if (value == null || value.isEmpty) {
    return null;
  }
  return value;
}

String? _anyParam(Request request, List<String> names) {
  for (final name in names) {
    final value = _param(request, name);
    if (value != null) {
      return value;
    }
  }
  return null;
}

String _requireAnyParam(Request request, List<String> names) {
  final value = _anyParam(request, names);
  if (value == null) {
    throw BadRequestException(
      'Missing required query parameter: ${names.first}',
    );
  }
  return value;
}

int? _parseSlotParam(Request request) {
  final raw = _param(request, 'slot');
  if (raw == null) {
    return null;
  }
  final parsed = int.tryParse(raw);
  if (parsed == null || parsed < 1 || parsed > 2) {
    throw const BadRequestException(
      'Invalid query parameter "slot": expected 1 or 2',
    );
  }
  return parsed - 1;
}

String? _normalizeFloorId(String? rawFloorId) {
  if (rawFloorId == null) {
    return null;
  }
  if (rawFloorId.endsWith('楼') && rawFloorId.length > 1) {
    return rawFloorId.substring(0, rawFloorId.length - 1);
  }
  return rawFloorId;
}

String? _extractFloorId(ElectricityRoom room) {
  final label = room.name.isNotEmpty ? room.name.trim() : room.id.trim();
  final match = _roomFloorPattern.firstMatch(label);
  return match?.group(1);
}

List<ElectricityFloor> _deriveFloors(List<ElectricityRoom> rooms) {
  if (rooms.isEmpty) {
    return const [];
  }

  final seen = <String>{};
  final floorIds = <String>[];
  for (final room in rooms) {
    final floorId = _extractFloorId(room);
    if (floorId != null && seen.add(floorId)) {
      floorIds.add(floorId);
    }
  }

  if (floorIds.isEmpty) {
    return const [ElectricityFloor(id: 'all', name: '全部楼层')];
  }

  floorIds.sort((a, b) {
    final numA = int.tryParse(a);
    final numB = int.tryParse(b);
    if (numA != null && numB != null) {
      return numA.compareTo(numB);
    }
    return a.compareTo(b);
  });

  return floorIds
      .map((id) => ElectricityFloor(id: id, name: '$id楼'))
      .toList(growable: false);
}
