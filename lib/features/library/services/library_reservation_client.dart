import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';

import '../../../core/adapters/host_ports_adapters.dart';

/// 图书馆座位预约、快速匹配、签到与退座子客户端（委托给 `chilleast_core` 的 [LibraryGatewayImpl]）。
class LibraryReservationClient {
  final String officeBase;
  final String deptIdEnc;
  final Dio Function() _dioProvider;
  LibraryGatewayImpl? _gatewayCache;

  LibraryReservationClient({
    required this.officeBase,
    required this.deptIdEnc,
    required Dio Function() dioProvider,
  }) : _dioProvider = dioProvider;

  LibraryGatewayImpl get _gateway => _gatewayCache ??= LibraryGatewayImpl(
        dio: _dioProvider(),
        logger: appCampusLogger,
        officeBase: officeBase,
        deptIdEnc: deptIdEnc,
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
}
