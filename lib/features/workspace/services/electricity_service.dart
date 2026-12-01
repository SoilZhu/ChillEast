import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/services/app_settings_service.dart';
import 'campus_card_service.dart';

final electricityServiceProvider = Provider((ref) => ElectricityService(ref));

class _SharedPrefsKeyValueStore implements KeyValueStore {
  const _SharedPrefsKeyValueStore();

  @override
  Future<String?> getString(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  @override
  Future<void> setString(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }

  @override
  Future<void> remove(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }
}

class _CampusCardSessionDelegate implements ElectricitySessionDelegate {
  _CampusCardSessionDelegate(this._ref);

  final Ref _ref;

  CampusCardService get _cardService => _ref.read(campusCardServiceProvider);

  @override
  String? get openid => _cardService.openid;

  @override
  String? get idserial => _cardService.cachedInfo?.idserial;

  @override
  Future<String?> ensureAuthenticated({bool force = false}) async {
    if (force ||
        _cardService.openid == null ||
        _cardService.cachedInfo == null) {
      await _cardService.fetchRechargeInfo(isRetry: force);
    }
    return _cardService.openid;
  }
}

void _logToAppLogger(CampusLogLevel level, String message) {
  final logger = AppLogger.instance;
  switch (level) {
    case CampusLogLevel.debug:
      logger.d(message);
    case CampusLogLevel.info:
      logger.i(message);
    case CampusLogLevel.warning:
      logger.w(message);
    case CampusLogLevel.error:
      logger.e(message);
  }
}

class ElectricityService {
  final Ref _ref;

  ElectricityGatewayImpl? _networkGateway;
  ElectricityGatewayImpl? _storageGateway;

  ElectricityService(this._ref);

  ElectricityGatewayImpl _buildGateway(Dio dio) => ElectricityGatewayImpl(
        dio: dio,
        sessionDelegate: _CampusCardSessionDelegate(_ref),
        keyValueStore: const _SharedPrefsKeyValueStore(),
        logger: _logToAppLogger,
        onPersistedStateChanged: () =>
            AppSettingsRegistry.instance.notifyCloudBackupDirty(),
        userAgent: AppConstants.campusCardUA,
      );

  // Lazily resolves DioClient.dio so persistence-only callers and unit tests
  // do not fail when DioClient has not been initialized.
  ElectricityGatewayImpl get _gateway =>
      _networkGateway ??= _buildGateway(_ref.read(dioClientProvider).dio);

  ElectricityGatewayImpl get _slotGateway =>
      _networkGateway ?? (_storageGateway ??= _buildGateway(Dio()));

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
  }) =>
      _gateway.getBalance(
        areaName: areaName,
        buildingName: buildingName,
        roomId: roomId,
        mertype: mertype,
        slot: slot,
      );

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
  Future<void> saveSavedRoom(SavedElectricityRoom room, {int slot = 0}) =>
      _slotGateway.saveSavedRoom(room, slot: slot);

  /// 清除指定槽位保存的宿舍房间和余额
  Future<void> clearSavedRoom({int slot = 0}) =>
      _slotGateway.clearSavedRoom(slot: slot);

  /// 清除所有保存的宿舍房间与余额
  Future<void> clearAllSavedRooms({int maxSlots = 2}) =>
      _slotGateway.clearAllSavedRooms(maxSlots: maxSlots);

  /// 获取指定槽位保存的宿舍电费余额信息
  Future<ElectricityBalanceInfo?> getSavedBalance({int slot = 0}) =>
      _slotGateway.getSavedBalance(slot: slot);

  /// 获取所有槽位保存的宿舍电费余额列表
  Future<List<ElectricityBalanceInfo?>> getSavedBalances({int maxSlots = 2}) =>
      _slotGateway.getSavedBalances(maxSlots: maxSlots);

  /// 保存指定槽位宿舍的电费余额信息
  Future<void> saveSavedBalance(ElectricityBalanceInfo info, {int slot = 0}) =>
      _slotGateway.saveSavedBalance(info, slot: slot);

  /// 清除指定槽位保存的宿舍电费余额
  Future<void> clearSavedBalance({int slot = 0}) =>
      _slotGateway.clearSavedBalance(slot: slot);
}
