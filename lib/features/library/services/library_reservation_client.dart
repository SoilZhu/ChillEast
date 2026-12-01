import 'dart:convert';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;
import '../../../core/exceptions/app_exceptions.dart';
import '../../../core/utils/app_logger.dart';
import '../models/library_models.dart';

/// 图书馆座位预约、快速匹配、签到与退座子客户端
class LibraryReservationClient {
  final _logger = AppLogger.instance;
  final String officeBase;
  final String deptIdEnc;
  final Dio Function() _dioProvider;
  final Future<void> Function({bool forceInit}) _ensureCookies;
  final Map<String, dynamic> Function(dynamic raw, [String defaultError])
      _parseResponseMap;

  LibraryReservationClient({
    required this.officeBase,
    required this.deptIdEnc,
    required Dio Function() dioProvider,
    required Future<void> Function({bool forceInit}) ensureCookies,
    required Map<String, dynamic> Function(dynamic raw, [String defaultError])
        parseResponseMap,
  })  : _dioProvider = dioProvider,
        _ensureCookies = ensureCookies,
        _parseResponseMap = parseResponseMap;

  Dio get _dio => _dioProvider();

  static const _mobileUserAgent =
      'Mozilla/5.0 (Linux; Android 15; Pixel 9) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/151.0.0.0 Mobile Safari/537.36';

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
    throw AppException(errorMsg);
  }

  /// 提取页面 submit_enc 签名密钥
  Future<String> _fetchSubmitEnc({
    required int roomId,
    required String day,
  }) async {
    final pageUrl =
        '$officeBase/front/third/apps/seat/select?deptIdEnc=$deptIdEnc&id=$roomId&day=$day&backLevel=2&fidEnc=$deptIdEnc';
    _logger.d('🔍 Extracting submit_enc from $pageUrl...');
    try {
      final response = await _dio.get(
        pageUrl,
        options: Options(headers: {'User-Agent': _mobileUserAgent}),
      );
      final encVal = _extractSubmitEncFromHtml(
        response.data.toString(),
        '无法从页面提取预约签名凭证',
      );
      _logger.d('✅ Extracted submit_enc: $encVal');
      return encVal;
    } catch (e) {
      _logger.e('❌ _fetchSubmitEnc error: $e');
      rethrow;
    }
  }

  /// 提取快速预约页面的 submit_enc 签名密钥
  Future<String> _fetchLiveSubmitEnc() async {
    final pageUrl =
        '$officeBase/front/third/apps/seat/live/select?deptIdEnc=$deptIdEnc';
    _logger.d('🔍 Extracting live submit_enc from $pageUrl...');
    try {
      final response = await _dio.get(
        pageUrl,
        options: Options(headers: {'User-Agent': _mobileUserAgent}),
      );
      final encVal = _extractSubmitEncFromHtml(
        response.data.toString(),
        '无法从快速预约页面提取签名凭证',
      );
      _logger.d('✅ Extracted live submit_enc: $encVal');
      return encVal;
    } catch (e) {
      _logger.e('❌ _fetchLiveSubmitEnc error: $e');
      rethrow;
    }
  }

  /// 计算提交参数签名 (基于超星 submitVerify.min.js 逆向)
  String _generateEnc(Map<String, dynamic> params, String submitEnc) {
    final raw = LibraryParser.buildReserveSignatureRaw(params, submitEnc);
    final enc = md5.convert(utf8.encode(raw)).toString();
    _logger.d('🔐 Generated enc: $enc from raw: $raw');
    return enc;
  }

  LibraryReserveModel _parseReserveResult(
    Map<String, dynamic> jsonMap,
    String emptyError,
  ) {
    final resData = jsonMap['data'] is Map
        ? (jsonMap['data'] as Map).cast<String, dynamic>()
        : <String, dynamic>{};
    final reserveData = resData['seatReserve'] is Map
        ? (resData['seatReserve'] as Map).cast<String, dynamic>()
        : null;

    if (reserveData == null || reserveData.isEmpty) {
      final message = jsonMap['msg']?.toString() ??
          jsonMap['message']?.toString() ??
          emptyError;
      throw AppException(message);
    }

    final reserve = LibraryReserveModel.fromJson(reserveData);
    if (reserve.id <= 0 && reserve.seatNum.isEmpty) {
      throw AppException(emptyError);
    }
    return reserve;
  }

  /// 提交座位预约
  Future<LibraryReserveModel> submitReservation({
    required int roomId,
    required String seatNum,
    required String day,
    required String startTime,
    required String endTime,
  }) async {
    await _ensureCookies();
    _logger.i(
        '🚀 Submitting reservation: roomId=$roomId, seatNum=$seatNum, day=$day, time=$startTime-$endTime...');

    try {
      final submitEnc = await _fetchSubmitEnc(roomId: roomId, day: day);
      final paramObj = <String, dynamic>{
        'deptIdEnc': deptIdEnc,
        'roomId': roomId,
        'day': day,
        'startTime': startTime,
        'endTime': endTime,
        'seatNum': seatNum,
        'captcha': '',
        'wyToken': '',
      };
      final enc = _generateEnc(paramObj, submitEnc);

      final submitUrl = '$officeBase/data/apps/seat/submit';
      final response = await _dio.post(
        submitUrl,
        data: {
          ...paramObj,
          'enc': enc,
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
        throw NetworkException('预约请求失败: HTTP ${response.statusCode}');
      }

      final jsonMap = _parseResponseMap(response.data, '预约失败，请稍后重试');
      return _parseReserveResult(jsonMap, '预约失败，服务器未返回有效预约结果');
    } catch (e) {
      _logger.e('❌ submitReservation error: $e');
      rethrow;
    }
  }

  /// 获取分类层级列表（type 0: 一级, type 1: 二级楼层, type 2: 三级阅览室）
  Future<List<String>> fetchLevels({
    required int type,
    String? firstLevelName,
    String? secondLevelName,
  }) async {
    await _ensureCookies();
    final url = '$officeBase/data/apps/seat/levels';

    final data = <String, dynamic>{
      'deptIdEnc': deptIdEnc,
      'type': type,
    };
    if (firstLevelName != null && firstLevelName.isNotEmpty) {
      data['firstLevelName'] = firstLevelName;
    }
    if (secondLevelName != null && secondLevelName.isNotEmpty) {
      data['secondLevelName'] = secondLevelName;
    }

    try {
      final response = await _dio.post(
        url,
        data: data,
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'Origin': officeBase,
            'Referer':
                '$officeBase/front/third/apps/seat/live/select?deptIdEnc=$deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkException('获取分类信息失败: HTTP ${response.statusCode}');
      }

      final jsonMap = _parseResponseMap(response.data, '获取分类信息失败');
      final resData = jsonMap['data'] is Map
          ? (jsonMap['data'] as Map).cast<String, dynamic>()
          : <String, dynamic>{};
      return LibraryParser.parseLevelNames(resData, type);
    } catch (e) {
      _logger.e('❌ fetchLevels error: $e');
      rethrow;
    }
  }

  /// 获取快速预约开放时间与当前日期
  Future<Map<String, dynamic>> fetchLiveStartEndTime() async {
    await _ensureCookies();
    final url = '$officeBase/data/apps/seat/getstartendtime';

    try {
      final response = await _dio.post(
        url,
        data: {'deptIdEnc': deptIdEnc},
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'Origin': officeBase,
            'Referer':
                '$officeBase/front/third/apps/seat/live/select?deptIdEnc=$deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final jsonMap = _parseResponseMap(response.data, '获取营业时间失败');
        return jsonMap['data'] is Map
            ? (jsonMap['data'] as Map).cast<String, dynamic>()
            : <String, dynamic>{};
      }
      return {};
    } catch (e) {
      _logger.w('⚠️ fetchLiveStartEndTime error: $e');
      return {};
    }
  }

  /// 快速预约：智能匹配座位
  Future<LibraryMatchedSeatModel> matchSeat({
    required String startTime,
    required String endTime,
    String firstLevelName = '',
    String secondLevelName = '',
    String thirdLevelName = '',
  }) async {
    await _ensureCookies();
    final url = '$officeBase/data/apps/seat/getseatinfo';
    _logger.i(
        '🎯 Matching seat: $startTime-$endTime, first=$firstLevelName, second=$secondLevelName, third=$thirdLevelName');

    try {
      final response = await _dio.post(
        url,
        data: {
          'deptIdEnc': deptIdEnc,
          'startTime': startTime,
          'endTime': endTime,
          'firstLevelName': firstLevelName,
          'secondLevelName': secondLevelName,
          'thirdLevelName': thirdLevelName,
        },
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'Origin': officeBase,
            'Referer':
                '$officeBase/front/third/apps/seat/live/select?deptIdEnc=$deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkException('匹配座位失败: HTTP ${response.statusCode}');
      }

      final jsonMap = _parseResponseMap(response.data, '暂无符合条件的空闲座位');
      final resData = jsonMap['data'] is Map
          ? (jsonMap['data'] as Map).cast<String, dynamic>()
          : <String, dynamic>{};
      final matchReserveRaw = resData['matchReserve'] is Map
          ? (resData['matchReserve'] as Map).cast<String, dynamic>()
          : null;

      if (matchReserveRaw == null) {
        throw const AppException('暂无符合条件的空闲座位，请调整筛选条件后重试');
      }

      return LibraryMatchedSeatModel.fromJson(matchReserveRaw);
    } catch (e) {
      _logger.e('❌ matchSeat error: $e');
      rethrow;
    }
  }

  /// 提交快速预约
  Future<LibraryReserveModel> submitQuickReservation({
    required int roomId,
    required String seatNum,
    required String day,
    required String startTime,
    required String endTime,
  }) async {
    await _ensureCookies();
    _logger.i(
        '🚀 Submitting quick reservation: roomId=$roomId, seatNum=$seatNum, day=$day, time=$startTime-$endTime...');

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

      final submitUrl = '$officeBase/data/apps/seat/submit';
      final response = await _dio.post(
        submitUrl,
        data: {
          ...paramObj,
          'enc': enc,
        },
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'Origin': officeBase,
            'Referer':
                '$officeBase/front/third/apps/seat/live/select?deptIdEnc=$deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkException('快速预约请求失败: HTTP ${response.statusCode}');
      }

      final jsonMap = _parseResponseMap(response.data, '快速预约失败，请稍后重试');
      return _parseReserveResult(jsonMap, '快速预约失败，服务器未返回有效预约结果');
    } catch (e) {
      _logger.e('❌ submitQuickReservation error: $e');
      rethrow;
    }
  }

  /// 取消预约
  Future<bool> cancelReservation(int reserveId) async {
    await _ensureCookies();
    final url = '$officeBase/data/apps/seat/cancel?id=$reserveId';
    _logger.i('🛑 Cancelling reservation: id=$reserveId...');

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

      if (response.statusCode == 200 && response.data != null) {
        final jsonMap = _parseResponseMap(response.data, '取消预约失败');
        return jsonMap['success'] == true;
      }
      return false;
    } catch (e) {
      _logger.e('❌ cancelReservation error: $e');
      rethrow;
    }
  }

  /// 签到座位
  Future<bool> signInSeat(LibraryReserveModel reserve) async {
    if (reserve.id <= 0 ||
        reserve.roomId <= 0 ||
        reserve.seatNum.trim().isEmpty) {
      throw const AppException('当前预约信息不完整，无法签到');
    }
    if (reserve.reserveStatus == ReserveStatus.inUse) {
      throw const AppException('当前预约已经签到');
    }
    if (reserve.reserveStatus != ReserveStatus.reserved &&
        reserve.reserveStatus != ReserveStatus.flexibleSign) {
      throw AppException('当前预约状态不支持签到: ${reserve.reserveStatus.label}');
    }

    await _ensureCookies();
    _logger.i(
      '📍 Direct sign-in: room=${reserve.roomId}, seat=${reserve.seatNum}, reserveId=${reserve.id}',
    );

    final pageUrl = LibraryParser.buildSeatCodePageUrl(
      officeBase: officeBase,
      roomId: reserve.roomId,
      seatNum: reserve.seatNum,
      reserveId: reserve.id,
    );

    try {
      final response = await _dio.get(
        '$officeBase/data/apps/seat/sign',
        queryParameters: {'id': reserve.id},
        options: Options(
          headers: {
            'Accept': 'application/json, text/javascript, */*; q=0.01',
            'Origin': officeBase,
            'Referer': pageUrl,
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkException('签到请求失败: HTTP ${response.statusCode}');
      }

      _parseResponseMap(response.data, '签到失败，请稍后重试');
      _logger.i('✅ Seat signed in successfully');
      return true;
    } catch (e) {
      _logger.e('❌ signInSeat error: $e');
      rethrow;
    }
  }

  /// 退座。与取消预约是两个不同的业务接口。
  Future<bool> signBackSeat(LibraryReserveModel reserve,
      {String? objectId}) async {
    if (reserve.id <= 0) {
      throw const AppException('预约信息不完整，无法退座');
    }

    await _ensureCookies();
    _logger.i('🛑 Signing back seat: reserveId=${reserve.id}...');

    try {
      final params = <String, dynamic>{'id': reserve.id};
      if (objectId != null && objectId.isNotEmpty) {
        params['objectId'] = objectId;
      }

      final response = await _dio.get(
        '$officeBase/data/apps/seat/signback',
        queryParameters: params,
        options: Options(
          headers: {
            'Accept': 'application/json, text/javascript, */*; q=0.01',
            'Origin': officeBase,
            'Referer':
                '$officeBase/front/third/apps/seat/index?fidEnc=$deptIdEnc',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkException('退座请求失败: HTTP ${response.statusCode}');
      }

      _parseResponseMap(response.data, '退座失败，请稍后重试');
      _logger.i('✅ Seat signed back successfully');
      return true;
    } catch (e) {
      _logger.e('❌ signBackSeat error: $e');
      rethrow;
    }
  }
}
