import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import '../../../core/exceptions/app_exceptions.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/single_flight_session_coordinator.dart';
import '../../../core/utils/app_logger.dart';
import '../models/library_models.dart';
import 'library_reservation_client.dart';

class LibraryService {
  final _logger = AppLogger.instance;
  static const String deptIdEnc = '4dc85b11270eab26';
  static const String officeBase = 'https://office.chaoxing.com';

  final DioClient _dioClient;
  LibraryService({DioClient? dioClient})
      : _dioClient = dioClient ?? DioClient();

  Dio get _dio => _dioClient.dio;
  late final SingleFlightSessionCoordinator _sessionCoordinator =
      SingleFlightSessionCoordinator(
    establishSession: ({required bool force}) => _performEnsureCookies(),
  );

  late final LibraryReservationClient _reservationClient =
      LibraryReservationClient(
    officeBase: officeBase,
    deptIdEnc: deptIdEnc,
    dioProvider: () => _dio,
    ensureCookies: _ensureCookies,
    parseResponseMap: _parseResponseMap,
  );

  /// 确保访问第三方入口完成座位系统凭证置换（全生命周期按需初始化一次）
  Future<void> _ensureCookies({bool forceInit = false}) {
    return _sessionCoordinator.ensureSession(force: forceInit);
  }

  Future<void> _performEnsureCookies() async {
    try {
      _logger.i('🔑 Initializing seat session via third entrance...');
      await _dio.get(
        '$officeBase/front/third/apps/seat/index?fidEnc=$deptIdEnc',
        options: Options(
          headers: {
            'User-Agent':
                'Mozilla/5.0 (Linux; Android 15; Pixel 9) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/151.0.0.0 Mobile Safari/537.36',
          },
        ),
      );
    } catch (e) {
      _logger.w('⚠️ Third entrance init warning: $e');
    }
  }

  /// 安全解析 Map 结构，兼容 String / dynamic
  Map<String, dynamic> _parseResponseMap(dynamic raw,
      [String defaultError = '获取数据失败']) {
    try {
      return LibraryParser.parseResponseMap(raw, defaultError);
    } on CampusException catch (e) {
      throw AppException(e.message);
    }
  }

