import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;
import '../contracts/academic_gateways.dart';
import '../contracts/campus_exception.dart';
import '../contracts/host_ports.dart';
import '../models/library_book_models.dart';
import '../parsers/library_book_parser.dart';

/// Pure-Dart implementation of [LibraryBookGateway] talking to `superlib.hunau.edu.cn`.
class LibraryBookGatewayImpl implements LibraryBookGateway {
  LibraryBookGatewayImpl({
    required Dio dio,
    CampusLogger? logger,
    String baseUrl = defaultBaseUrl,
  })  : _dio = dio,
        _logger = logger,
        _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl;

  static const String defaultBaseUrl = 'https://superlib.hunau.edu.cn';

  final Dio _dio;
  final CampusLogger? _logger;
  final String _baseUrl;

  Map<String, String> get _defaultHeaders => {
        'User-Agent':
            'Mozilla/5.0 (Linux; Android 16; MEIZU 20 Build/BQ2A.251110.001-BP2A.250605.031.A3; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/147.0.7727.55 Mobile Safari/537.36 (device:MEIZU 20) Language/zh_CN com.chaoxing.mobile.hunannongyedaxue/ChaoXingStudy_1000257_5.3_android_phone_53_234 (Kalimdor)',
        'Referer': '$_baseUrl/',
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8,application/signed-exchange;v=b3;q=0.7',
        'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
      };

  @override
  Future<LibraryBookSearchResult> searchBooks({
    required String keyword,
    String searchType = 'title',
    CancelToken? cancelToken,
    void Function(int current, int total)? onProgress,
  }) async {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) return LibraryBookSearchResult.empty;

    try {
      final page1Response = await _dio.get<dynamic>(
        '$_baseUrl/search/searchList',
        queryParameters: {
          'kw': trimmed,
          'xc': '3',
          'schoolid': '193',
          'searchtype': searchType,
        },
        cancelToken: cancelToken,
        options: Options(
          headers: _defaultHeaders,
          responseType: ResponseType.plain,
        ),
      );

      if (cancelToken?.isCancelled ?? false) {
        return LibraryBookSearchResult.empty;
      }

      final page1Html = page1Response.data?.toString() ?? '';
      final page1Doc = html_parser.parse(page1Html);

      final totalCount = LibraryBookParser.parseTotalCount(page1Doc);
      final totalPages =
          LibraryBookParser.parseTotalPages(page1Doc, totalCount);
      final page1Books = LibraryBookParser.parseBooksFromDocument(page1Doc);

      onProgress?.call(1, totalPages > 0 ? totalPages : 1);

      if (totalPages <= 1 || totalCount <= page1Books.length) {
        return LibraryBookSearchResult(
          books: page1Books,
          totalCount: totalCount > 0 ? totalCount : page1Books.length,
          totalPages: totalPages > 0 ? totalPages : 1,
        );
      }

      final allBooks = List<LibraryBook>.of(page1Books);
      var completedPages = 1;
      const batchSize = 5;
      final remainingPages = [for (int p = 2; p <= totalPages; p++) p];

      for (var i = 0; i < remainingPages.length; i += batchSize) {
        if (cancelToken?.isCancelled ?? false) {
          return LibraryBookSearchResult.empty;
        }

        final end = i + batchSize > remainingPages.length
            ? remainingPages.length
            : i + batchSize;
        final batch = remainingPages.sublist(i, end);

        final batchResults = await Future.wait(
          batch.map((page) => _fetchPage(
                keyword: trimmed,
                searchType: searchType,
                pageIndex: page,
                cancelToken: cancelToken,
              )),
        );

        if (cancelToken?.isCancelled ?? false) {
          return LibraryBookSearchResult.empty;
        }

        for (final books in batchResults) {
          allBooks.addAll(books);
          completedPages++;
          onProgress?.call(completedPages, totalPages);
        }
      }

      return LibraryBookSearchResult(
        books: allBooks,
        totalCount: totalCount > 0 ? totalCount : allBooks.length,
        totalPages: totalPages,
      );
    } on DioException catch (e, st) {
      if (e.type == DioExceptionType.cancel ||
          (cancelToken?.isCancelled ?? false)) {
        return LibraryBookSearchResult.empty;
      }
      throw NetworkFailureException(
        '图书检索失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }

  Future<List<LibraryBook>> _fetchPage({
    required String keyword,
    required String searchType,
    required int pageIndex,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        '$_baseUrl/search/searchList',
        queryParameters: {
          'kw': keyword,
          'schoolid': '193',
          'pageIndex': pageIndex.toString(),
          'searchtype': searchType,
          'doctype': '',
          'xc': '3',
          'pagingParam': '{}',
        },
        cancelToken: cancelToken,
        options: Options(
          headers: _defaultHeaders,
          responseType: ResponseType.plain,
        ),
      );

      final html = response.data?.toString() ?? '';
      return LibraryBookParser.parseBooksFromHtml(html);
    } catch (e) {
      _logger?.call(
        CampusLogLevel.warning,
        'Error fetching library book page $pageIndex: $e',
      );
      return const [];
    }
  }

  @override
  Future<LibraryBookDetail> fetchBookDetail(LibraryBook book) async {
    try {
      final response = await _dio.post<dynamic>(
        '$_baseUrl/search/bookDetail',
        data: {
          'detailParam': book.detailParam,
          'mainKey': book.mainKey,
          'title': book.title,
          'author': book.author,
          'publisher': book.publisher,
          'language': '',
          'xc': '3',
          'schoolid': '193',
        },
        options: Options(
          headers: {
            ..._defaultHeaders,
            'Content-Type': 'application/x-www-form-urlencoded',
          },
          responseType: ResponseType.plain,
        ),
      );

      if (response.statusCode != 200) {
        throw NetworkFailureException(
          '获取图书详情失败: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }

      return LibraryBookParser.parseBookDetailFromHtml(
        response.data?.toString() ?? '',
        defaultBook: book,
      );
    } on DioException catch (e, st) {
      throw NetworkFailureException(
        '获取图书详情失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }
}
