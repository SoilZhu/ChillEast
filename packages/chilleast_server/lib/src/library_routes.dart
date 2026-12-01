import 'package:chilleast_core/chilleast_core.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'middleware.dart';
import 'request_helpers.dart';

/// Registers library seat reservation and OPAC book search endpoints on
/// [router] backed by [libraryGateway] and [libraryBookGateway].
void registerLibraryRoutes(
  Router router, {
  LibraryGateway? libraryGateway,
  LibraryBookGateway? libraryBookGateway,
}) {
  if (libraryGateway != null) {
    final h = _LibrarySeatHandler(libraryGateway);
    router.get('/api/library/seats', h.handleSeatsIndex);
    router.post('/api/library/seats/reserve', h.handleReserve);
    router.get('/api/library/rooms', h.handleRooms);
    router.get('/api/library/seats/grid', h.handleSeatGrid);
    router.get('/api/library/seats/used', h.handleUsedSeats);
    router.get('/api/library/levels', h.handleLevels);
    router.get('/api/library/seats/start-end-time', h.handleStartEndTime);
    router.post('/api/library/seats/match', h.handleMatchSeat);
    router.post('/api/library/seats/sign', h.handleSignIn);
    router.post('/api/library/seats/sign-back', h.handleSignBack);
    router.post('/api/library/seats/cancel', h.handleCancel);
  }
  if (libraryBookGateway != null) {
    final h = _LibraryBookHandler(libraryBookGateway);
    router.get('/api/library/books', h.handleSearchBooks);
    router.get('/api/library/books/detail', h.handleBookDetail);
  }
}

class _LibrarySeatHandler {
  const _LibrarySeatHandler(this._gateway);

  final LibraryGateway _gateway;

  Future<Response> handleSeatsIndex(Request request) async {
    final index = await _gateway.fetchIndexData();
    return jsonOkResponse(<String, Object?>{
      'curReserves': index.curReserves.map((r) => r.toJson()).toList(),
      'nearReserves': index.nearReserves.map((r) => r.toJson()).toList(),
      if (index.config != null)
        'config': <String, Object?>{
          'deptId': index.config!.deptId,
          'preSignDuration': index.config!.preSignDuration,
          'signDuration': index.config!.signDuration,
          'reserveBeforeDay': index.config!.reserveBeforeDay,
          'reserveBeforeTime': index.config!.reserveBeforeTime,
          'monStartTime': index.config!.monStartTime,
          'monEndTime': index.config!.monEndTime,
          'minReserveDuration': index.config!.minReserveDuration,
          'maxReserveDuration': index.config!.maxReserveDuration,
        },
    });
  }

  Future<Response> handleReserve(Request request) async {
    final body = await readJsonBody(request);
    final roomId = _requireIntField(body, 'roomId');
    final seatNum = requireStringField(body, 'seatNum');
    final day = requireStringField(body, 'day');
    final startTime = requireStringField(body, 'startTime');
    final endTime = requireStringField(body, 'endTime');
    final quick = body['quick'] == true;

    final reserve = quick
        ? await _gateway.submitQuickReservation(
            roomId: roomId,
            seatNum: seatNum,
            day: day,
            startTime: startTime,
            endTime: endTime,
          )
        : await _gateway.submitReservation(
            roomId: roomId,
            seatNum: seatNum,
            day: day,
            startTime: startTime,
            endTime: endTime,
          );

    return jsonOkResponse(<String, Object?>{
      'success': true,
      'reserve': reserve.toJson(),
      'message': '座位预约成功',
    });
  }

  Future<Response> handleRooms(Request request) async {
    final day = optionalQueryParam(request, 'day') ?? _todayString();
    final rooms = await _gateway.fetchRoomList(day: day);
    return jsonOkResponse(<String, Object?>{
      'day': day,
      'rooms': rooms
          .map(
            (r) => <String, Object?>{
              'id': r.id,
              'displayName': r.displayName,
              'floorName': r.floorName,
              'capacity': r.capacity,
              'deptId': r.deptId,
              'gridStyle': r.gridStyle,
              'reserveBeforeDay': r.reserveBeforeDay,
              'reserveBeforeTime': r.reserveBeforeTime,
              'reserveAfterDay': r.reserveAfterDay,
              'reserveAfterTime': r.reserveAfterTime,
              'firstLevelName': r.firstLevelName,
              'secondLevelName': r.secondLevelName,
              'thirdLevelName': r.thirdLevelName,
            },
          )
          .toList(),
    });
  }

