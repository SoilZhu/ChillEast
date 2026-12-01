import 'package:dio/dio.dart';
import '../contracts/academic_gateways.dart';
import '../contracts/campus_exception.dart';
import '../contracts/host_ports.dart';
import '../models/notice_models.dart';
import '../parsers/notice_parser.dart';

/// Pure-Dart implementation of [NoticeGateway] talking to Chaoxing notices.
class NoticeGatewayImpl implements NoticeGateway {
  NoticeGatewayImpl({
    required Dio dio,
    CampusLogger? logger,
    String baseUrl = defaultBaseUrl,
  })  : _dio = dio,
        _logger = logger,
        _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl;

  static const String defaultBaseUrl = 'https://notice.chaoxing.com';

  final Dio _dio;
  final CampusLogger? _logger;
  final String _baseUrl;

  @override
  Future<NoticeResult> fetchMessageList({String? lastValue, int? year}) async {
    try {
      final response = await _dio.post<dynamic>(
        '$_baseUrl/pc/notice/getNoticeList',
        data: {
          'type': 2,
          'notice_type': '',
          'lastValue': lastValue ?? '',
          'sort': '',
          'folderUUID': '',
          'kw': '',
          'startTime': '',
          'endTime': '',
          'gKw': '',
          'gName': '',
          'year': year ?? DateTime.now().year,
          'tag': '',
          'fidsCode': '',
          'queryFolderNoticePrevYear': 0,
          'filterSenderPuids': '',
          'filterTags': '',
        },
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'X-Requested-With': 'XMLHttpRequest',
            'Referer': '$_baseUrl/pc/notice/myNotice',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkFailureException(
          '获取通知列表失败: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }

      final data = response.data;
      if (data is! Map) {
        throw const UpstreamChangedException('Unexpected notice list payload');
      }
      return NoticeParser.parseNoticeListJson(data.cast<String, dynamic>());
    } on DioException catch (e, st) {
      if (e.response?.statusCode == 401) {
        throw const SessionExpiredException('登录状态失效,请在个人中心重新登录', '401');
      }
      throw NetworkFailureException(
        '网络请求失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }

  @override
  Future<Map<String, dynamic>> fetchNoticeDetail(String uuid) async {
    try {
      final url = '$_baseUrl/pc/notice/$uuid/getNoticeDetail?sendTag=0';
      final response = await _dio.get<dynamic>(url);

      if (response.statusCode != 200) {
        throw NetworkFailureException(
          '获取通知详情失败: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }

      final data = response.data;
      if (data is! Map) {
        throw const UpstreamChangedException('Unexpected notice detail payload');
      }
      return NoticeParser.parseNoticeDetailJson(data.cast<String, dynamic>());
    } on DioException catch (e, st) {
      throw NetworkFailureException(
        '获取详情失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }

  @override
  Future<void> setNoticeRead(String noticeId) async {
    try {
      final url = '$_baseUrl/mobile/notice/setNoticeRead?noticeId=$noticeId';
      await _dio.get<dynamic>(url);
    } catch (e) {
      _logger?.call(
        CampusLogLevel.warning,
        'Failed to mark notice $noticeId as read: $e',
      );
    }
  }
}