  /// 获取图书馆首页数据（当前预约、历史预约、系统规则）
  Future<LibraryIndexData> fetchIndexData() async {
    await _ensureCookies();
    final url =
        '$officeBase/data/apps/seat/index?fidEnc=$deptIdEnc&r=${DateTime.now().millisecondsSinceEpoch}';
    _logger.i('📚 Fetching Library Index data...');

    try {
      final response = await _dio.get(
        url,
        options: Options(
          headers: {
            'Referer':
                '$officeBase/front/third/apps/seat/index?fidEnc=$deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkException('获取图书馆首页数据失败: HTTP ${response.statusCode}');
      }

      final jsonMap = _parseResponseMap(response.data, '获取图书馆数据失败');
      final resData = jsonMap['data'] is Map
          ? (jsonMap['data'] as Map).cast<String, dynamic>()
          : <String, dynamic>{};

      LibrarySeatConfig? config;
      if (resData['seatConfig'] != null && resData['seatConfig'] is Map) {
        config = LibrarySeatConfig.fromJson(
            (resData['seatConfig'] as Map).cast<String, dynamic>());
      }

      final curReservesRaw = resData['curReserves'] as List<dynamic>? ?? [];
      final nearReservesRaw = resData['nearReserves'] as List<dynamic>? ?? [];

      final curReserves = curReservesRaw
          .whereType<Map>()
          .map((e) => LibraryReserveModel.fromJson(e.cast<String, dynamic>()))
          .toList();
      final nearReserves = nearReservesRaw
          .whereType<Map>()
          .map((e) => LibraryReserveModel.fromJson(e.cast<String, dynamic>()))
          .toList();

      return LibraryIndexData(
        config: config,
        curReserves: curReserves,
        nearReserves: nearReserves,
      );
    } catch (e) {
      _logger.e('❌ fetchIndexData error: $e');
      rethrow;
    }
  }

  /// 查询指定日期的阅览室列表
  Future<List<LibraryRoomModel>> fetchRoomList({required String day}) async {
    await _ensureCookies();
    final url =
        '$officeBase/data/apps/seat/room/list?time=&cpage=1&pageSize=100&firstLevelName=&secondLevelName=&thirdLevelName=&day=$day&deptIdEnc=$deptIdEnc';
    _logger.i('📚 Fetching Library Rooms for day=$day...');

    try {
      final response = await _dio.get(
        url,
        options: Options(
          headers: {
            'Referer':
                '$officeBase/front/third/apps/seat/list?deptIdEnc=$deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkException('获取阅览室列表失败: HTTP ${response.statusCode}');
      }

      final jsonMap = _parseResponseMap(response.data, '获取阅览室列表失败');
      final resData = jsonMap['data'] is Map
          ? (jsonMap['data'] as Map).cast<String, dynamic>()
          : <String, dynamic>{};

      final roomListRaw = resData['seatRoomList'] as List<dynamic>? ?? [];
      return roomListRaw
          .whereType<Map>()
          .map((e) => LibraryRoomModel.fromJson(e.cast<String, dynamic>()))
          .toList();
    } catch (e) {
      _logger.e('❌ fetchRoomList error: $e');
      rethrow;
    }
  }

  /// 检查阅览室预约窗口状态
  Future<Map<String, dynamic>> checkReserveWindow({
    required int roomId,
    required String day,
  }) async {
    await _ensureCookies();
    final url =
        '$officeBase/data/apps/seat/room/reserve-window/check?roomId=$roomId&day=$day&deptIdEnc=$deptIdEnc&fidEnc=$deptIdEnc';

    try {
      final response = await _dio.get(
        url,
        options: Options(
          headers: {
            'Referer':
                '$officeBase/front/third/apps/seat/list?deptIdEnc=$deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final jsonMap = _parseResponseMap(response.data, '检查预约窗口失败');
        return jsonMap['data'] is Map
            ? (jsonMap['data'] as Map).cast<String, dynamic>()
            : <String, dynamic>{};
      }
      return {};
    } catch (e) {
      _logger.w('⚠️ checkReserveWindow error: $e');
      return {};
    }
  }

  /// 获取阅览室座位网格坐标与结构
  Future<LibrarySeatGridData> fetchSeatGrid({required int roomId}) async {
    await _ensureCookies();
    final url =
        '$officeBase/data/apps/seat/seatgrid/roomid?roomId=$roomId&fidEnc=$deptIdEnc';
    _logger.i('📚 Fetching Seat Grid for roomId=$roomId...');

    try {
      final response = await _dio.get(
        url,
        options: Options(
          headers: {
            'Referer':
                '$officeBase/front/third/apps/seat/select?deptIdEnc=$deptIdEnc&id=$roomId&fidEnc=$deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkException('获取座位分布图失败: HTTP ${response.statusCode}');
      }

      final jsonMap = _parseResponseMap(response.data, '获取座位分布图失败');
      final gridDataRaw = jsonMap['data'] is Map
          ? (jsonMap['data'] as Map).cast<String, dynamic>()
          : <String, dynamic>{};
      return LibrarySeatGridData.fromJson(gridDataRaw);
    } catch (e) {
      _logger.e('❌ fetchSeatGrid error: $e');
      rethrow;
    }
  }

  /// 查询指定时段已占用的座位号列表
  Future<Set<String>> fetchUsedSeats({
    required int roomId,
    required String startTime,
    required String endTime,
    required String day,
  }) async {
    await _ensureCookies();
    const url = '$officeBase/data/apps/seat/getusedseatnums';
    _logger.i(
        '📚 Fetching used seats for roomId=$roomId, $day $startTime-$endTime...');

    try {
      final response = await _dio.post(
        url,
        data: {
          'roomId': roomId,
          'startTime': startTime,
          'endTime': endTime,
          'day': day,
          'fidEnc': deptIdEnc,
        },
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'Referer':
                '$officeBase/front/third/apps/seat/select?deptIdEnc=$deptIdEnc&id=$roomId&day=$day&backLevel=2&fidEnc=$deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkException('获取占用座位失败: HTTP ${response.statusCode}');
      }

      final jsonMap = _parseResponseMap(response.data, '获取占用座位失败');
      final resData = jsonMap['data'] is Map
          ? (jsonMap['data'] as Map).cast<String, dynamic>()
          : <String, dynamic>{};
      return LibraryParser.parseUsedSeats(resData);
    } catch (e) {
      _logger.e('❌ fetchUsedSeats error: $e');
      return {};
    }
  }

  /// 提交座位预约
  Future<LibraryReserveModel> submitReservation({
    required int roomId,
    required String seatNum,
    required String day,
    required String startTime,
    required String endTime,
  }) =>
      _reservationClient.submitReservation(
        roomId: roomId,
        seatNum: seatNum,
        day: day,
        startTime: startTime,
        endTime: endTime,
      );

  /// 获取分类层级列表（type 0: 一级, type 1: 二级楼层, type 2: 三级阅览室）
  Future<List<String>> fetchLevels({
    required int type,
    String? firstLevelName,
    String? secondLevelName,
  }) =>
      _reservationClient.fetchLevels(
        type: type,
        firstLevelName: firstLevelName,
        secondLevelName: secondLevelName,
      );

  /// 获取快速预约开放时间与当前日期
  Future<Map<String, dynamic>> fetchLiveStartEndTime() =>
      _reservationClient.fetchLiveStartEndTime();

  /// 快速预约：智能匹配座位
  Future<LibraryMatchedSeatModel> matchSeat({
    required String startTime,
    required String endTime,
    String firstLevelName = '',
    String secondLevelName = '',
    String thirdLevelName = '',
  }) =>
      _reservationClient.matchSeat(
        startTime: startTime,
        endTime: endTime,
        firstLevelName: firstLevelName,
        secondLevelName: secondLevelName,
        thirdLevelName: thirdLevelName,
      );

  /// 提交快速预约
  Future<LibraryReserveModel> submitQuickReservation({
    required int roomId,
    required String seatNum,
    required String day,
    required String startTime,
    required String endTime,
  }) =>
      _reservationClient.submitQuickReservation(
        roomId: roomId,
        seatNum: seatNum,
        day: day,
        startTime: startTime,
        endTime: endTime,
      );

  /// 取消预约
  Future<bool> cancelReservation(int reserveId) =>
      _reservationClient.cancelReservation(reserveId);

  /// 签到座位
  Future<bool> signInSeat(LibraryReserveModel reserve) =>
      _reservationClient.signInSeat(reserve);

  /// 退座。与取消预约是两个不同的业务接口。
  Future<bool> signBackSeat(LibraryReserveModel reserve, {String? objectId}) =>
      _reservationClient.signBackSeat(reserve, objectId: objectId);
}
