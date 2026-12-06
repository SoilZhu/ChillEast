import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/network/dio_client.dart';

/// 图书馆藏书检索服务（委托给 `chilleast_core` 的 [LibraryBookGateway]）。
class LibraryBookService {
  static const String baseUrl = LibraryBookGatewayImpl.defaultBaseUrl;
  final DioClient _dioClient;
  LibraryBookGateway? _gatewayCache;

  LibraryBookService({DioClient? dioClient, LibraryBookGateway? gateway})
      : _dioClient = dioClient ?? DioClient(),
        _gatewayCache = gateway;

  LibraryBookGateway get _gateway =>
      _gatewayCache ??= LibraryBookGatewayImpl(
        dio: _dioClient.dio,
        logger: appCampusLogger,
      );

  List<LibraryBook> parseBooksFromDocument(dynamic doc) =>
      LibraryBookParser.parseBooksFromDocument(doc);

  LibraryBookDetail parseBookDetailFromDocument(
    dynamic doc, {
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

  Future<LibraryBorrowStatus> getBorrowingRecords({CancelToken? cancelToken}) =>
      _gateway.getBorrowingRecords(cancelToken: cancelToken);

  Future<LibraryRenewResult> renewBook({
    required String sn,
    required String token,
    required String renewParam,
    CancelToken? cancelToken,
  }) =>
      _gateway.renewBook(
        sn: sn,
        token: token,
        renewParam: renewParam,
        cancelToken: cancelToken,
      );
}
