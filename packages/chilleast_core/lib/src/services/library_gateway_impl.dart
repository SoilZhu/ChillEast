import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;
import '../contracts/academic_gateways.dart';
import '../contracts/campus_exception.dart';
import '../contracts/host_ports.dart';
import '../models/library_models.dart';
import '../parsers/library_parser.dart';

/// Pure-Dart implementation of [LibraryGateway] talking to `office.chaoxing.com`.
class LibraryGatewayImpl implements LibraryGateway {
  LibraryGatewayImpl({
    required Dio dio,
    CampusLogger? logger,
    String officeBase = defaultOfficeBase,
    String deptIdEnc = defaultDeptIdEnc,
  })  : _dio = dio,
        _logger = logger,
        _officeBase = officeBase.endsWith('/')
            ? officeBase.substring(0, officeBase.length - 1)
            : officeBase,
        _deptIdEnc = deptIdEnc;

  static const String defaultOfficeBase = 'https://office.chaoxing.com';
  static const String defaultDeptIdEnc = '4dc85b11270eab26';
  static const String _mobileUserAgent =
      'Mozilla/5.0 (Linux; Android 15; Pixel 9) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/151.0.0.0 Mobile Safari/537.36';

  final Dio _dio;
  final CampusLogger? _logger;
  final String _officeBase;
  final String _deptIdEnc;

  bool _sessionSeeded = false;
  Future<void>? _pendingSeedFuture;

  void _log(CampusLogLevel level, String message) {
    _logger?.call(level, message);
  }

  Future<void> ensureSession({bool force = false}) {
    if (_sessionSeeded && !force) return Future.value();
    if (_pendingSeedFuture != null && !force) return _pendingSeedFuture!;

    final future = _performEnsureCookies();
    _pendingSeedFuture = future;
    return future.whenComplete(() {
      _pendingSeedFuture = null;
    });
  }

  Future<void> _performEnsureCookies() async {
    try {
      _log(CampusLogLevel.info, 'Initializing seat session via third entrance');
      await _dio.get<dynamic>(
        '$_officeBase/front/third/apps/seat/index?fidEnc=$_deptIdEnc',
        options: Options(headers: {'User-Agent': _mobileUserAgent}),
      );
      _sessionSeeded = true;
    } catch (e) {
      _log(CampusLogLevel.warning, 'Third entrance init warning: $e');
    }
  }