  Future<Response> handleSeatGrid(Request request) async {
    final roomId = optionalIntQueryParam(request, 'roomId', min: 1);
    if (roomId == null) {
      throw const BadRequestException('Missing required query parameter: roomId');
    }
    final day = optionalQueryParam(request, 'day') ?? _todayString();
    final grid = await _gateway.fetchSeatGrid(roomId: roomId);
    return jsonOkResponse(<String, Object?>{
      'day': day,
      'grid': <String, Object?>{
        'roomId': grid.roomId,
        'rows': grid.rows,
        'cols': grid.cols,
        'seats': grid.seats
            .map(
              (s) => <String, Object?>{
                'id': s.id,
                'roomId': s.roomId,
                'seatNum': s.seatNum,
                'x': s.x,
                'y': s.y,
                'reserveStatus': s.reserveStatus,
              },
            )
            .toList(),
        'obstacles': grid.obstacles
            .map(
              (c) => <String, Object?>{
                'type': c.type,
                'x': c.x,
                'y': c.y,
                'label': c.label,
              },
            )
            .toList(),
      },
    });
  }

  Future<Response> handleUsedSeats(Request request) async {
    final roomId = optionalIntQueryParam(request, 'roomId', min: 1);
    if (roomId == null) {
      throw const BadRequestException('Missing required query parameter: roomId');
    }
    final day = optionalQueryParam(request, 'day') ?? _todayString();
    final startTime = requireQueryParam(request, 'startTime');
    final endTime = requireQueryParam(request, 'endTime');

    final seats = await _gateway.fetchUsedSeats(
      roomId: roomId,
      startTime: startTime,
      endTime: endTime,
      day: day,
    );
    return jsonOkResponse(<String, Object?>{
      'roomId': roomId,
      'day': day,
      'startTime': startTime,
      'endTime': endTime,
      'seats': seats.toList(),
    });
  }

  Future<Response> handleLevels(Request request) async {
    final type = optionalIntQueryParam(request, 'type', min: 0, max: 2) ?? 0;
    final firstLevelName = optionalQueryParam(request, 'firstLevelName');
    final secondLevelName = optionalQueryParam(request, 'secondLevelName');

    final levels = await _gateway.fetchLevels(
      type: type,
      firstLevelName: firstLevelName,
      secondLevelName: secondLevelName,
    );
    return jsonOkResponse(<String, Object?>{
      'type': type,
      'levels': levels,
    });
  }

  Future<Response> handleStartEndTime(Request request) async {
    final data = await _gateway.fetchLiveStartEndTime();
    return jsonOkResponse(data);
  }

  Future<Response> handleMatchSeat(Request request) async {
    final body = await readJsonBody(request);
    final startTime = requireStringField(body, 'startTime');
    final endTime = requireStringField(body, 'endTime');
    final firstLevelName = optionalStringField(body, 'firstLevelName') ?? '';
    final secondLevelName = optionalStringField(body, 'secondLevelName') ?? '';
    final thirdLevelName = optionalStringField(body, 'thirdLevelName') ?? '';

    final matched = await _gateway.matchSeat(
      startTime: startTime,
      endTime: endTime,
      firstLevelName: firstLevelName,
      secondLevelName: secondLevelName,
      thirdLevelName: thirdLevelName,
    );
    return jsonOkResponse(matched.toJson());
  }

  Future<Response> handleSignIn(Request request) async {
    final body = await readJsonBody(request);
    final id = _requireIntField(body, 'id');
    final roomId = _requireIntField(body, 'roomId');
    final seatNum = requireStringField(body, 'seatNum');

    final ok = await _gateway.signInSeat(
      LibraryReserveModel(
        id: id,
        roomId: roomId,
        deptId: _optionalIntField(body, 'deptId') ?? 0,
        seatNum: seatNum,
        startTime: DateTime.now(),
        endTime: DateTime.now(),
        status: 0,
        firstLevelName: optionalStringField(body, 'firstLevelName') ?? '',
        secondLevelName: optionalStringField(body, 'secondLevelName') ?? '',
        thirdLevelName: optionalStringField(body, 'thirdLevelName') ?? '',
        today: optionalStringField(body, 'today') ?? _todayString(),
      ),
    );
    return jsonOkResponse(<String, Object?>{
      'success': ok,
      'message': ok ? '签到成功' : '签到失败',
    });
  }

