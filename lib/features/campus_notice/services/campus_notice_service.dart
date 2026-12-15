import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:html/parser.dart' as html_parser;

import '../models/campus_notice_models.dart';

final campusNoticeServiceProvider = Provider<CampusNoticeService>((ref) {
  return CampusNoticeService();
});

/// 校园公告聚合服务（对接 Cloudflare Worker JSON/Fulltext 接口）。
class CampusNoticeService {
  static const String defaultBaseUrl = 'https://rss.chilleast.soilzhu.su';

  final Dio _dio;

  CampusNoticeService({Dio? dio, String baseUrl = defaultBaseUrl})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'Accept': 'application/json, text/html;q=0.9',
                },
              ),
            );

  /// 获取分页公告或学术活动列表。
  Future<CampusNoticeFeedPage> fetchFeed({
    required CampusNoticeGroup group,
    String? slug,
    int page = 1,
    int limit = 40,
  }) async {
    final prefix = '/${group.pathSegment}/json';
    final path = (slug != null && slug.isNotEmpty) ? '$prefix/$slug' : prefix;
    final response = await _dio.get<Map<String, dynamic>>(
      path,
      queryParameters: {'page': page, 'limit': limit},
    );
    final data = response.data;
    if (data == null) {
      throw const FormatException('Empty feed response');
    }
    return CampusNoticeFeedPage.fromJson(data);
  }

  /// 获取全部来源站点列表。
  Future<List<CampusNoticeSource>> fetchSources() async {
    final response = await _dio.get<List<dynamic>>('/sources');
    final data = response.data ?? const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(CampusNoticeSource.fromJson)
        .toList();
  }

  /// 获取清洗后的公告正文 HTML（提取 `<article class="body">` 片段）。
  Future<String> fetchFulltextBody(String fullUrl) async {
    final response = await _dio.get<String>(
      fullUrl,
      options: Options(
        responseType: ResponseType.plain,
        followRedirects: true,
      ),
    );
    final raw = response.data ?? '';
    return extractArticleBody(raw);
  }

  /// 从 Worker 返回的独立 HTML 页面中提取正文片段。
  static String extractArticleBody(String htmlString) {
    if (htmlString.trim().isEmpty) return '';
    final doc = html_parser.parse(htmlString);
    final article = doc.querySelector('article.body') ?? doc.body;
    return article?.innerHtml.trim() ?? htmlString.trim();
  }
}
