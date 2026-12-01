import 'package:dio/dio.dart';
import '../contracts/academic_gateways.dart';
import '../contracts/campus_exception.dart';
import '../contracts/host_ports.dart';
import '../models/classroom_models.dart';
import '../parsers/classroom_parser.dart';

/// Pure-Dart implementation of [ClassroomGateway] talking to `portal.hunau.edu.cn`.
class ClassroomGatewayImpl implements ClassroomGateway {
  ClassroomGatewayImpl({
    required Dio dio,
    CampusLogger? logger,
    String indexUrl = defaultIndexUrl,
    String queryUrl = defaultQueryUrl,
  })  : _dio = dio,
        _logger = logger,
        _indexUrl = indexUrl,
        _queryUrl = queryUrl;

  static const String defaultIndexUrl =
      'https://portal.hunau.edu.cn/pc/view/kxClassRoomIndex';
  static const String defaultQueryUrl =
      'https://portal.hunau.edu.cn/pc/view/refreshKxClassRoom';

  final Dio _dio;
  final CampusLogger? _logger;
  final String _indexUrl;
  final String _queryUrl;

  @override
  Future<ClassroomInquiryOptions> fetchOptions() async {
    try {
      final response = await _dio.get<dynamic>(
        _indexUrl,
        options: Options(responseType: ResponseType.plain),
      );
      if (response.statusCode != 200) {
        throw NetworkFailureException(
          '获取空教室筛选条件失败: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }
      return ClassroomParser.parseInquiryOptionsHtml(
        response.data?.toString() ?? '',
      );
    } on DioException catch (e, st) {
      _logger?.call(CampusLogLevel.error, 'Fetch classroom options failed: $e');
      throw NetworkFailureException(
        '获取空教室筛选条件失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }

  @override
  Future<List<ClassroomModel>> queryClassrooms({
    required String building,
    required String week,
    required String jc,
    required String day,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        _queryUrl,
        queryParameters: {
          'jxl': building,
          'week': day,
          'jc': jc,
          'zc': week,
        },
        options: Options(
          headers: {
            'Referer': _indexUrl,
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkFailureException(
          '查询空教室失败: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }

      final data = response.data;
      if (data is Map) {
        return ClassroomParser.parseClassroomsJson(
          data.cast<String, dynamic>(),
        );
      }
      throw const UpstreamChangedException('Unexpected classroom response payload');
    } on DioException catch (e, st) {
      _logger?.call(CampusLogLevel.error, 'Query classrooms failed: $e');
      throw NetworkFailureException(
        '查询空教室失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }
}
