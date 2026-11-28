import '../contracts/campus_exception.dart';
import '../contracts/electricity_gateway.dart';
import '../contracts/host_ports.dart';
import '../models/electricity_models.dart';
import 'electricity_slot_store.dart';

/// Deterministic offline [ElectricityGateway] for UI prototyping, local
/// server demos, and integration tests without hitting live campus servers.
class MockElectricityGateway implements ElectricityGateway {
  MockElectricityGateway({
    KeyValueStore? keyValueStore,
    CampusLogger? logger,
  }) : _slots = ElectricitySlotStore(
          keyValueStore: keyValueStore ?? InMemoryKeyValueStore(),
          logger: logger,
        );

  final ElectricitySlotStore _slots;
  final Map<String, double> _balanceOverrides = {};

  static const List<ElectricityArea> _areas = [
    ElectricityArea(id: '金岸公寓空调', name: '金岸公寓空调'),
    ElectricityArea(id: '金岸公寓照明', name: '金岸公寓照明'),
    ElectricityArea(id: '东湖公寓照明', name: '东湖公寓照明'),
    ElectricityArea(id: '芷兰公寓空调', name: '芷兰公寓空调'),
  ];

  static const Map<String, List<ElectricityBuilding>> _buildingsByArea = {
    '金岸公寓空调': [
      ElectricityBuilding(id: '金岸1栋', name: '金岸1栋'),
      ElectricityBuilding(id: '金岸2栋', name: '金岸2栋'),
    ],
    '金岸公寓照明': [
      ElectricityBuilding(id: '金岸1栋', name: '金岸1栋'),
      ElectricityBuilding(id: '金岸2栋', name: '金岸2栋'),
    ],
    '东湖公寓照明': [
      ElectricityBuilding(id: '东湖公寓1栋', name: '东湖公寓1栋'),
      ElectricityBuilding(id: '东湖公寓2栋', name: '东湖公寓2栋'),
    ],
    '芷兰公寓空调': [
      ElectricityBuilding(id: '芷兰1栋', name: '芷兰1栋'),
      ElectricityBuilding(id: '芷兰2栋', name: '芷兰2栋'),
    ],
  };

  static const Map<String, List<ElectricityRoom>> _roomsByBuilding = {
    '金岸1栋': [
      ElectricityRoom(
        id: '81E3C6EE733048798CC518A0FAE33A03',
        name: '302',
        mertype: 'yk',
      ),
      ElectricityRoom(id: '629', name: '629', mertype: 'yk'),
      ElectricityRoom(id: '630', name: '630', mertype: 'rt'),
    ],
    '金岸2栋': [
      ElectricityRoom(id: '201', name: '201', mertype: 'yk'),
      ElectricityRoom(id: '202', name: '202', mertype: 'yk'),
    ],
    '东湖公寓1栋': [
      ElectricityRoom(id: '302', name: '302', mertype: 'yk'),
      ElectricityRoom(id: '405', name: '405', mertype: 'rt'),
    ],
    '东湖公寓2栋': [
      ElectricityRoom(id: '501', name: '501', mertype: 'yk'),
    ],
    '芷兰1栋': [
      ElectricityRoom(id: '101', name: '101', mertype: 'yk'),
    ],
    '芷兰2栋': [
      ElectricityRoom(id: '102', name: '102', mertype: 'yk'),
    ],
  };

  static String _roomKey(
    String areaName,
    String buildingName,
    String roomId,
    String mertype,
  ) =>
      '$areaName|$buildingName|$roomId|$mertype';

  double _initialBalance(String roomId) {
    final hash = roomId.codeUnits.fold<int>(0, (acc, c) => acc + c);
    return 25.0 + (hash % 75) + 0.52;
  }

  String _displayRoomName(String buildingName, String roomId) {
    final rooms = _roomsByBuilding[buildingName];
    if (rooms != null) {
      for (final room in rooms) {
        if (room.id == roomId) {
          return room.name;
        }
      }
    }
    return roomId;
  }

  @override
  Future<List<ElectricityArea>> getAreas() async => List.of(_areas);

  @override
  Future<List<ElectricityBuilding>> getBuildings(String areaName) async =>
      List.of(_buildingsByArea[areaName] ?? const []);

  @override
  Future<List<ElectricityRoom>> getRooms(
    String areaName,
    String buildingName,
  ) async {
    if (_buildingsByArea.containsKey(areaName)) {
      final validBuildings = _buildingsByArea[areaName]!;
      final exists = validBuildings
          .any((b) => b.id == buildingName || b.name == buildingName);
      if (!exists) return const [];
    }
    return List.of(_roomsByBuilding[buildingName] ?? const []);
  }

  @override
  Future<ElectricityBalance> getBalance({
    required String areaName,
    required String buildingName,
    required String roomId,
    required String mertype,
    int? slot,
  }) async {
    final key = _roomKey(areaName, buildingName, roomId, mertype);
    final amount = _balanceOverrides[key] ?? _initialBalance(roomId);
    final displayRoom = _displayRoomName(buildingName, roomId);
    final info = ElectricityBalance(
      balance: amount.toStringAsFixed(2),
      detail: '$areaName-$buildingName-$displayRoom',
      accname:
          'XS-$buildingName-$displayRoom($areaName.$buildingName.$displayRoom)',
      elestatus: 1,
    );
    if (slot != null) {
      await saveSavedBalance(info, slot: slot);
    }
    return info;
  }

  @override
  Future<bool> recharge({
    required String areaName,
    required String buildingName,
    required String roomId,
    String? roomName,
    required String mertype,
    required double amount,
    int? slot,
  }) async {
    if (amount <= 0) {
      throw const CampusException('充值金额必须大于 0');
    }

    final key = _roomKey(areaName, buildingName, roomId, mertype);
    final current = _balanceOverrides[key] ?? _initialBalance(roomId);
    _balanceOverrides[key] = current + amount;

    await _slots.saveRoomAfterRecharge(
      areaName: areaName,
      buildingName: buildingName,
      roomId: roomId,
      mertype: mertype,
      roomName: roomName,
      fallbackRoomName: _displayRoomName(buildingName, roomId),
      slot: slot,
    );
    return true;
  }

  @override
  Future<SavedElectricityRoom?> getSavedRoom({int slot = 0}) =>
      _slots.getSavedRoom(slot: slot);

  @override
  Future<List<SavedElectricityRoom?>> getSavedRooms({int maxSlots = 2}) =>
      _slots.getSavedRooms(maxSlots: maxSlots);

  @override
  Future<void> saveSavedRoom(SavedElectricityRoom room, {int slot = 0}) =>
      _slots.saveSavedRoom(room, slot: slot);

  @override
  Future<void> clearSavedRoom({int slot = 0}) =>
      _slots.clearSavedRoom(slot: slot);

  @override
  Future<void> clearAllSavedRooms({int maxSlots = 2}) =>
      _slots.clearAllSavedRooms(maxSlots: maxSlots);

  @override
  Future<ElectricityBalance?> getSavedBalance({int slot = 0}) =>
      _slots.getSavedBalance(slot: slot);

  @override
  Future<List<ElectricityBalance?>> getSavedBalances({int maxSlots = 2}) =>
      _slots.getSavedBalances(maxSlots: maxSlots);

  @override
  Future<void> saveSavedBalance(ElectricityBalance info, {int slot = 0}) =>
      _slots.saveSavedBalance(info, slot: slot);

  @override
  Future<void> clearSavedBalance({int slot = 0}) =>
      _slots.clearSavedBalance(slot: slot);
}
