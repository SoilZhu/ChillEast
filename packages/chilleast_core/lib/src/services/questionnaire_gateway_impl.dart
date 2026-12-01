import 'package:dio/dio.dart';

import '../contracts/campus_exception.dart';
import '../contracts/questionnaire_gateway.dart';
import '../models/questionnaire_models.dart';
import '_xgxt_client_helper.dart';

/// Pure-Dart implementation of [QuestionnaireGateway] talking to `xgxt.hunau.edu.cn`.
class QuestionnaireGatewayImpl implements QuestionnaireGateway {
  QuestionnaireGatewayImpl({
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
        'Accept': 'application/json, text/javascript, */*; q=0.01',
        'X-Requested-With': 'XMLHttpRequest',
        'Referer': '$_baseUrl/wap/menu/fwk/wjdc/stu/xs_wjdc',
      };

  Options _apiOptions() => Options(
        responseType: ResponseType.plain,
        followRedirects: false,
        validateStatus: (status) => status != null && status < 500,
        headers: _headers,
      );

  @override
  Future<List<QuestionnaireItem>> fetchList() async {
    final response = await _helper.runWithAuth(() => _dio.get<dynamic>(
          '$_baseUrl/content/tabledata/fwk/wjdc/stu/xs_wjdc',
          queryParameters: {
            'bSortable_0': 'false',
            'bSortable_1': 'false',
            'iSortingCols': '1',
            'iDisplayStart': '0',
            'iDisplayLength': '50',
            'iSortCol_0': '3',
            'sSortDir_0': 'desc',
            '_t_s_': DateTime.now().millisecondsSinceEpoch.toString(),
          },
          options: _apiOptions(),
        ));
    final data =
        XgxtClientHelper.decodeObject(response, '未能读取问卷数据,请检查登录状态后重试');
    final rows = data['aaData'];
    if (rows is! List) {
      throw const UpstreamChangedException('问卷列表数据格式异常');
    }
    return rows
        .whereType<Map>()
        .map((e) => QuestionnaireItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  Future<QuestionnaireDetail> fetchDetail(QuestionnaireItem item) async {
    if (item.taskTimeM.isEmpty) {
      throw const CampusException('该问卷缺少任务标识,无法打开');
    }
    final response = await _helper.runWithAuth(() => _dio.get<dynamic>(
          '$_baseUrl/content/json/fwk/wjdc/stu/ks_sj/sjvo',
          queryParameters: {
            'tasktime': item.taskTimeM,
            'busType': '',
            '_t_s_': DateTime.now().millisecondsSinceEpoch.toString(),
          },
          options: _apiOptions(),
        ));
    return QuestionnaireDetail.fromJson(
      XgxtClientHelper.decodeObject(response, '未能读取问卷数据,请检查登录状态后重试'),
    );
  }

  @override
  Future<void> submit({
    required QuestionnaireDetail detail,
    required Map<String, dynamic> answers,
  }) async {
    final pairs = <String>[];
    void add(String key, String value) {
      pairs.add(
          '${Uri.encodeQueryComponent(key)}=${Uri.encodeQueryComponent(value)}');
    }

    for (final question in detail.questions) {
      final value = answers[question.dm];
      if (value is List) {
        if (value.isEmpty) {
          add(question.dm, '');
        } else {
          for (final item in value) {
            add(question.dm, item.toString());
          }
        }
      } else {
        add(question.dm, value?.toString() ?? '');
      }
    }
    add('ks_jgdm', detail.jgM);
    add('wzDz', '');
    add('wzZb', '');
    add('wzLy', '');
    add('operationType', '');

    final response = await _helper.runWithAuth(() => _dio.post<dynamic>(
          '$_baseUrl/content/fwk/wjdc/stu/ks_sj/submit',
          queryParameters: {
            '_t_s_': DateTime.now().millisecondsSinceEpoch.toString(),
          },
          data: pairs.join('&'),
          options: Options(
            contentType: Headers.formUrlEncodedContentType,
            responseType: ResponseType.plain,
            followRedirects: false,
            validateStatus: (status) => status != null && status < 500,
            headers: _headers,
          ),
        ));

    final data =
        XgxtClientHelper.decodeObject(response, '未能读取问卷数据,请检查登录状态后重试');
    if (data['result'] != true) {
      final errors = data['errorInfoList'];
      if (errors is List && errors.isNotEmpty) {
        throw CampusException(errors.first.toString());
      }
      throw CampusException(data['msg']?.toString() ?? '提交失败,请稍后重试');
    }
  }
}
