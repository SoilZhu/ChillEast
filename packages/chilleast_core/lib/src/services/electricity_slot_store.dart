import 'dart:convert';

import '../contracts/host_ports.dart';
import '../models/electricity_models.dart';

/// Shared slot-based persistence helper for saved electricity rooms and
/// balances backed by a host [KeyValueStore].
class ElectricitySlotStore {
  ElectricitySlotStore({
    required KeyValueStore keyValueStore,
    CampusLogger? logger,
    void Function()? onPersistedStateChanged,
  })  : _keyValueStore = keyValueStore,
        _logger = logger,
        _onPersistedStateChanged = onPersistedStateChanged;

  final KeyValueStore _keyValueStore;
  final CampusLogger? _logger;
  final void Function()? _onPersistedStateChanged;

  static String roomKeyForSlot(int slot) =>
      slot == 0 ? 'saved_electricity_room' : 'saved_electricity_room_${slot + 1}';

  static String balanceKeyForSlot(int slot) => slot == 0
      ? 'saved_electricity_balance_info'
      : 'saved_electricity_balance_info_${slot + 1}';

  void _log(CampusLogLevel level, String message) {
    _logger?.call(level, message);
  }

  Future<SavedElectricityRoom?> getSavedRoom({int slot = 0}) async {
    try {
      final raw = await _keyValueStore.getString(roomKeyForSlot(slot));
      if (raw != null && raw.isNotEmpty) {
        final data = jsonDecode(raw);
        if (data is Map<String, dynamic>) {
          return SavedElectricityRoom.fromJson(data);
        } else if (data is Map) {
          return SavedElectricityRoom.fromJson(Map<String, dynamic>.from(data));
        }
      }
    } catch (e) {
      _log(
        CampusLogLevel.warning,
        'Failed to get saved electricity room for slot $slot: $e',
      );
    }
    return null;
  }

  Future<List<SavedElectricityRoom?>> getSavedRooms({int maxSlots = 2}) async {
    final results = <SavedElectricityRoom?>[];
    for (var i = 0; i < maxSlots; i++) {
      results.add(await getSavedRoom(slot: i));
    }
    return results;
  }

  Future<void> saveSavedRoom(SavedElectricityRoom room, {int slot = 0}) async {
    try {
      await _keyValueStore.setString(
        roomKeyForSlot(slot),
        jsonEncode(room.toJson()),
      );
      _onPersistedStateChanged?.call();
      _log(
        CampusLogLevel.debug,
        'Saved electricity room (slot $slot): ${room.areaName} - ${room.buildingName} - ${room.roomName}',
      );
    } catch (e) {
      _log(CampusLogLevel.warning, 'Failed to save electricity room: $e');
    }
  }

  Future<void> clearSavedRoom({int slot = 0}) async {
    try {
      await _keyValueStore.remove(roomKeyForSlot(slot));
      await _keyValueStore.remove(balanceKeyForSlot(slot));
      _onPersistedStateChanged?.call();
      _log(
        CampusLogLevel.debug,
        'Cleared saved electricity room and balance for slot $slot',
      );
    } catch (e) {
      _log(
        CampusLogLevel.warning,
        'Failed to clear saved electricity room: $e',
      );
    }
  }

  Future<void> clearAllSavedRooms({int maxSlots = 2}) async {
    for (var i = 0; i < maxSlots; i++) {
      await clearSavedRoom(slot: i);
    }
  }

  Future<ElectricityBalance?> getSavedBalance({int slot = 0}) async {
    try {
      final raw = await _keyValueStore.getString(balanceKeyForSlot(slot));
      if (raw != null && raw.isNotEmpty) {
        final data = jsonDecode(raw);
        if (data is Map<String, dynamic>) {
          return ElectricityBalance.fromJson(data);
        } else if (data is Map) {
          return ElectricityBalance.fromJson(Map<String, dynamic>.from(data));
        }
      }
    } catch (e) {
      _log(
        CampusLogLevel.warning,
        'Failed to get saved electricity balance for slot $slot: $e',
      );
    }
    return null;
  }

  Future<List<ElectricityBalance?>> getSavedBalances({int maxSlots = 2}) async {
    final results = <ElectricityBalance?>[];
    for (var i = 0; i < maxSlots; i++) {
      results.add(await getSavedBalance(slot: i));
    }
    return results;
  }

  Future<void> saveSavedBalance(
    ElectricityBalance info, {
    int slot = 0,
  }) async {
    try {
      await _keyValueStore.setString(
        balanceKeyForSlot(slot),
        jsonEncode(info.toJson()),
      );
      _log(
        CampusLogLevel.debug,
        'Saved electricity balance (slot $slot): ${info.balance}',
      );
    } catch (e) {
      _log(CampusLogLevel.warning, 'Failed to save electricity balance: $e');
    }
  }

  Future<void> clearSavedBalance({int slot = 0}) async {
    try {
      await _keyValueStore.remove(balanceKeyForSlot(slot));
    } catch (e) {
      _log(
        CampusLogLevel.warning,
        'Failed to clear saved electricity balance for slot $slot: $e',
      );
    }
  }

  /// Resolves the target slot and friendly room name after a successful
  /// recharge and saves the room into that slot.
  Future<void> saveRoomAfterRecharge({
    required String areaName,
    required String buildingName,
    required String roomId,
    required String mertype,
    String? roomName,
    String? fallbackRoomName,
    int? slot,
  }) async {
    var effectiveRoomName =
        (roomName != null && roomName.isNotEmpty) ? roomName : '';
    var targetSlot = slot ?? 0;
    if (slot == null) {
      final r0 = await getSavedRoom(slot: 0);
      final r1 = await getSavedRoom(slot: 1);
      if (r1 != null && r1.roomId == roomId) {
        targetSlot = 1;
      } else if (r0 != null && r0.roomId == roomId) {
        targetSlot = 0;
      }
    }
    if (effectiveRoomName.isEmpty) {
      final oldSaved = await getSavedRoom(slot: targetSlot);
      if (oldSaved != null &&
          oldSaved.roomId == roomId &&
          oldSaved.roomName.isNotEmpty &&
          oldSaved.roomName != roomId) {
        effectiveRoomName = oldSaved.roomName;
      } else {
        effectiveRoomName =
            (fallbackRoomName != null && fallbackRoomName.isNotEmpty)
                ? fallbackRoomName
                : roomId;
      }
    }
    await saveSavedRoom(
      SavedElectricityRoom(
        areaName: areaName,
        buildingName: buildingName,
        roomId: roomId,
        roomName: effectiveRoomName,
        mertype: mertype,
      ),
      slot: targetSlot,
    );
  }
}
