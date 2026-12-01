import 'package:dio/dio.dart';

import '../contracts/campus_exception.dart';
import '../contracts/leave_gateway.dart';
import '../models/leave_models.dart';
import '_xgxt_client_helper.dart';

/// Pure-Dart implementation of [LeaveGateway] talking to `xgxt.hunau.edu.cn`.
class LeaveGatewayImpl implements LeaveGateway {
  LeaveGatewayImpl({
    required Dio dio,
    Future<void> Function()? reauthenticate,
    Future<void> Function()? xgxtRelogin,
    String baseUrl = XgxtClientHelper.defaultBaseUrl,
  })  : _dio = dio,
        _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _helper = XgxtClientHelper(
          reauthenticate: reauthenticate,
          xgxtRelogin: xgxtRelogin,
        );

  final Dio _dio;
  final String _baseUrl;
  final XgxtClientHelper _helper;

  Map<String, String> get _headers => {
        'Accept': '*/*',
        'X-Requested-With': 'XMLHttpRequest',
        'Referer': '$_baseUrl/wap/menu/student/leave/qjsq',
      };

  Options _plainOptions() => Options(
        responseType: ResponseType.plain,
        followRedirects: false,
        validateStatus: (status) => status != null && status < 500,
        headers: _headers,
      );

  String _stamp() => DateTime.now().millisecondsSinceEpoch.toString();

  @override
  Future<List<LeaveDictItem>> fetchTypes() async {
    final response = await _helper.runWithAuth(() => _dio.get<dynamic>(
          '$_baseUrl/content/json/selects',
          queryParameters: {
            'name': 'MsDict',
            'paramValue': 'DM_SF_QJLX',
            '_t_s_': _stamp(),
          },
          options: _plainOptions(),
        ));
    final decoded =
        XgxtClientHelper.decodeJson(response, '未能读取请假数据,请检查登录状态后重试');
    if (decoded is! List) {
      throw const UpstreamChangedException('请假类别数据格式异常');
    }
    return decoded
        .whereType<Map>()
        .map((e) => LeaveDictItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  Future<List<RegionNode>> fetchRegions() async {
    final response = await _helper.runWithAuth(() => _dio.get<dynamic>(
          '$_baseUrl/content/json/selects/wap/ssx',
          queryParameters: {
            'xian_allow_empty': '0',
            '_t_s_': _stamp(),
          },
          options: _plainOptions(),
        ));
    final decoded =
        XgxtClientHelper.decodeJson(response, '未能读取请假数据,请检查登录状态后重试');
    if (decoded is! List) {
      throw const UpstreamChangedException('地区数据格式异常');
    }
    return decoded
        .whereType<Map>()
        .map((e) => RegionNode.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  Future<LeaveDuration> calculate(String start, String end) async {
    final response = await _helper.runWithAuth(() => _dio.get<dynamic>(
          '$_baseUrl/content/student/leave/calculate',
          queryParameters: {
            'kssj': start,
            'jssj': end,
            '_t_s_': _stamp(),
          },
          options: _plainOptions(),
        ));
    return LeaveDuration.fromJson(
      XgxtClientHelper.decodeObject(response, '请假数据格式异常'),
    );
  }

  @override
  Future<List<LeaveRecord>> fetchList() async {
    final response = await _helper.runWithAuth(() => _dio.get<dynamic>(
          '$_baseUrl/content/tabledata/student/leave/apply_stu',
          queryParameters: {
            'bSortable_0': 'false',
            'bSortable_1': 'false',
            'iSortingCols': '1',
            'iDisplayStart': '0',
            'iDisplayLength': '50',
            'iSortCol_0': '3',
            'sSortDir_0': 'desc',
            '_t_s_': _stamp(),
          },
          options: _plainOptions(),
        ));
    final data = XgxtClientHelper.decodeObject(response, '请假数据格式异常');
    final rows = data['aaData'];
    if (rows is! List) {
      throw const UpstreamChangedException('请假列表数据格式异常');
    }
    return rows
        .whereType<Map>()
        .map((e) => LeaveRecord.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  Future<LeaveDetail> fetchRecord(String id) async {
    if (id.isEmpty) {
      throw const CampusException('缺少请假单标识');
    }
    final response = await _helper.runWithAuth(() => _dio.get<dynamic>(
          '$_baseUrl/content/student/leave/apply_stu/$id',
          queryParameters: {'_t_s_': _stamp()},
          options: _plainOptions(),
        ));
    return LeaveDetail.fromJson(
      XgxtClientHelper.decodeObject(response, '请假数据格式异常'),
    );
  }

  @override
  Future<void> submit({
    required Map<String, String> fields,
    List<int>? attachmentBytes,
    String? attachmentFilename,
  }) async {
    final hasFile = attachmentBytes != null && attachmentBytes.isNotEmpty;

    dynamic buildData() {
      if (hasFile) {
        return FormData.fromMap({
          ...fields,
          'pathFile': MultipartFile.fromBytes(
            attachmentBytes,
            filename: attachmentFilename ?? 'attachment',
          ),
        });
      }
      return fields;
    }

    final response = await _helper.runWithAuth(() => _dio.post<dynamic>(
          '$_baseUrl/content/student/leave/apply_stu',
          queryParameters: {'_t_s_': _stamp()},
          data: buildData(),
          options: Options(
            responseType: ResponseType.plain,
            followRedirects: false,
            validateStatus: (status) => status != null && status < 500,
            contentType: hasFile
                ? Headers.multipartFormDataContentType
                : Headers.formUrlEncodedContentType,
            headers: _headers,
          ),
        ));

    final result = XgxtClientHelper.decodeObject(response, '请假数据格式异常');
    if (result['result'] != true) {
      final errors = result['errorInfoList'];
      if (errors is List && errors.isNotEmpty) {
        throw CampusException(errors.first.toString());
      }
      throw CampusException(result['msg']?.toString() ?? '提交失败,请稍后重试');
    }
  }

  @override
  Future<void> delete(String id) async {
    final response = await _helper.runWithAuth(() => _dio.post<dynamic>(
          '$_baseUrl/content/student/leave/apply_stu/del',
          queryParameters: {'_t_s_': _stamp()},
          data: {'dm': id},
          options: Options(
            responseType: ResponseType.plain,
            followRedirects: false,
            validateStatus: (status) => status != null && status < 500,
            contentType: Headers.formUrlEncodedContentType,
            headers: _headers,
          ),
        ));
    final decoded =
        XgxtClientHelper.decodeJson(response, '未能读取请假数据,请检查登录状态后重试');
    if (decoded != true) {
      throw CampusException(
        decoded is Map && decoded['msg'] != null
            ? decoded['msg'].toString()
            : '撤销失败,该请假单可能已进入审核',
      );
    }
  }
}
