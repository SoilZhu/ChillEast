import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/adapters/host_ports_adapters.dart';
import '../../../../core/contracts/backup_contracts.dart';

final electricityServiceProvider = Provider((ref) => ElectricityService(
      ref,
      gateway: ref.watch(campusApiProvider).electricity,
    ));

class ElectricityService {
  // ignore: unused_field
  final Ref _ref;
  final ElectricityGateway? _networkGateway;

  ElectricityService(this._ref, {ElectricityGateway? gateway})
      : _networkGateway = gateway;

  ElectricityGateway get _gateway =>
      _networkGateway ??
      (throw StateError(
        'ElectricityService requires an injected ElectricityGateway',
      ));

  ElectricityGateway get _slotGateway => _gateway;

  /// 获取校区列表
  Future<List<ElectricityArea>> getAreas() => _gateway.getAreas();

  /// 获取楼栋列表
  Future<List<ElectricityBuilding>> getBuildings(String areaName) =>
      _gateway.getBuildings(areaName);

  /// 获取房间列表
  Future<List<ElectricityRoom>> getRooms(
    String areaName,
    String buildingName,
  ) =>
      _gateway.getRooms(areaName, buildingName);

  /// 获取电费余额
  Future<ElectricityBalanceInfo> getBalance({
    required String areaName,
    required String buildingName,
    required String roomId,
    required String mertype,
    int? slot,
  }) async {
    final result = await _gateway.getBalance(
      areaName: areaName,
      buildingName: buildingName,
      roomId: roomId,
      mertype: mertype,
      slot: slot,
    );
    _ref.read(backupDirtyNotifierProvider).markDirty();
    return result;
  }

  /// 执行充值 (校园卡支付)
  Future<bool> recharge({
    required String areaName,
    required String buildingName,
    required String roomId,
    String? roomName,
    required String mertype,
    required double amount,
    int? slot,
  }) =>
      _gateway.recharge(
        areaName: areaName,
        buildingName: buildingName,
        roomId: roomId,
        roomName: roomName,
        mertype: mertype,
        amount: amount,
        slot: slot,
      );

  /// 获取指定槽位上次保存/选择的宿舍房间（slot 默认为 0）
  Future<SavedElectricityRoom?> getSavedRoom({int slot = 0}) =>
      _slotGateway.getSavedRoom(slot: slot);

  /// 获取所有已保存的宿舍房间列表（默认最多 2 个卡片槽位）
  Future<List<SavedElectricityRoom?>> getSavedRooms({int maxSlots = 2}) =>
      _slotGateway.getSavedRooms(maxSlots: maxSlots);

  /// 保存当前选择的宿舍房间到指定槽位
  Future<void> saveSavedRoom(SavedElectricityRoom room, {int slot = 0}) async {
    await _slotGateway.saveSavedRoom(room, slot: slot);
    _ref.read(backupDirtyNotifierProvider).markDirty();
  }

  /// 清除指定槽位保存的宿舍房间和余额
  Future<void> clearSavedRoom({int slot = 0}) async {
    await _slotGateway.clearSavedRoom(slot: slot);
    _ref.read(backupDirtyNotifierProvider).markDirty();
  }

  /// 清除所有保存的宿舍房间与余额
  Future<void> clearAllSavedRooms({int maxSlots = 2}) async {
    await _slotGateway.clearAllSavedRooms(maxSlots: maxSlots);
    _ref.read(backupDirtyNotifierProvider).markDirty();
  }

  /// 获取指定槽位保存的宿舍电费余额信息
  Future<ElectricityBalanceInfo?> getSavedBalance({int slot = 0}) =>
      _slotGateway.getSavedBalance(slot: slot);

  /// 获取所有槽位保存的宿舍电费余额列表
  Future<List<ElectricityBalanceInfo?>> getSavedBalances({int maxSlots = 2}) =>
      _slotGateway.getSavedBalances(maxSlots: maxSlots);

  /// 保存指定槽位宿舍的电费余额信息
  Future<void> saveSavedBalance(ElectricityBalanceInfo info, {int slot = 0}) async {
    await _slotGateway.saveSavedBalance(info, slot: slot);
    _ref.read(backupDirtyNotifierProvider).markDirty();
  }

  /// 清除指定槽位保存的宿舍电费余额
  Future<void> clearSavedBalance({int slot = 0}) async {
    await _slotGateway.clearSavedBalance(slot: slot);
    _ref.read(backupDirtyNotifierProvider).markDirty();
  }
}