  Future<Response> handleSignBack(Request request) async {
    final body = await readJsonBody(request);
    final id = _requireIntField(body, 'id');
    final objectId = optionalStringField(body, 'objectId');

    final ok = await _gateway.signBackSeat(
      LibraryReserveModel(
        id: id,
        roomId: _optionalIntField(body, 'roomId') ?? 0,
        deptId: _optionalIntField(body, 'deptId') ?? 0,
        seatNum: optionalStringField(body, 'seatNum') ?? '',
        startTime: DateTime.now(),
        endTime: DateTime.now(),
        status: 1,
        firstLevelName: optionalStringField(body, 'firstLevelName') ?? '',
        secondLevelName: optionalStringField(body, 'secondLevelName') ?? '',
        thirdLevelName: optionalStringField(body, 'thirdLevelName') ?? '',
        today: optionalStringField(body, 'today') ?? _todayString(),
      ),
      objectId: objectId,
    );
    return jsonOkResponse(<String, Object?>{
      'success': ok,
      'message': ok ? '退座成功' : '退座失败',
    });
  }

  Future<Response> handleCancel(Request request) async {
    final body = await readJsonBody(request);
    final id = _requireIntField(body, 'id');
    final ok = await _gateway.cancelReservation(id);
    return jsonOkResponse(<String, Object?>{
      'success': ok,
      'message': ok ? '已取消预约' : '取消预约失败',
    });
  }

  static int _requireIntField(Map<String, dynamic> body, String key) {
    final val = _optionalIntField(body, key);
    if (val == null) {
      throw BadRequestException('Missing or invalid integer field: $key');
    }
    return val;
  }

  static int? _optionalIntField(Map<String, dynamic> body, String key) {
    final raw = body[key];
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  static String _todayString() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }
}

class _LibraryBookHandler {
  const _LibraryBookHandler(this._gateway);

  final LibraryBookGateway _gateway;

  Future<Response> handleSearchBooks(Request request) async {
    final keyword = requireQueryParam(request, 'keyword');
    final searchType = optionalQueryParam(request, 'type') ?? 'title';

    final result = await _gateway.searchBooks(
      keyword: keyword,
      searchType: searchType,
    );
    return jsonOkResponse(<String, Object?>{
      'totalCount': result.totalCount,
      'totalPages': result.totalPages,
      'books': result.books
          .map(
            (b) => <String, Object?>{
              'detailParam': b.detailParam,
              'mainKey': b.mainKey,
              'title': b.title,
              'author': b.author,
              'callNumber': b.callNumber,
              'isbn': b.isbn,
              'publisher': b.publisher,
              'publishYear': b.publishYear,
              'rawInfo': b.rawInfo,
            },
          )
          .toList(),
    });
  }

  Future<Response> handleBookDetail(Request request) async {
    final detailParam = requireQueryParam(request, 'detailParam');
    final title = optionalQueryParam(request, 'title') ?? '';

    final detail = await _gateway.fetchBookDetail(
      LibraryBook(detailParam: detailParam, title: title),
    );
    return jsonOkResponse(<String, Object?>{
      'title': detail.title,
      'author': detail.author,
      'callNumber': detail.callNumber,
      'subject': detail.subject,
      'isbn': detail.isbn,
      'price': detail.price,
      'publishInfo': detail.publishInfo,
      'physicalDesc': detail.physicalDesc,
      'series': detail.series,
      'summary': detail.summary,
      'additionalInfo': detail.additionalInfo,
      'availableCount': detail.availableCount,
      'totalCount': detail.totalCount,
      'holdings': detail.holdings
          .map(
            (h) => <String, Object?>{
              'barcode': h.barcode,
              'volume': h.volume,
              'accessionNo': h.accessionNo,
              'copyType': h.copyType,
              'status': h.status,
              'price': h.price,
              'holdingUnit': h.holdingUnit,
              'location': h.location,
              'notes': h.notes,
              'isAvailable': h.isAvailable,
            },
          )
          .toList(),
    });
  }
}
