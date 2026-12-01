import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:html/dom.dart' show Document;

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/network/dio_client.dart';

/// 图书馆藏书检索服务（委托给 `chilleast_core` 的 [LibraryBookGatewayImpl]）。
class LibraryBookService {
  static const String baseUrl = LibraryBookGatewayImpl.defaultBaseUrl;
  final DioClient _dioClient;
  LibraryBookGatewayImpl? _gatewayCache;

  LibraryBookService({DioClient? dioClient})
      : _dioClient = dioClient ?? DioClient();

  LibraryBookGatewayImpl get _gateway =>
      _gatewayCache ??= LibraryBookGatewayImpl(
        dio: _dioClient.dio,
        logger: appCampusLogger,
      );

  List<LibraryBook> parseBooksFromDocument(Document doc) =>
      LibraryBookParser.parseBooksFromDocument(doc);

  LibraryBookDetail parseBookDetailFromDocument(
    Document doc, {
    LibraryBook? defaultBook,
  }) =>
      LibraryBookParser.parseBookDetailFromDocument(
        doc,
        defaultBook: defaultBook,
      );

  Future<LibraryBookSearchResult> searchBooks({
    required String keyword,
    String searchType = 'title',
    CancelToken? cancelToken,
    void Function(int current, int total)? onProgress,
  }) =>
      _gateway.searchBooks(
        keyword: keyword,
        searchType: searchType,
        cancelToken: cancelToken,
        onProgress: onProgress,
      );

  Future<LibraryBookDetail> fetchBookDetail(LibraryBook book) =>
      _gateway.fetchBookDetail(book);
}
