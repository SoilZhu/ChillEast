import 'package:dio/dio.dart';
import '../contracts/academic_gateways.dart';
import '../contracts/campus_exception.dart';
import '../contracts/host_ports.dart';
import '../models/homework_models.dart';
import '../parsers/homework_parser.dart';

/// Pure-Dart implementation of [HomeworkGateway] talking to Chaoxing.
class HomeworkGatewayImpl implements HomeworkGateway {
  HomeworkGatewayImpl({
    required Dio dio,
    CampusLogger? logger,
    String homeworkUrl = defaultHomeworkUrl,
  })  : _dio = dio,
        _logger = logger,
        _homeworkUrl = homeworkUrl;

  static const String defaultHomeworkUrl =
      'https://mooc1-api.chaoxing.com/mooc-ans/work/stu-work';

  final Dio _dio;
  final CampusLogger? _logger;
  final String _homeworkUrl;

  @override
  Future<List<HomeworkModel>> fetchHomeworkList({
    required String studentId,
    DateTime? now,
  }) async {
    try {
      _logger?.call(
        CampusLogLevel.info,
        'Fetching homework list for studentId=$studentId',
      );
      final response = await _dio.get<dynamic>(
        _homeworkUrl,
        options: Options(responseType: ResponseType.plain),
      );
      if (response.statusCode != 200) {
        throw NetworkFailureException(
          'Failed to fetch homework: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }

      return HomeworkParser.parseHomeworkListHtml(
        response.data?.toString() ?? '',
        studentId: studentId,
        now: now,
        onItemError: (e) => _logger?.call(
          CampusLogLevel.warning,
          'Failed to parse single homework item: $e',
        ),
      );
    } on DioException catch (e, st) {
      throw NetworkFailureException(
        'Failed to fetch homework: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }
}
