import 'package:dio/dio.dart';

import '../contracts/campus_exception.dart';
import '../contracts/electricity_gateway.dart';
import '../contracts/host_ports.dart';
import '../crypto/dkyw_crypto.dart';
import '../models/electricity_models.dart';
import 'electricity_slot_store.dart';

/// Pure-Dart implementation of [ElectricityGateway] talking directly to
/// `fin-serv.hunau.edu.cn` with [DkywCrypto] dynamic AES encryption.
class ElectricityGatewayImpl implements ElectricityGateway {
  ElectricityGatewayImpl({
    required Dio dio,
    required ElectricitySessionDelegate sessionDelegate,
    required KeyValueStore keyValueStore,
    CampusLogger? logger,
    void Function()? onPersistedStateChanged,
    String baseUrl = defaultBaseUrl,
    String factoryCode = defaultFactoryCode,
    String userAgent = defaultUserAgent,
  })  : _dio = dio,
        _sessionDelegate = sessionDelegate,
        _slots = ElectricitySlotStore(
          keyValueStore: keyValueStore,
          logger: logger,
          onPersistedStateChanged: onPersistedStateChanged,
        ),
        _logger = logger,
        _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _factoryCode = factoryCode,
        _userAgent = userAgent;

  static const String defaultBaseUrl = 'https://fin-serv.hunau.edu.cn';
  static const String defaultFactoryCode = 'E013';
  static const String defaultUserAgent =
      'Mozilla/5.0 (Linux; Android 16; MEIZU 20 Build/BQ2A.251110.001-BP2A.250605.031.A3; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/147.0.7727.55 Mobile Safari/537.36 (device:MEIZU 20) Language/zh_CN com.chaoxing.mobile.hunannongyedaxue/ChaoXingStudy_1000257_5.3_android_phone_53_234 (Kalimdor)';

  static const _sessionExpiredMarkers = [
    'openid无效',
    '页面丢失',
    '未登录',
    '会话过期',
    '资源受限',
  ];

  final Dio _dio;
  final ElectricitySessionDelegate _sessionDelegate;
  final ElectricitySlotStore _slots;
  final CampusLogger? _logger;
  final String _baseUrl;
  final String _factoryCode;
  final String _userAgent;

  Future<String?>? _pendingAuthFuture;

  void _log(CampusLogLevel level, String message) {
    _logger?.call(level, message);
  }

  /// Ensures `openid` is available and primes the upstream `openElePay`
  /// session cookie. Deduplicates concurrent non-forced calls.
  Future<String?> _ensureAuthenticated({bool force = false}) async {
    if (_pendingAuthFuture != null && !force) {
      return _pendingAuthFuture!;
    }
    final future = _ensureAuthenticatedInternal(force: force);
    _pendingAuthFuture = future;
    try {
      return await future;
    } finally {
      _pendingAuthFuture = null;
    }
  }

  Future<String?> _ensureAuthenticatedInternal({bool force = false}) async {
    final openid = await _sessionDelegate.ensureAuthenticated(force: force);
    if (openid == null || openid.isEmpty) {
      return null;
    }

    try {
      await _dio.get<dynamic>(
        '$_baseUrl/elepay/openElePay',
        queryParameters: {
          'openid': openid,
          'displayflag': '1',
          'id': '30',
        },
        options: Options(
          headers: {'User-Agent': _userAgent},
        ),
      );
    } catch (e) {
      _log(CampusLogLevel.warning, 'openElePay initial call failed: $e');
    }

    return openid;
  }

  Future<String> _requireOpenId() async {
    if (_sessionDelegate.openid == null || _sessionDelegate.openid!.isEmpty) {
      await _ensureAuthenticated();
    }
    final openid = _sessionDelegate.openid;
    if (openid == null || openid.isEmpty) {
      throw const AuthorizationException('未授权：缺少有效的 openid');
    }
    return openid;
  }

