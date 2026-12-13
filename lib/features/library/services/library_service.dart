import 'package:chilleast_core/chilleast_core.dart';

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/network/dio_client.dart';

/// 图书馆座位预约服务（委托给 `chilleast_core` 的 [LibraryGateway]）。
class LibraryService {
  static const String deptIdEnc = LibraryGatewayImpl.defaultDeptIdEnc;
  static const String officeBase = LibraryGatewayImpl.defaultOfficeBase;

  final DioClient _dioClient;
  LibraryGateway? _gatewayCache;

  LibraryService({DioClient? dioClient, LibraryGateway? gateway})
      : _dioClient = dioClient ?? DioClient(),
        _gatewayCache = gateway;

  LibraryGateway get _gateway => _gatewayCache ??= LibraryGatewayImpl(
        dio: _dioClient.dio,
        logger: appCampusLogger,
      );

  Future<LibraryIndexData> fetchIndexData() => _gateway.fetchIndexData();

  Future<List<LibraryRoomModel>> fetchRoomList({required String day}) =>
      _gateway.fetchRoomList(day: day);

  Future<Map<String, dynamic>> checkReserveWindow({
    required int roomId,
    required String day,
  }) =>
      _gateway.checkReserveWindow(roomId: roomId, day: day);

  Future<LibrarySeatGridData> fetchSeatGrid({required int roomId}) =>
      _gateway.fetchSeatGrid(roomId: roomId);

  Future<Set<String>> fetchUsedSeats({
    required int roomId,
    required String startTime,
    required String endTime,
    required String day,
  }) =>
      _gateway.fetchUsedSeats(
        roomId: roomId,
        startTime: startTime,
        endTime: endTime,
        day: day,
      );

  Future<LibraryReserveModel> submitReservation({
    required int roomId,
    required String seatNum,
    required String day,
    required String startTime,
    required String endTime,
  }) =>
      _gateway.submitReservation(
        roomId: roomId,
        seatNum: seatNum,
        day: day,
        startTime: startTime,
        endTime: endTime,
      );

  Future<List<String>> fetchLevels({
    required int type,
    String? firstLevelName,
    String? secondLevelName,
  }) =>
      _gateway.fetchLevels(
        type: type,
        firstLevelName: firstLevelName,
        secondLevelName: secondLevelName,
      );

  Future<Map<String, dynamic>> fetchLiveStartEndTime() =>
      _gateway.fetchLiveStartEndTime();

  Future<LibraryMatchedSeatModel> matchSeat({
    required String startTime,
    required String endTime,
    String firstLevelName = '',
    String secondLevelName = '',
    String thirdLevelName = '',
  }) =>
      _gateway.matchSeat(
        startTime: startTime,
        endTime: endTime,
        firstLevelName: firstLevelName,
        secondLevelName: secondLevelName,
        thirdLevelName: thirdLevelName,
      );

  Future<LibraryReserveModel> submitQuickReservation({
    required int roomId,
    required String seatNum,
    required String day,
    required String startTime,
    required String endTime,
  }) =>
      _gateway.submitQuickReservation(
        roomId: roomId,
        seatNum: seatNum,
        day: day,
        startTime: startTime,
        endTime: endTime,
      );

  Future<bool> cancelReservation(int reserveId) =>
      _gateway.cancelReservation(reserveId);

  Future<bool> signInSeat(LibraryReserveModel reserve) =>
      _gateway.signInSeat(reserve);

  Future<bool> signBackSeat(LibraryReserveModel reserve, {String? objectId}) =>
      _gateway.signBackSeat(reserve, objectId: objectId);

  Future<LibraryReserveHistoryPage> fetchReserveHistoryPage({
    int indexId = 0,
    int pageSize = 20,
    int type = -1,
  }) =>
      _gateway.fetchReserveHistoryPage(
        indexId: indexId,
        pageSize: pageSize,
        type: type,
      );

  Future<List<LibraryReserveModel>> fetchReserveHistory({
    DateTime? since,
    int pageSize = 20,
    int type = -1,
    int maxPages = 50,
  }) =>
      _gateway.fetchReserveHistory(
        since: since,
        pageSize: pageSize,
        type: type,
        maxPages: maxPages,
      );
}