  Map<String, dynamic> _asStringMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return raw.cast<String, dynamic>();
    return <String, dynamic>{};
  }

  String _extractSubmitEncFromHtml(String html, String errorMsg) {
    final doc = html_parser.parse(html);
    final input = doc.querySelector('input#submit_enc');
    final value = input?.attributes['value'];
    if (value != null && value.isNotEmpty) {
      return value;
    }

    final regexVal = LibraryParser.extractSubmitEncFromHtml(html);
    if (regexVal != null && regexVal.isNotEmpty) {
      return regexVal;
    }
    throw CampusException(errorMsg);
  }

  String _generateEnc(Map<String, dynamic> params, String submitEnc) {
    final raw = LibraryParser.buildReserveSignatureRaw(params, submitEnc);
    return md5.convert(utf8.encode(raw)).toString();
  }

  LibraryReserveModel _parseReserveResult(
    Map<String, dynamic> jsonMap,
    String emptyError,
  ) {
    final resData = _asStringMap(jsonMap['data']);
    final reserveData = resData['seatReserve'] is Map
        ? (resData['seatReserve'] as Map).cast<String, dynamic>()
        : null;

    if (reserveData == null || reserveData.isEmpty) {
      final message = jsonMap['msg']?.toString() ??
          jsonMap['message']?.toString() ??
          emptyError;
      throw CampusException(message);
    }

    final reserve = LibraryReserveModel.fromJson(reserveData);
    if (reserve.id <= 0 && reserve.seatNum.isEmpty) {
      throw CampusException(emptyError);
    }
    return reserve;
  }

  @override
  Future<LibraryIndexData> fetchIndexData() async {
    await ensureSession();
    final url =
        '$_officeBase/data/apps/seat/index?fidEnc=$_deptIdEnc&r=${DateTime.now().millisecondsSinceEpoch}';

    try {
      final response = await _dio.get<dynamic>(
        url,
        options: Options(
          headers: {
            'Referer':
                '$_officeBase/front/third/apps/seat/index?fidEnc=$_deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkFailureException(
          '获取图书馆首页数据失败: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }

      final jsonMap =
          LibraryParser.parseResponseMap(response.data, '获取图书馆数据失败');
      final resData = _asStringMap(jsonMap['data']);

      LibrarySeatConfig? config;
      if (resData['seatConfig'] is Map) {
        config = LibrarySeatConfig.fromJson(
          (resData['seatConfig'] as Map).cast<String, dynamic>(),
        );
      }

      final curReserves = (resData['curReserves'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => LibraryReserveModel.fromJson(e.cast<String, dynamic>()))
          .toList();
      final nearReserves =
          (resData['nearReserves'] as List<dynamic>? ?? const [])
              .whereType<Map>()
              .map(
                (e) => LibraryReserveModel.fromJson(e.cast<String, dynamic>()),
              )
              .toList();

      return LibraryIndexData(
        config: config,
        curReserves: curReserves,
        nearReserves: nearReserves,
      );
    } on DioException catch (e, st) {
      throw NetworkFailureException(
        '获取图书馆首页数据失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }

  @override
  Future<List<LibraryRoomModel>> fetchRoomList({required String day}) async {
    await ensureSession();
    final url =
        '$_officeBase/data/apps/seat/room/list?time=&cpage=1&pageSize=100&firstLevelName=&secondLevelName=&thirdLevelName=&day=$day&deptIdEnc=$_deptIdEnc';

    try {
      final response = await _dio.get<dynamic>(
        url,
        options: Options(
          headers: {
            'Referer':
                '$_officeBase/front/third/apps/seat/list?deptIdEnc=$_deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkFailureException(
          '获取阅览室列表失败: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }

      final jsonMap =
          LibraryParser.parseResponseMap(response.data, '获取阅览室列表失败');
      final resData = _asStringMap(jsonMap['data']);
      final roomListRaw = resData['seatRoomList'] as List<dynamic>? ?? const [];

      return roomListRaw
          .whereType<Map>()
          .map((e) => LibraryRoomModel.fromJson(e.cast<String, dynamic>()))
          .toList();
    } on DioException catch (e, st) {
      throw NetworkFailureException(
        '获取阅览室列表失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }

  @override
  Future<Map<String, dynamic>> checkReserveWindow({
    required int roomId,
    required String day,
  }) async {
    await ensureSession();
    final url =
        '$_officeBase/data/apps/seat/room/reserve-window/check?roomId=$roomId&day=$day&deptIdEnc=$_deptIdEnc&fidEnc=$_deptIdEnc';

    try {
      final response = await _dio.get<dynamic>(
        url,
        options: Options(
          headers: {
            'Referer':
                '$_officeBase/front/third/apps/seat/list?deptIdEnc=$_deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final jsonMap =
            LibraryParser.parseResponseMap(response.data, '检查预约窗口失败');
        return _asStringMap(jsonMap['data']);
      }
      return {};
    } catch (e) {
      _log(CampusLogLevel.warning, 'checkReserveWindow error: $e');
      return {};
    }
  }

  @override
  Future<LibrarySeatGridData> fetchSeatGrid({required int roomId}) async {
    await ensureSession();
    final url =
        '$_officeBase/data/apps/seat/seatgrid/roomid?roomId=$roomId&fidEnc=$_deptIdEnc';

    try {
      final response = await _dio.get<dynamic>(
        url,
        options: Options(
          headers: {
            'Referer':
                '$_officeBase/front/third/apps/seat/select?deptIdEnc=$_deptIdEnc&id=$roomId&fidEnc=$_deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkFailureException(
          '获取座位分布图失败: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }

      final jsonMap =
          LibraryParser.parseResponseMap(response.data, '获取座位分布图失败');
      return LibrarySeatGridData.fromJson(_asStringMap(jsonMap['data']));
    } on DioException catch (e, st) {
      throw NetworkFailureException(
        '获取座位分布图失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }

  @override
  Future<Set<String>> fetchUsedSeats({
    required int roomId,
    required String startTime,
    required String endTime,
    required String day,
  }) async {
    await ensureSession();
    final url = '$_officeBase/data/apps/seat/getusedseatnums';

    try {
      final response = await _dio.post<dynamic>(
        url,
        data: {
          'roomId': roomId,
          'startTime': startTime,
          'endTime': endTime,
          'day': day,
          'fidEnc': _deptIdEnc,
        },
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'Referer':
                '$_officeBase/front/third/apps/seat/select?deptIdEnc=$_deptIdEnc&id=$roomId&day=$day&backLevel=2&fidEnc=$_deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkFailureException(
          '获取占用座位失败: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }

      final jsonMap =
          LibraryParser.parseResponseMap(response.data, '获取占用座位失败');
      return LibraryParser.parseUsedSeats(_asStringMap(jsonMap['data']));
    } catch (e) {
      _log(CampusLogLevel.warning, 'fetchUsedSeats error: $e');
      return {};
    }
  }

  Future<String> _fetchSubmitEnc({
    required int roomId,
    required String day,
  }) async {
    final pageUrl =
        '$_officeBase/front/third/apps/seat/select?deptIdEnc=$_deptIdEnc&id=$roomId&day=$day&backLevel=2&fidEnc=$_deptIdEnc';
    final response = await _dio.get<dynamic>(
      pageUrl,
      options: Options(
        headers: {'User-Agent': _mobileUserAgent},
        responseType: ResponseType.plain,
      ),
    );
    return _extractSubmitEncFromHtml(
      response.data?.toString() ?? '',
      '无法从页面提取预约签名凭证',
    );
  }

  Future<String> _fetchLiveSubmitEnc() async {
    final pageUrl =
        '$_officeBase/front/third/apps/seat/live/select?deptIdEnc=$_deptIdEnc';
    final response = await _dio.get<dynamic>(
      pageUrl,
      options: Options(
        headers: {'User-Agent': _mobileUserAgent},
        responseType: ResponseType.plain,
      ),
    );
    return _extractSubmitEncFromHtml(
      response.data?.toString() ?? '',
      '无法从快速预约页面提取签名凭证',
    );
  }

  @override
  Future<LibraryReserveModel> submitReservation({
    required int roomId,
    required String seatNum,
    required String day,
    required String startTime,
    required String endTime,
  }) async {
    await ensureSession();
    try {
      final submitEnc = await _fetchSubmitEnc(roomId: roomId, day: day);
      final paramObj = <String, dynamic>{
        'deptIdEnc': _deptIdEnc,
        'roomId': roomId,
        'day': day,
        'startTime': startTime,
        'endTime': endTime,
        'seatNum': seatNum,
        'captcha': '',
        'wyToken': '',
      };
      final enc = _generateEnc(paramObj, submitEnc);

      final response = await _dio.post<dynamic>(
        '$_officeBase/data/apps/seat/submit',
        data: {...paramObj, 'enc': enc},
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'Referer':
                '$_officeBase/front/third/apps/seat/select?deptIdEnc=$_deptIdEnc&id=$roomId&day=$day&backLevel=2&fidEnc=$_deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkFailureException(
          '预约请求失败: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }

      final jsonMap =
          LibraryParser.parseResponseMap(response.data, '预约失败，请稍后重试');
      return _parseReserveResult(jsonMap, '预约失败，服务器未返回有效预约结果');
    } on DioException catch (e, st) {
      throw NetworkFailureException(
        '预约请求失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }

  @override
  Future<List<String>> fetchLevels({
    required int type,
    String? firstLevelName,
    String? secondLevelName,
  }) async {
    await ensureSession();
    final data = <String, dynamic>{
      'deptIdEnc': _deptIdEnc,
      'type': type,
    };
    if (firstLevelName != null && firstLevelName.isNotEmpty) {
      data['firstLevelName'] = firstLevelName;
    }
    if (secondLevelName != null && secondLevelName.isNotEmpty) {
      data['secondLevelName'] = secondLevelName;
    }

    try {
      final response = await _dio.post<dynamic>(
        '$_officeBase/data/apps/seat/levels',
        data: data,
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'Origin': _officeBase,
            'Referer':
                '$_officeBase/front/third/apps/seat/live/select?deptIdEnc=$_deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkFailureException(
          '获取分类信息失败: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }

      final jsonMap = LibraryParser.parseResponseMap(response.data, '获取分类信息失败');
      return LibraryParser.parseLevelNames(_asStringMap(jsonMap['data']), type);
    } on DioException catch (e, st) {
      throw NetworkFailureException(
        '获取分类信息失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }

  @override
  Future<Map<String, dynamic>> fetchLiveStartEndTime() async {
    await ensureSession();
    try {
      final response = await _dio.post<dynamic>(
        '$_officeBase/data/apps/seat/getstartendtime',
        data: {'deptIdEnc': _deptIdEnc},
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'Origin': _officeBase,
            'Referer':
                '$_officeBase/front/third/apps/seat/live/select?deptIdEnc=$_deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final jsonMap =
            LibraryParser.parseResponseMap(response.data, '获取营业时间失败');
        return _asStringMap(jsonMap['data']);
      }
      return {};
    } catch (e) {
      _log(CampusLogLevel.warning, 'fetchLiveStartEndTime error: $e');
      return {};
    }
  }

  @override
  Future<LibraryMatchedSeatModel> matchSeat({
    required String startTime,
    required String endTime,
    String firstLevelName = '',
    String secondLevelName = '',
    String thirdLevelName = '',
  }) async {
    await ensureSession();
    try {
      final response = await _dio.post<dynamic>(
        '$_officeBase/data/apps/seat/getseatinfo',
        data: {
          'deptIdEnc': _deptIdEnc,
          'startTime': startTime,
          'endTime': endTime,
          'firstLevelName': firstLevelName,
          'secondLevelName': secondLevelName,
          'thirdLevelName': thirdLevelName,
        },
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'Origin': _officeBase,
            'Referer':
                '$_officeBase/front/third/apps/seat/live/select?deptIdEnc=$_deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkFailureException(
          '匹配座位失败: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }

      final jsonMap =
          LibraryParser.parseResponseMap(response.data, '暂无符合条件的空闲座位');
      final resData = _asStringMap(jsonMap['data']);
      final matchReserveRaw = resData['matchReserve'] is Map
          ? (resData['matchReserve'] as Map).cast<String, dynamic>()
          : null;

      if (matchReserveRaw == null) {
        throw const CampusException('暂无符合条件的空闲座位，请调整筛选条件后重试');
      }

      return LibraryMatchedSeatModel.fromJson(matchReserveRaw);
    } on DioException catch (e, st) {
      throw NetworkFailureException(
        '匹配座位失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }

  @override
  Future<LibraryReserveModel> submitQuickReservation({
    required int roomId,
    required String seatNum,
    required String day,
    required String startTime,
    required String endTime,
  }) async {
    await ensureSession();
    try {
      final submitEnc = await _fetchLiveSubmitEnc();
      final paramObj = <String, dynamic>{
        'roomId': roomId,
        'startTime': startTime,
        'endTime': endTime,
        'day': day,
        'captcha': '',
        'seatNum': seatNum,
        'wyToken': '',
      };
      final enc = _generateEnc(paramObj, submitEnc);

      final response = await _dio.post<dynamic>(
        '$_officeBase/data/apps/seat/submit',
        data: {...paramObj, 'enc': enc},
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'Origin': _officeBase,
            'Referer':
                '$_officeBase/front/third/apps/seat/live/select?deptIdEnc=$_deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkFailureException(
          '快速预约请求失败: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }

      final jsonMap =
          LibraryParser.parseResponseMap(response.data, '快速预约失败，请稍后重试');
      return _parseReserveResult(jsonMap, '快速预约失败，服务器未返回有效预约结果');
    } on DioException catch (e, st) {
      throw NetworkFailureException(
        '快速预约请求失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }

  @override
  Future<bool> cancelReservation(int reserveId) async {
    await ensureSession();
    try {
      final response = await _dio.get<dynamic>(
        '$_officeBase/data/apps/seat/cancel?id=$reserveId',
        options: Options(
          headers: {
            'Referer':
                '$_officeBase/front/third/apps/seat/index?fidEnc=$_deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final jsonMap =
            LibraryParser.parseResponseMap(response.data, '取消预约失败');
        return jsonMap['success'] == true;
      }
      return false;
    } on DioException catch (e, st) {
      throw NetworkFailureException(
        '取消预约失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }

  @override
  Future<bool> signInSeat(LibraryReserveModel reserve) async {
    if (reserve.id <= 0 ||
        reserve.roomId <= 0 ||
        reserve.seatNum.trim().isEmpty) {
      throw const CampusException('当前预约信息不完整，无法签到');
    }
    if (reserve.reserveStatus == ReserveStatus.inUse) {
      throw const CampusException('当前预约已经签到');
    }
    if (reserve.reserveStatus != ReserveStatus.reserved &&
        reserve.reserveStatus != ReserveStatus.flexibleSign) {
      throw CampusException('当前预约状态不支持签到: ${reserve.reserveStatus.label}');
    }

    await ensureSession();
    final pageUrl = LibraryParser.buildSeatCodePageUrl(
      officeBase: _officeBase,
      roomId: reserve.roomId,
      seatNum: reserve.seatNum,
      reserveId: reserve.id,
    );

    try {
      final response = await _dio.get<dynamic>(
        '$_officeBase/data/apps/seat/sign',
        queryParameters: {'id': reserve.id},
        options: Options(
          headers: {
            'Accept': 'application/json, text/javascript, */*; q=0.01',
            'Origin': _officeBase,
            'Referer': pageUrl,
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkFailureException(
          '签到请求失败: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }

      LibraryParser.parseResponseMap(response.data, '签到失败，请稍后重试');
      return true;
    } on DioException catch (e, st) {
      throw NetworkFailureException(
        '签到请求失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }

  @override
  Future<bool> signBackSeat(
    LibraryReserveModel reserve, {
    String? objectId,
  }) async {
    if (reserve.id <= 0) {
      throw const CampusException('预约信息不完整，无法退座');
    }

    await ensureSession();
    try {
      final params = <String, dynamic>{'id': reserve.id};
      if (objectId != null && objectId.isNotEmpty) {
        params['objectId'] = objectId;
      }

      final response = await _dio.get<dynamic>(
        '$_officeBase/data/apps/seat/signback',
        queryParameters: params,
        options: Options(
          headers: {
            'Accept': 'application/json, text/javascript, */*; q=0.01',
            'Origin': _officeBase,
            'Referer':
                '$_officeBase/front/third/apps/seat/index?fidEnc=$_deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkFailureException(
          '退座请求失败: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }

      LibraryParser.parseResponseMap(response.data, '退座失败，请稍后重试');
      return true;
    } on DioException catch (e, st) {
      throw NetworkFailureException(
        '退座请求失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }
}