  Future<dynamic> _post(
    String path,
    Map<String, dynamic> payload, {
    bool isRetry = false,
  }) async {
    final openid = await _requireOpenId();
    final encryptedDatajson = DkywCrypto.encryptPayload(payload);
    final url = '$_baseUrl$path';

    final Response<dynamic> response;
    try {
      response = await _dio.post<dynamic>(
        url,
        queryParameters: {
          'openid': openid,
          'connect_redirect': '1',
        },
        data: {'datajson': encryptedDatajson},
        options: Options(
          headers: {
            'User-Agent': _userAgent,
            'X-Requested-With': 'XMLHttpRequest',
            'Content-Type': 'application/json',
            'Accept': 'application/json, text/javascript, */*; q=0.01',
          },
        ),
      );
    } on DioException catch (e, st) {
      throw NetworkFailureException(
        '网络请求失败 ($path): ${e.message ?? e.type.name}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }

    final resData = DkywCrypto.decryptServerResponse(response.data);
    _log(CampusLogLevel.debug, '_post ($url) decrypted: $resData');

    if (resData is Map) {
      final msg = (resData['message'] ?? resData['msg'] ?? '').toString();
      final isExpired = _sessionExpiredMarkers.any(msg.contains);
      if (isExpired) {
        if (!isRetry) {
          _log(
            CampusLogLevel.warning,
            'Token/OpenID expired in _post, re-authenticating...',
          );
          await _ensureAuthenticated(force: true);
          return _post(path, payload, isRetry: true);
        }
        throw SessionExpiredException(msg.isEmpty ? '会话已过期' : msg);
      }
    }

    return resData;
  }

  List<dynamic> _extractList(
    dynamic data, {
    required List<String> nestedKeys,
    required String operation,
  }) {
    if (data == null) return const [];
    if (data is List) return data;
    if (data is Map) {
      if (data['success'] == false) {
        final msg = (data['message'] ?? data['msg'] ?? '$operation 失败').toString();
        throw CampusException(msg);
      }
      final resultData = data['resultData'];
      if (resultData is Map) {
        for (final key in nestedKeys) {
          final nested = resultData[key];
          if (nested is List) return nested;
        }
      } else if (resultData is List) {
        return resultData;
      }
      final dataList = data['data'];
      if (dataList is List) {
        return dataList;
      }
      if (data['success'] == true && resultData == null) {
        return const [];
      }
    }
    throw UpstreamChangedException(
      'Unexpected response format for $operation: $data',
    );
  }

  @override
  Future<List<ElectricityArea>> getAreas() async {
    final openid = await _ensureAuthenticated();
    if (openid == null || openid.isEmpty) {
      throw const AuthorizationException('授权失败：无法获取 openid');
    }

    try {
      final data = await _post(
        '/channel/getXiaoQuList',
        {'factorycode': _factoryCode},
      );
      final list = _extractList(
        data,
        nestedKeys: const ['schoolList', 'schoollist'],
        operation: 'getAreas',
      );
      return list
          .map((e) => ElectricityArea.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      _log(CampusLogLevel.error, 'getAreas failed: $e');
      rethrow;
    }
  }

  @override
  Future<List<ElectricityBuilding>> getBuildings(String areaName) async {
    await _requireOpenId();

    try {
      final data = await _post(
        '/channel/queryBuildingList',
        {
          'factorycode': _factoryCode,
          'schoolid': areaName,
        },
      );
      final list = _extractList(
        data,
        nestedKeys: const ['buildingList', 'buildinglist'],
        operation: 'getBuildings',
      );
      return list
          .map((e) => ElectricityBuilding.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      _log(CampusLogLevel.error, 'getBuildings failed: $e');
      rethrow;
    }
  }

  @override
  Future<List<ElectricityRoom>> getRooms(
    String areaName,
    String buildingName,
  ) async {
    await _requireOpenId();

    try {
      final data = await _post(
        '/channel/queryRoomList',
        {
          'factorycode': _factoryCode,
          'schoolid': areaName,
          'buildingid': buildingName,
        },
      );
      final list = _extractList(
        data,
        nestedKeys: const ['roomList', 'roomlist'],
        operation: 'getRooms',
      );
      return list
          .map((e) => ElectricityRoom.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      _log(CampusLogLevel.error, 'getRooms failed: $e');
      rethrow;
    }
  }

  @override
  Future<ElectricityBalance> getBalance({
    required String areaName,
    required String buildingName,
    required String roomId,
    required String mertype,
    int? slot,
  }) async {
    await _requireOpenId();

    try {
      final data = await _post(
        '/channel/queryEleAccDetail',
        {
          'schoolid': areaName,
          'buildingid': buildingName,
          'roomid': roomId,
          'mertype': mertype,
          'factorycode': _factoryCode,
        },
      );

      if (data == null) {
        throw const UpstreamChangedException('无法获取余额数据');
      }

      if (data is Map && data['success'] == false) {
        final msg = (data['message'] ?? data['msg'] ?? '获取电费余额失败').toString();
        throw CampusException(msg);
      }

      final Map<String, dynamic> result;
      if (data is Map && data.containsKey('resultData') && data['resultData'] is Map) {
        result = Map<String, dynamic>.from(data['resultData'] as Map);
      } else if (data is Map<String, dynamic>) {
        result = data;
      } else if (data is Map) {
        result = Map<String, dynamic>.from(data);
      } else {
        throw UpstreamChangedException(
          'Unexpected response format for getBalance: $data',
        );
      }

      final balanceInfo = ElectricityBalance.fromJson(result);
      if (slot != null) {
        await saveSavedBalance(balanceInfo, slot: slot);
      }
      return balanceInfo;
    } catch (e) {
      _log(CampusLogLevel.error, 'getBalance failed: $e');
      rethrow;
    }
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
    if (_sessionDelegate.openid == null ||
        _sessionDelegate.openid!.isEmpty ||
        _sessionDelegate.idserial == null ||
        _sessionDelegate.idserial!.isEmpty) {
      await _ensureAuthenticated();
    }

    final openid = _sessionDelegate.openid;
    final idserial = _sessionDelegate.idserial;
    if (openid == null ||
        openid.isEmpty ||
        idserial == null ||
        idserial.isEmpty) {
      throw const AuthorizationException('未授权或卡信息缺失');
    }

    try {
      // 1. 绑定/记录最后使用的房间 (根据 HAR 结构)
      await _post(
        '/myaccount/userlastbind',
        {
          'payinfo': {'elepayWay': '2'},
          'eleinfo': {
            'schoolid': areaName,
            'buildingid': buildingName,
            'roomid': roomId,
            'factorycode': _factoryCode,
          },
          'idserial': idserial,
        },
      );

      // 2. 发起预交易 (根据 HAR 结构)
      final data = await _post(
        '/elepay/createPreThirdTrade',
        {
          'payamt': amount.toStringAsFixed(0),
          'openid': openid,
          'idserial': idserial,
          'factorycode': _factoryCode,
          'buildingid': buildingName,
          'roomid': roomId,
          'schoolid': areaName,
          'payWay': '2',
          'mertype': mertype,
        },
      );

      _log(CampusLogLevel.info, 'createPreThirdTrade decrypted response: $data');
      if (data is Map) {
        final success = data['success'] == true ||
            data['success'] == 'true' ||
            data['code'] == '0' ||
            data['code'] == 0 ||
            (data.containsKey('resultData') && data['resultData'] != null);
        _log(CampusLogLevel.info, 'recharge evaluated success: $success');

        if (success) {
          await _slots.saveRoomAfterRecharge(
            areaName: areaName,
            buildingName: buildingName,
            roomId: roomId,
            mertype: mertype,
            roomName: roomName,
            slot: slot,
          );
        } else {
          final msg = data['message'] ?? data['msg'];
          if (msg != null && msg.toString().isNotEmpty) {
            _log(CampusLogLevel.warning, 'recharge returned failure: $msg');
            throw CampusException(msg.toString());
          }
        }
        return success;
      }
      return false;
    } catch (e) {
      _log(CampusLogLevel.error, 'recharge failed: $e');
      rethrow;
    }
  }

  static String roomKeyForSlot(int slot) =>
      ElectricitySlotStore.roomKeyForSlot(slot);

  static String balanceKeyForSlot(int slot) =>
      ElectricitySlotStore.balanceKeyForSlot(slot);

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
