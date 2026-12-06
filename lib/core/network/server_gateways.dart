import 'dart:convert';
import 'dart:typed_data';

import 'package:chilleast_core/chilleast_core.dart';

import 'server_api_client.dart';

/// AuthGateway backed by `chilleast-server` (`POST /api/auth/login`).
class ServerAuthGateway implements AuthGateway {
  ServerAuthGateway(this._client);

  final ServerApiClient _client;

  @override
  Future<AuthLoginResult> login(
    String username,
    String password, {
    CampusCookieJar? targetJar,
    void Function(String message)? onProgress,
  }) async {
    final stopwatch = Stopwatch()..start();
    onProgress?.call('正在通过服务端验证校园账号...');

    final data = await _client.post<Map<String, dynamic>>(
      '/api/auth/login',
      data: <String, dynamic>{
        'username': username,
        'password': password,
      },
    );

    final sessionToken = data['session']?.toString();
    if (sessionToken != null && sessionToken.isNotEmpty) {
      await _client.setSessionToken(sessionToken);
    }

    final profileRaw = data['profile'] as Map<String, dynamic>? ?? const {};
    final identity = PortalIdentity(
      username: profileRaw['username']?.toString() ?? username,
      realName: profileRaw['realName']?.toString() ?? username,
      userId: profileRaw['userId']?.toString() ??
          profileRaw['uid']?.toString() ??
          username,
    );

    return AuthLoginResult(
      identity: identity,
      cookieJar: targetJar ?? CampusCookieJar(),
      requestCount: 1,
      elapsed: stopwatch.elapsed,
    );
  }

  @override
  Future<bool> verifySsoSession(CampusHttpClient client) async =>
      _client.hasSessionToken();

  @override
  Future<void> exchangeCasTicket(
    CampusHttpClient client, {
    required Uri serviceUri,
    required String expectedHost,
    String? sessionCookieName,
    List<String> upgradeInsecureHosts = const [],
    Uri? referer,
    int maxHops = 10,
  }) async {}

  @override
  Future<String> fetchYdjwxtToken(
    CampusHttpClient client, {
    Uri? oauthUri,
  }) =>
      throw const CampusException('Web 端通过服务端获取教务数据');
}

/// Web composition root routing all 19 campus gateways through
/// `chilleast-server`.
class ServerCampusApi extends CampusApi {
  ServerCampusApi({
    required this.serverClient,
    required super.keyValueStore,
    super.credentialStore,
    super.logger,
    super.onSessionRenewed,
  }) : super(
          authGateway: ServerAuthGateway(serverClient),
          detectSessionExpiry: false,
        );

  final ServerApiClient serverClient;

  @override
  Future<void> ensureAuthenticated({bool force = false}) async {
    if (!force && await serverClient.hasSessionToken()) {
      return;
    }
    await super.ensureAuthenticated(force: force);
  }

  @override
  Future<void> logout({bool clearCredentials = false}) async {
    try {
      await serverClient.post<dynamic>('/api/auth/logout');
    } catch (_) {}
    await serverClient.setSessionToken(null);
    await super.logout(clearCredentials: clearCredentials);
  }

  @override
  late final TimetableGateway timetable = _ServerTimetableGateway(serverClient);

  @override
  late final ScoreGateway scores = _ServerScoreGateway(serverClient);

  @override
  late final ExamGateway exams = _ServerExamGateway(serverClient);

  @override
  late final ClassroomGateway classrooms =
      _ServerClassroomGateway(serverClient);

  @override
  late final HomeworkGateway homework = _ServerHomeworkGateway(serverClient);

  @override
  late final NoticeGateway notices = _ServerNoticeGateway(serverClient);

  @override
  late final LibraryGateway library = _ServerLibraryGateway(serverClient);

  @override
  late final LibraryBookGateway libraryBooks =
      _ServerLibraryBookGateway(serverClient);

  @override
  late final CloudiskGateway cloudisk = _ServerCloudiskGateway(serverClient);

  @override
  late final CloudiskBackupGateway cloudiskBackup =
      CloudiskBackupGatewayImpl(cloudisk: cloudisk);

  @override
  late final TimetableRulesGateway timetableRules = TimetableRulesGatewayImpl(
    backup: cloudiskBackup,
    cloudisk: cloudisk,
  );

  @override
  late final CampusCardGateway campusCard =
      _ServerCampusCardGateway(serverClient, keyValueStore);

  @override
  late final TransactionGateway transactions =
      _ServerTransactionGateway(serverClient);

  @override
  late final DormitoryGateway dormitory =
      _ServerDormitoryGateway(serverClient, keyValueStore);

  @override
  late final SunshineGateway sunshine = _ServerSunshineGateway(serverClient);

  @override
  late final RepairGateway repair = _ServerRepairGateway(
    serverClient,
    getIdentity: () => sessionManager.identity,
  );

  @override
  late final LeaveGateway leave = _ServerLeaveGateway(serverClient);

  @override
  late final QuestionnaireGateway questionnaire =
      _ServerQuestionnaireGateway(serverClient);

  @override
  late final ElectricityGateway electricity =
      _ServerElectricityGateway(serverClient, keyValueStore);
}

Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return const <String, dynamic>{};
}

List<Map<String, dynamic>> _asMapList(dynamic value) {
  if (value is List) {
    return value.whereType<Map>().map(_asMap).toList();
  }
  return const <Map<String, dynamic>>[];
}

// -----------------------------------------------------------------------------
// Academic & Study
// -----------------------------------------------------------------------------

class _ServerTimetableGateway implements TimetableGateway {
  _ServerTimetableGateway(this._client);
  final ServerApiClient _client;

  @override
  Future<Map<String, dynamic>> fetchRawWeekJson(int week) async {
    final data = await _client.get<dynamic>(
      '/api/academic/timetable',
      queryParameters: <String, dynamic>{'week': week},
    );
    return _asMap(data);
  }

  @override
  Future<TimetableFetchResult> fetchSemesterTimetable({
    int maxWeeks = 20,
    DateTime? firstWeekMonday,
    void Function(String progress)? onProgress,
  }) async {
    onProgress?.call('正在从服务端获取课表...');
    final data = _asMap(
      await _client.get<dynamic>(
        '/api/academic/timetable',
        queryParameters: <String, dynamic>{
          if (firstWeekMonday != null)
            'firstWeekMonday': firstWeekMonday.toIso8601String(),
        },
      ),
    );
    final courses = _asMapList(data['courses'])
        .map(CourseModel.fromJson)
        .toList();
    final mondayStr = data['firstWeekMonday']?.toString();
    final resolvedMonday =
        mondayStr != null ? DateTime.tryParse(mondayStr) : firstWeekMonday;
    return TimetableFetchResult(
      courses: courses,
      firstWeekMonday: resolvedMonday ?? DateTime.now(),
    );
  }
}

class _ServerScoreGateway implements ScoreGateway {
  _ServerScoreGateway(this._client);
  final ServerApiClient _client;

  @override
  Future<List<SemesterModel>> fetchSemesterList() async {
    final data = await _client.get<dynamic>('/api/academic/semesters');
    final list = data is Map ? data['semesters'] : data;
    return _asMapList(list)
        .map(
          (m) => SemesterModel(
            id: m['id']?.toString() ?? '',
            name: m['name']?.toString() ?? '',
            isActive: m['isActive'] == true,
          ),
        )
        .toList();
  }

  @override
  Future<List<ScoreModel>> fetchScores({required String semester}) async {
    final data = await _client.get<dynamic>(
      '/api/academic/scores',
      queryParameters: <String, dynamic>{'semester': semester},
    );
    final list = data is Map ? data['scores'] : data;
    return _asMapList(list)
        .map(
          (m) => ScoreModel(
            courseName: m['courseName']?.toString() ?? '',
            score: m['score']?.toString() ?? '',
            credit: m['credit']?.toString(),
            dailyScore: m['dailyScore']?.toString(),
            examType: m['examType']?.toString(),
            curriculumAttributes: m['curriculumAttributes']?.toString(),
            courseNature: m['courseNature']?.toString(),
            courseCode: m['courseCode']?.toString(),
          ),
        )
        .toList();
  }
}

class _ServerExamGateway implements ExamGateway {
  _ServerExamGateway(this._client);
  final ServerApiClient _client;

  @override
  Future<List<Map<String, String>>> fetchExamListItems() async =>
      const <Map<String, String>>[];

  @override
  Future<ExamDetailInfo?> fetchExamDetail(String taskUrl) async => null;

  @override
  Future<List<ExamScheduleModel>> fetchExams({DateTime? now}) async {
    final data = await _client.get<dynamic>('/api/academic/exams');
    final list = data is Map ? data['exams'] : data;
    return _asMapList(list).map(ExamScheduleModel.fromJson).toList();
  }
}

class _ServerClassroomGateway implements ClassroomGateway {
  _ServerClassroomGateway(this._client);
  final ServerApiClient _client;

  @override
  Future<ClassroomInquiryOptions> fetchOptions({String campusId = ''}) async {
    final data = _asMap(
      await _client.get<dynamic>(
        '/api/academic/classrooms',
        queryParameters: <String, dynamic>{
          'options': 'true',
          if (campusId.isNotEmpty) 'campusId': campusId,
        },
      ),
    );
    return ClassroomInquiryOptions(
      campuses: _asMapList(data['campuses'])
          .map(
            (m) => ClassroomCampus(
              campusId: m['campusId']?.toString() ?? m['id']?.toString() ?? '',
              campusName:
                  m['campusName']?.toString() ?? m['name']?.toString() ?? '',
            ),
          )
          .toList(),
      buildings: _asMapList(data['buildings'])
          .map(
            (m) => ClassroomBuilding(
              buildingId:
                  m['buildingId']?.toString() ?? m['id']?.toString() ?? '',
              buildingName:
                  m['buildingName']?.toString() ?? m['name']?.toString() ?? '',
            ),
          )
          .toList(),
      nodes: _asMapList(data['nodes'])
          .map(
            (m) => ClassroomNode(
              nodeId: m['nodeId']?.toString() ?? m['id']?.toString() ?? '',
              nodeName:
                  m['nodeName']?.toString() ?? m['label']?.toString() ?? '',
            ),
          )
          .toList(),
      roomTypes: _asMapList(data['roomTypes'])
          .map(
            (m) => ClassroomTypeOption(
              code: m['code']?.toString() ?? '',
              name: m['name']?.toString() ?? '',
            ),
          )
          .toList(),
    );
  }

  @override
  Future<List<ClassroomBuilding>> fetchBuildings({String campusId = ''}) async {
    final options = await fetchOptions(campusId: campusId);
    return options.buildings;
  }

  @override
  Future<List<ClassroomModel>> queryClassrooms({
    required String date,
    required String nodeId,
    String buildingId = '',
    String roomTypeCode = '',
  }) async {
    final data = await _client.get<dynamic>(
      '/api/academic/classrooms',
      queryParameters: <String, dynamic>{
        'date': date,
        'nodeId': nodeId,
        if (buildingId.isNotEmpty) 'buildingId': buildingId,
        if (roomTypeCode.isNotEmpty) 'roomTypeCode': roomTypeCode,
      },
    );
    final list = data is Map ? data['rooms'] : data;
    return _asMapList(list).map(ClassroomModel.fromJson).toList();
  }

  @override
  Future<ClassroomBorrowConfig> fetchBorrowConfig() =>
      throw const CampusException('Web 端暂不支持教室借用');

  @override
  Future<List<ClassroomReviewer>> fetchBorrowReviewers({
    required String classroomId,
    String ywcode = '007',
  }) =>
      throw const CampusException('Web 端暂不支持教室借用');

  @override
  Future<void> uploadBorrowAttachment({
    required List<int> bytes,
    required String filename,
  }) =>
      throw const CampusException('Web 端暂不支持教室借用');

  @override
  Future<void> submitBorrowApplication(ClassroomBorrowRequest request) =>
      throw const CampusException('Web 端暂不支持教室借用');

  @override
  Future<List<ClassroomBorrowRecord>> fetchBorrowRecords() =>
      throw const CampusException('Web 端暂不支持教室借用');

  @override
  Future<void> revokeBorrowApplication({
    required String shid,
    required String jyid,
  }) =>
      throw const CampusException('Web 端暂不支持教室借用');
}

class _ServerHomeworkGateway implements HomeworkGateway {
  _ServerHomeworkGateway(this._client);
  final ServerApiClient _client;

  @override
  Future<List<HomeworkModel>> fetchHomeworkList({
    required String studentId,
    DateTime? now,
  }) async {
    final data = await _client.get<dynamic>(
      '/api/study/homework',
      queryParameters: <String, dynamic>{
        'studentId': studentId,
      },
    );
    final list = data is Map ? data['homework'] : data;
    return _asMapList(list).map(HomeworkModel.fromJson).toList();
  }
}

class _ServerNoticeGateway implements NoticeGateway {
  _ServerNoticeGateway(this._client);
  final ServerApiClient _client;

  @override
  Future<NoticeResult> fetchMessageList({String? lastValue, int? year}) async {
    final data = _asMap(
      await _client.get<dynamic>(
        '/api/campus/notices',
        queryParameters: <String, dynamic>{
          if (lastValue != null && lastValue.isNotEmpty) 'lastValue': lastValue,
          if (year != null) 'year': year,
        },
      ),
    );
    return NoticeResult(
      messages: _asMapList(data['notices']).map(MessageModel.fromJson).toList(),
      hasMore: data['hasMore'] == true,
      nextLastValue: data['nextLastValue']?.toString(),
    );
  }

  @override
  Future<Map<String, dynamic>> fetchNoticeDetail(String uuid) async {
    final data = await _client.get<dynamic>(
      '/api/campus/notices/detail',
      queryParameters: <String, dynamic>{'uuid': uuid},
    );
    return _asMap(data);
  }

  @override
  Future<void> setNoticeRead(String noticeId) async {
    await _client.post<dynamic>(
      '/api/campus/notices/read',
      data: <String, dynamic>{'noticeId': noticeId},
    );
  }
}

// -----------------------------------------------------------------------------
// Library
// -----------------------------------------------------------------------------

class _ServerLibraryGateway implements LibraryGateway {
  _ServerLibraryGateway(this._client);
  final ServerApiClient _client;

  @override
  Future<LibraryIndexData> fetchIndexData() async {
    final data = _asMap(await _client.get<dynamic>('/api/library/seats'));
    final currentRaw = data['currentReserve'];
    return LibraryIndexData(
      config: data['config'] is Map
          ? LibrarySeatConfig.fromJson(_asMap(data['config']))
          : null,
      curReserves: currentRaw is Map
          ? <LibraryReserveModel>[LibraryReserveModel.fromJson(_asMap(currentRaw))]
          : _asMapList(data['curReserves'])
              .map(LibraryReserveModel.fromJson)
              .toList(),
      nearReserves: _asMapList(data['nearReserves'])
          .map(LibraryReserveModel.fromJson)
          .toList(),
    );
  }

  @override
  Future<List<LibraryRoomModel>> fetchRoomList({required String day}) async {
    final data = await _client.get<dynamic>(
      '/api/library/rooms',
      queryParameters: <String, dynamic>{'day': day},
    );
    final list = data is Map ? data['rooms'] : data;
    return _asMapList(list).map(LibraryRoomModel.fromJson).toList();
  }

  @override
  Future<Map<String, dynamic>> checkReserveWindow({
    required int roomId,
    required String day,
  }) async {
    final data = await _client.get<dynamic>(
      '/api/library/levels',
      queryParameters: <String, dynamic>{
        'roomId': roomId,
        'day': day,
      },
    );
    return _asMap(data);
  }

  @override
  Future<LibrarySeatGridData> fetchSeatGrid({required int roomId}) async {
    final data = _asMap(
      await _client.get<dynamic>(
        '/api/library/seats/grid',
        queryParameters: <String, dynamic>{'roomId': roomId},
      ),
    );
    return LibrarySeatGridData.fromJson(data);
  }

  @override
  Future<Set<String>> fetchUsedSeats({
    required int roomId,
    required String startTime,
    required String endTime,
    required String day,
  }) async {
    final data = await _client.get<dynamic>(
      '/api/library/seats/used',
      queryParameters: <String, dynamic>{
        'roomId': roomId,
        'day': day,
        'startTime': startTime,
        'endTime': endTime,
      },
    );
    final list = data is Map ? data['usedSeats'] : data;
    if (list is List) {
      return list.map((e) => e.toString()).toSet();
    }
    return const <String>{};
  }

  @override
  Future<LibraryReserveModel> submitReservation({
    required int roomId,
    required String seatNum,
    required String day,
    required String startTime,
    required String endTime,
  }) async {
    final data = _asMap(
      await _client.post<dynamic>(
        '/api/library/seats/reserve',
        data: <String, dynamic>{
          'roomId': roomId,
          'seatNum': seatNum,
          'day': day,
          'startTime': startTime,
          'endTime': endTime,
        },
      ),
    );
    return LibraryReserveModel.fromJson(data);
  }

  @override
  Future<List<String>> fetchLevels({
    required int type,
    String? firstLevelName,
    String? secondLevelName,
  }) async {
    final data = await _client.get<dynamic>(
      '/api/library/levels',
      queryParameters: <String, dynamic>{
        'type': type,
        if (firstLevelName != null) 'firstLevelName': firstLevelName,
        if (secondLevelName != null) 'secondLevelName': secondLevelName,
      },
    );
    final list = data is Map ? data['levels'] : data;
    if (list is List) return list.map((e) => e.toString()).toList();
    return const <String>[];
  }

  @override
  Future<Map<String, dynamic>> fetchLiveStartEndTime() async {
    final data = await _client.get<dynamic>('/api/library/seats/start-end-time');
    return _asMap(data);
  }

  @override
  Future<LibraryMatchedSeatModel> matchSeat({
    required String startTime,
    required String endTime,
    String firstLevelName = '',
    String secondLevelName = '',
    String thirdLevelName = '',
  }) async {
    final data = _asMap(
      await _client.post<dynamic>(
        '/api/library/seats/match',
        data: <String, dynamic>{
          'startTime': startTime,
          'endTime': endTime,
          'firstLevelName': firstLevelName,
          'secondLevelName': secondLevelName,
          'thirdLevelName': thirdLevelName,
        },
      ),
    );
    return LibraryMatchedSeatModel.fromJson(data);
  }

  @override
  Future<LibraryReserveModel> submitQuickReservation({
    required int roomId,
    required String seatNum,
    required String day,
    required String startTime,
    required String endTime,
  }) =>
      submitReservation(
        roomId: roomId,
        seatNum: seatNum,
        day: day,
        startTime: startTime,
        endTime: endTime,
      );

  @override
  Future<bool> signInSeat(LibraryReserveModel reserve) async {
    await _client.post<dynamic>(
      '/api/library/seats/sign',
      data: <String, dynamic>{'reserveId': reserve.id.toString()},
    );
    return true;
  }

  @override
  Future<bool> signBackSeat(
    LibraryReserveModel reserve, {
    String? objectId,
  }) async {
    await _client.post<dynamic>(
      '/api/library/seats/sign-back',
      data: <String, dynamic>{
        'reserveId': reserve.id.toString(),
        if (objectId != null) 'objectId': objectId,
      },
    );
    return true;
  }

  @override
  Future<bool> cancelReservation(int reserveId) async {
    await _client.post<dynamic>(
      '/api/library/seats/cancel',
      data: <String, dynamic>{'reserveId': reserveId.toString()},
    );
    return true;
  }
}

class _ServerLibraryBookGateway implements LibraryBookGateway {
  _ServerLibraryBookGateway(this._client);
  final ServerApiClient _client;

  @override
  Future<LibraryBookSearchResult> searchBooks({
    required String keyword,
    String searchType = 'title',
    dynamic cancelToken,
    void Function(int current, int total)? onProgress,
  }) async {
    final data = _asMap(
      await _client.get<dynamic>(
        '/api/library/books',
        queryParameters: <String, dynamic>{
          'keyword': keyword,
          'searchType': searchType,
        },
      ),
    );
    return LibraryBookSearchResult(
      books: _asMapList(data['books'])
          .map(
            (m) => LibraryBook(
              detailParam: m['detailParam']?.toString() ?? '',
              mainKey: m['mainKey']?.toString() ?? '',
              title: m['title']?.toString() ?? '',
              author: m['author']?.toString() ?? '',
              callNumber: m['callNumber']?.toString() ?? '',
              isbn: m['isbn']?.toString() ?? '',
            ),
          )
          .toList(),
      totalCount: int.tryParse(data['totalCount']?.toString() ?? '') ?? 0,
      totalPages: int.tryParse(data['totalPages']?.toString() ?? '') ?? 1,
    );
  }

  @override
  Future<LibraryBookDetail> fetchBookDetail(LibraryBook book) async {
    final data = _asMap(
      await _client.get<dynamic>(
        '/api/library/books/detail',
        queryParameters: <String, dynamic>{'detailParam': book.detailParam},
      ),
    );
    return LibraryBookDetail(
      title: data['title']?.toString() ?? book.title,
      author: data['author']?.toString() ?? book.author,
      callNumber: data['callNumber']?.toString() ?? book.callNumber,
      subject: data['subject']?.toString() ?? '',
      isbn: data['isbn']?.toString() ?? book.isbn,
      price: data['price']?.toString() ?? '',
      publishInfo: data['publishInfo']?.toString() ?? '',
    );
  }

  @override
  Future<LibraryBorrowStatus> getBorrowingRecords({dynamic cancelToken}) =>
      throw const CampusException('Web 端暂不支持借阅记录查询');

  @override
  Future<LibraryRenewResult> renewBook({
    required String sn,
    required String token,
    required String renewParam,
    dynamic cancelToken,
  }) =>
      throw const CampusException('Web 端暂不支持图书续借');
}

// -----------------------------------------------------------------------------
// Cloudisk
// -----------------------------------------------------------------------------

class _ServerCloudiskGateway implements CloudiskGateway {
  _ServerCloudiskGateway(this._client);
  final ServerApiClient _client;

  @override
  void invalidateSession() {}

  @override
  Future<CloudiskSession> ensureSession({bool forceRefresh = false}) async =>
      const CloudiskSession(puid: '', rootDirId: '0', enc: '', token: '');

  @override
  Future<CloudiskListResult> listRes({
    required String parentId,
    int page = 1,
    int size = 60,
  }) async {
    final data = _asMap(
      await _client.get<dynamic>(
        '/api/cloudisk/files',
        queryParameters: <String, dynamic>{
          'parentId': parentId,
          'page': page,
          'size': size,
        },
      ),
    );
    final entries = _asMapList(data['entries']);
    return CloudiskListResult(
      totalCount: int.tryParse(data['totalCount']?.toString() ?? '') ??
          entries.length,
      entries: entries,
    );
  }

  @override
  Future<Map<String, dynamic>> uploadJson({
    required String folderId,
    required String filename,
    required List<int> bytes,
  }) async {
    final contentBase64 = base64Encode(bytes);
    final data = await _client.post<dynamic>(
      '/api/cloudisk/upload',
      data: <String, dynamic>{
        'folderId': folderId,
        'filename': filename,
        'contentBase64': contentBase64,
      },
    );
    return _asMap(data);
  }

  @override
  Future<void> deleteRes({
    required String resid,
    required String encryptedId,
    String? puid,
  }) async {
    await _client.post<dynamic>(
      '/api/cloudisk/delete',
      data: <String, dynamic>{
        'resid': resid,
        'encryptedId': encryptedId,
        if (puid != null) 'puid': puid,
      },
    );
  }

  @override
  Future<List<int>> downloadBytes({
    required String resid,
    required String encryptedId,
    String? puid,
    String? folderId,
  }) async {
    final data = _asMap(
      await _client.get<dynamic>(
        '/api/cloudisk/download',
        queryParameters: <String, dynamic>{
          'resid': resid,
          'encryptedId': encryptedId,
          if (puid != null) 'puid': puid,
          if (folderId != null) 'folderId': folderId,
        },
      ),
    );
    final b64 = data['contentBase64']?.toString() ?? '';
    return base64Decode(b64);
  }
}

// -----------------------------------------------------------------------------
// Campus Card, Transactions, Dormitory, Electricity
// -----------------------------------------------------------------------------

class _ServerCampusCardGateway implements CampusCardGateway {
  _ServerCampusCardGateway(this._client, this._kv);
  final ServerApiClient _client;
  final KeyValueStore _kv;

  static const _cacheKey = 'web_campus_card_info';
  CampusCardInfo? _cachedInfo;

  @override
  String? get openid => null;

  @override
  CampusCardInfo? get cachedInfo => _cachedInfo;

  @override
  String getCampusCardHomeUrl() => '';

  @override
  Future<CampusCardInfo?> getStoredCardInfo() async {
    final raw = await _kv.getString(_cacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      _cachedInfo = CampusCardInfo.fromJson(_asMap(jsonDecode(raw)));
      return _cachedInfo;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> clearSession() async {
    _cachedInfo = null;
    await _kv.remove(_cacheKey);
  }

  @override
  Future<CampusCardPaymentCode> fetchPaymentCode({
    bool forceRefresh = false,
  }) async {
    final data = _asMap(
      await _client.get<dynamic>(
        '/api/campus/card/payment-code',
        queryParameters: <String, dynamic>{
          if (forceRefresh) 'forceRefresh': 'true',
        },
      ),
    );
    return CampusCardPaymentCode(
      qrBase64: (data['qrBase64'] ?? data['qrCodeBase64'] ?? '').toString(),
      paycode: (data['paycode'] ?? '').toString(),
      info: data['info']?.toString() ??
          (data['name'] != null
              ? '${data['name']} ${data['idserial'] ?? ''} 余额: ${data['balance'] ?? ''}'
                  .trim()
              : null),
      openid: data['openid']?.toString(),
    );
  }

  @override
  Future<CampusCardInfo> fetchRechargeInfo({bool forceRefresh = false}) async {
    final data = _asMap(
      await _client.get<dynamic>(
        '/api/campus/card',
        queryParameters: <String, dynamic>{
          if (forceRefresh) 'forceRefresh': 'true',
        },
      ),
    );
    final info = CampusCardInfo.fromJson(data);
    _cachedInfo = info;
    await _kv.setString(_cacheKey, jsonEncode(info.toJson()));
    return info;
  }

  @override
  Future<String> getAlipayForm(double amount) =>
      throw const CampusException('Web 端暂不支持校园卡充值');

  @override
  Future<WeChatRechargeOrder> createWeChatOrder(double amount) =>
      throw const CampusException('Web 端暂不支持校园卡充值');

  @override
  Future<String?> getWeChatDeepLink(String mwebUrl) =>
      throw const CampusException('Web 端暂不支持校园卡充值');

  @override
  Future<WeChatPayStatusResult> queryWeChatPayStatus({
    required String partnerjourno,
    required String returnurl,
  }) =>
      throw const CampusException('Web 端暂不支持校园卡充值');

  @override
  Future<Map<String, dynamic>> queryOrderStatus(String paycode) =>
      throw const CampusException('Web 端暂不支持校园卡充值');
}

class _ServerTransactionGateway implements TransactionGateway {
  _ServerTransactionGateway(this._client);
  final ServerApiClient _client;

  @override
  Future<List<TransactionRecord>> queryTransactions({
    required String beginDate,
    required String endDate,
    required String tradeType,
  }) async {
    final data = await _client.get<dynamic>(
      '/api/campus/card/records',
      queryParameters: <String, dynamic>{
        'beginDate': beginDate,
        'endDate': endDate,
        if (tradeType.isNotEmpty) 'tradeType': tradeType,
      },
    );
    final list = data is Map ? data['records'] : data;
    return _asMapList(list).map(TransactionRecord.fromJson).toList();
  }
}

class _ServerDormitoryGateway implements DormitoryGateway {
  _ServerDormitoryGateway(this._client, this._kv);
  final ServerApiClient _client;
  final KeyValueStore _kv;

  static const _cacheKey = 'web_dormitory_info';

  @override
  Future<DormitoryInfo?> getCachedDormitoryInfo() async {
    final raw = await _kv.getString(_cacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return DormitoryInfo.fromJson(_asMap(jsonDecode(raw)));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveCachedDormitoryInfo(DormitoryInfo info) async {
    await _kv.setString(_cacheKey, jsonEncode(info.toJson()));
  }

  @override
  Future<void> clearCache() => _kv.remove(_cacheKey);

  @override
  Future<DormitoryInfo> fetchDormitoryInfo({bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final cached = await getCachedDormitoryInfo();
      if (cached != null) return cached;
    }
    final data = _asMap(await _client.get<dynamic>('/api/campus/dormitory'));
    final info = DormitoryInfo.fromJson(data);
    await saveCachedDormitoryInfo(info);
    return info;
  }
}

class _ServerElectricityGateway implements ElectricityGateway {
  _ServerElectricityGateway(this._client, this._kv);
  final ServerApiClient _client;
  final KeyValueStore _kv;

  String _roomKey(int slot) => 'web_elec_room_$slot';
  String _balKey(int slot) => 'web_elec_balance_$slot';

  @override
  Future<List<ElectricityArea>> getAreas() async {
    final data = await _client.get<dynamic>('/api/campus/electricity/areas');
    final list = data is Map ? data['areas'] : data;
    return _asMapList(list).map(ElectricityArea.fromJson).toList();
  }

  @override
  Future<List<ElectricityBuilding>> getBuildings(String areaName) async {
    final data = await _client.get<dynamic>(
      '/api/campus/electricity/buildings',
      queryParameters: <String, dynamic>{'areaName': areaName},
    );
    final list = data is Map ? data['buildings'] : data;
    return _asMapList(list).map(ElectricityBuilding.fromJson).toList();
  }

  @override
  Future<List<ElectricityRoom>> getRooms(
    String areaName,
    String buildingName,
  ) async {
    final data = await _client.get<dynamic>(
      '/api/campus/electricity/rooms',
      queryParameters: <String, dynamic>{
        'areaName': areaName,
        'buildingName': buildingName,
      },
    );
    final list = data is Map ? data['rooms'] : data;
    return _asMapList(list).map(ElectricityRoom.fromJson).toList();
  }

  @override
  Future<ElectricityBalance> getBalance({
    required String areaName,
    required String buildingName,
    required String roomId,
    String mertype = '0',
    int? slot,
  }) async {
    final data = _asMap(
      await _client.get<dynamic>(
        '/api/campus/electricity/balance',
        queryParameters: <String, dynamic>{
          'areaName': areaName,
          'buildingName': buildingName,
          'roomId': roomId,
          'mertype': mertype,
        },
      ),
    );
    return ElectricityBalance.fromJson(data);
  }

  @override
  Future<bool> recharge({
    required String areaName,
    required String buildingName,
    required String roomId,
    required double amount,
    String mertype = '0',
    String? roomName,
    int? slot,
  }) async {
    await _client.post<dynamic>(
      '/api/campus/electricity/preorder',
      data: <String, dynamic>{
        'areaName': areaName,
        'buildingName': buildingName,
        'roomId': roomId,
        'amount': amount.toString(),
        'mertype': mertype,
        if (roomName != null) 'roomName': roomName,
      },
    );
    return true;
  }

  @override
  Future<SavedElectricityRoom?> getSavedRoom({int slot = 0}) async {
    final raw = await _kv.getString(_roomKey(slot));
    if (raw == null || raw.isEmpty) return null;
    try {
      return SavedElectricityRoom.fromJson(_asMap(jsonDecode(raw)));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<SavedElectricityRoom?>> getSavedRooms({int maxSlots = 2}) async {
    return Future.wait(
      List.generate(maxSlots, (i) => getSavedRoom(slot: i)),
    );
  }

  @override
  Future<void> saveSavedRoom(SavedElectricityRoom room, {int slot = 0}) async {
    await _kv.setString(_roomKey(slot), jsonEncode(room.toJson()));
  }

  @override
  Future<void> clearSavedRoom({int slot = 0}) => _kv.remove(_roomKey(slot));

  @override
  Future<void> clearAllSavedRooms({int maxSlots = 2}) async {
    for (var i = 0; i < maxSlots; i++) {
      await clearSavedRoom(slot: i);
      await clearSavedBalance(slot: i);
    }
  }

  @override
  Future<ElectricityBalance?> getSavedBalance({int slot = 0}) async {
    final raw = await _kv.getString(_balKey(slot));
    if (raw == null || raw.isEmpty) return null;
    try {
      return ElectricityBalance.fromJson(_asMap(jsonDecode(raw)));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<ElectricityBalance?>> getSavedBalances({int maxSlots = 2}) async {
    return Future.wait(
      List.generate(maxSlots, (i) => getSavedBalance(slot: i)),
    );
  }

  @override
  Future<void> saveSavedBalance(
    ElectricityBalance info, {
    int slot = 0,
  }) async {
    await _kv.setString(_balKey(slot), jsonEncode(info.toJson()));
  }

  @override
  Future<void> clearSavedBalance({int slot = 0}) => _kv.remove(_balKey(slot));
}

// -----------------------------------------------------------------------------
// Services (Sunshine, Repair) & XGXT (Leave, Questionnaire)
// -----------------------------------------------------------------------------

class _ServerSunshineGateway implements SunshineGateway {
  _ServerSunshineGateway(this._client);
  final ServerApiClient _client;

  @override
  Future<SunshineStatistics> fetchStatistics() async =>
      const SunshineStatistics('0', '0', '0');

  @override
  Future<List<SunshineLetter>> fetchLetters() async {
    final data = await _client.get<dynamic>('/api/campus/sunshine/letters');
    final list = data is Map ? data['letters'] : data;
    return _asMapList(list).map(SunshineLetter.fromJson).toList();
  }

  @override
  Future<SunshineTicketDetail> fetchTicketDetail(String id) async {
    final data = _asMap(
      await _client.get<dynamic>(
        '/api/campus/sunshine/detail',
        queryParameters: <String, dynamic>{'id': id},
      ),
    );
    return SunshineTicketDetail.fromJson(data);
  }

  @override
  Future<SunshineFormData> fetchForm() async {
    final data =
        await _client.get<dynamic>('/api/campus/sunshine/departments');
    final list = data is Map ? data['departments'] : data;
    final departments =
        _asMapList(list).map(SunshineDepartment.fromJson).toList();
    return SunshineFormData(
      const SunshineIdentity('', '', '', ''),
      departments,
    );
  }

  @override
  Future<String> submit({
    required SunshineIdentity identity,
    required SunshineDepartment department,
    required String type,
    required String title,
    required String content,
    required String phone,
    required String email,
    required String finishTime,
  }) async {
    final data = await _client.post<dynamic>(
      '/api/campus/sunshine/submit',
      data: <String, dynamic>{
        'deptId': department.code,
        'type': type,
        'title': title,
        'content': content,
        'phone': phone,
        'email': email,
        'finishTime': finishTime,
      },
    );
    return data?.toString() ?? 'ok';
  }
}

class _ServerRepairGateway implements RepairGateway {
  _ServerRepairGateway(this._client, {PortalIdentity? Function()? getIdentity})
      : _getIdentity = getIdentity;

  final ServerApiClient _client;
  final PortalIdentity? Function()? _getIdentity;
  String? _bxptUserId;

  @override
  String? get bxptUserId => _bxptUserId;

  String get _uid => _bxptUserId ?? _getIdentity?.call()?.userId ?? '';
  String get _realName => _getIdentity?.call()?.realName ?? '';
  String get _username => _getIdentity?.call()?.username ?? '';

  @override
  void invalidateSession() {
    _bxptUserId = null;
  }

  Future<void> _ensureIdentity() async {
    if (_bxptUserId != null && _bxptUserId!.isNotEmpty) return;
    try {
      final identity = await _rpc('/v2/login/isAuthenticated', null);
      if (identity is Map && identity['id'] != null) {
        _bxptUserId = identity['id']?.toString();
      }
    } catch (_) {}
  }

  Future<dynamic> _rpc(String method, dynamic params) async {
    final data = _asMap(
      await _client.post<dynamic>(
        '/api/campus/repair/rpc',
        data: <String, dynamic>{
          'method': method,
          'params': params,
        },
      ),
    );
    return data['result'];
  }

  @override
  Future<List<RepairOrder>> fetchOrders({
    bool ongoing = true,
    bool isDraft = false,
    int pageIndex = 1,
    int pageSize = 10,
  }) async {
    await _ensureIdentity();
    final query = RepairParser.buildOrdersQuery(
      ongoing: ongoing,
      isDraft: isDraft,
      userId: _uid,
      pageIndex: pageIndex,
      pageSize: pageSize,
    );
    final result = await _rpc(query.method, query.params);
    return RepairParser.parseOrderList(result);
  }

  @override
  Future<RepairFormSession> loadForm(RepairCatalog catalog) async {
    await _ensureIdentity();
    final instanceId = await _rpc('/v2/cmdb/ci/id', const <dynamic>[]);
    final detail = await _rpc(
      '/v2/workorder/serviceitem/card/getMobileCatalogById',
      [catalog.id],
    );
    final formResult = await _rpc(
      '/v2/workorder/view/form/getNotRelationOrderForm',
      [
        catalog.id,
        'apply',
        {
          'create_user': null,
          'id': '$instanceId',
          'service_catalog': catalog.id,
        },
      ],
    );
    final nodeId =
        '${await _rpc('/v2/workorder/orderConfig/getNodeByServiceCatalog', [
          catalog.id,
        ])}';
    final actions = await _rpc('/v2/workorder/action/list', [nodeId, '']);
    return RepairParser.parseFormSession(
      catalog: catalog,
      instanceId: instanceId,
      detail: detail,
      formResult: formResult,
      actions: actions,
      nodeId: nodeId,
      uid: _uid,
      realName: _realName,
      username: _username,
    );
  }

  @override
  Future<RepairFormSession> loadDraftForm(RepairOrder order) async {
    final catalog = RepairCatalogs.resolveCatalog(order);
    final session = await loadForm(catalog);
    final typeId = RepairParser.extractOrderTypeId(
      order,
      fallback: session.ciType,
    );

    var draftData = <String, dynamic>{};
    if (order.id.isNotEmpty) {
      try {
        final res = await _rpc('/v2/workorder/data/getById', [
          typeId.isNotEmpty ? typeId : session.ciType,
          order.id,
        ]);
        if (res is Map) {
          draftData = res.cast<String, dynamic>();
        }
      } catch (_) {}
    }

    return RepairParser.buildDraftSession(
      session: session,
      order: order,
      draftData: draftData,
    );
  }

  @override
  Future<List<RepairChoice>> references(String type, {String query = ''}) async {
    dynamic result;
    try {
      result = await _rpc('/v2/cmdb/ci/page', [
        type,
        {
          'pageSize': 100,
          'pageIndex': 1,
          'orders': [
            {'name': 'display_name', 'type': 'asc'},
          ],
          'filter': {'query': query},
        },
      ]);
    } catch (_) {
      try {
        result = await _rpc('/v2/cmdb/ci/list', [
          type,
          {
            'attributes': ['id', 'display_name', 'name'],
            'orders': [
              {'name': 'display_name', 'type': 'asc'},
            ],
            'filter': <String, dynamic>{},
          },
        ]);
      } catch (_) {
        return const [];
      }
    }

    return RepairParser.parseReferenceChoices(result);
  }

  @override
  Future<List<RepairChoice>> lookup(
    String lookupType, {
    List<String>? notInNames,
  }) async {
    try {
      final andList = <Map<String, dynamic>>[
        {
          'simple': {
            'name': 'lookup_type',
            'operator': 'eq',
            'value': lookupType,
          },
        },
        if (notInNames != null && notInNames.isNotEmpty)
          {
            'simple': {
              'name': 'name',
              'operator': 'notin',
              'value': notInNames,
            },
          },
      ];

      final result = await _rpc('/v2/cmdb/meta/lookup/page', [
        {
          'orders': [
            {'name': 'index', 'type': 'asc'},
          ],
          'filter': {
            'attribute': {'and': andList},
            'query': '',
          },
          'pageSize': 20,
          'pageIndex': 1,
        },
      ]);
      return RepairParser.parseLookupChoices(result);
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<String> submit(
    RepairFormSession session,
    Map<String, dynamic> values, {
    bool isDraft = false,
  }) async {
    final params = RepairParser.buildSubmitParams(
      session,
      values,
      isDraft: isDraft,
    );
    final result = await _rpc(
      '/v2/workorder/action/executeWithValidate',
      params,
    );
    if (result is Map && result['state'] == true) return 'ok';
    throw CampusException(isDraft ? '保存草稿失败，请稍后重试' : '提交失败，请检查必填项后重试');
  }

  @override
  Future<RepairAttachment> uploadAttachment(
    RepairFormSession session,
    RepairField field, {
    required List<int> bytes,
    required String fileName,
  }) async {
    await _ensureIdentity();
    final data = _asMap(
      await _client.post<dynamic>(
        '/api/campus/repair/attachments',
        data: <String, dynamic>{
          'instanceId': session.instanceId,
          'fieldName': field.name,
          'fileName': fileName,
          'contentBase64': base64Encode(bytes),
          'realName': _realName,
          'uid': _uid,
        },
      ),
    );
    return RepairAttachment.fromJson(data);
  }

  @override
  Future<void> deleteAttachment(String fileId) async {
    await _client.post<dynamic>(
      '/api/campus/repair/attachments/delete',
      data: <String, dynamic>{'fileId': fileId},
    );
  }

  @override
  Future<List<RepairAttachment>> fetchDraftAttachments(
    String instanceId,
    String fieldName,
  ) async {
    try {
      final res = await _rpc('/v2/file/list', [
        {
          'filter': {
            'attribute': {
              'simple': {
                'name': 'instance',
                'operator': 'eq',
                'value': '$instanceId-$fieldName',
              },
            },
          },
          'orders': [
            {'name': 'create_time', 'type': 'asc'},
          ],
        },
      ]);
      return RepairParser.parseAttachments(res);
    } catch (_) {
      return const <RepairAttachment>[];
    }
  }

  @override
  Future<RepairOrder> fetchOrderDetail(RepairOrder order) async {
    await _ensureIdentity();
    final typeId = RepairParser.extractOrderTypeId(order);

    var detailMap = <String, dynamic>{};
    try {
      final res =
          await _rpc('/v2/workorder/data/getById', [typeId, order.id]);
      if (res is Map) {
        detailMap = res.cast<String, dynamic>();
      }
    } catch (_) {}

    String? nodeId;
    try {
      final res = await _rpc(
        '/v2/workorder/orderConfig/getNodeByOrder',
        [order.id],
      );
      if (res != null) {
        nodeId = '$res';
      }
    } catch (_) {}

    var actions = <RepairAction>[];
    if (nodeId != null && nodeId.isNotEmpty) {
      try {
        final res =
            await _rpc('/v2/workorder/action/list', [nodeId, order.id]);
        actions = RepairParser.parseActionList(res);
      } catch (_) {}
    }

    var logs = <RepairActivityLog>[];
    try {
      final res = await _rpc('/v2/cmdb/ci/list', [
        '737fb2a0-a9a5-41fd-b36f-d32d604e2128',
        {
          'filter': {
            'relation': [
              {
                'ids': [order.id],
                'relationType': '42e2bb1d-2d74-4cc7-a53b-ba5413b14792',
                'type': 'oneof',
              },
            ],
          },
          'orders': [
            {'name': 'create_time', 'type': 'desc'},
          ],
        },
      ]);
      logs = RepairParser.parseActivityLogs(res);
    } catch (_) {}

    var attachments = <RepairAttachment>[];
    try {
      final res = await _rpc('/v2/file/list', [
        {
          'filter': {
            'attribute': {
              'simple': {
                'name': 'instance',
                'operator': 'eq',
                'value': '${order.id}-scwttp',
              },
            },
          },
          'orders': [
            {'name': 'create_time', 'type': 'desc'},
          ],
        },
      ]);
      attachments = RepairParser.parseAttachments(res);
    } catch (_) {}

    final merged = {
      ...order.raw,
      ...detailMap,
      if (nodeId != null) 'node_id': nodeId,
    };

    return RepairOrder.fromJson(
      merged,
      logs: logs,
      attachments: attachments,
      actions: actions,
    );
  }

  @override
  Future<RepairOrder> fetchOrderDetailById(String orderId) async {
    final allOrders = await Future.wait([
      fetchOrders(ongoing: true),
      fetchOrders(ongoing: false),
      fetchOrders(ongoing: false, isDraft: true),
    ]);
    final matched = allOrders
        .expand((x) => x)
        .where((o) => o.id == orderId || o.code == orderId)
        .firstOrNull;

    final target = matched ??
        RepairOrder(
          id: orderId,
          code: orderId,
          title: '',
          description: '',
          catalog: '',
          status: '',
          statusId: '',
          createdAt: null,
          closedAt: null,
          department: '',
        );

    return fetchOrderDetail(target);
  }

  @override
  Future<bool> executeAction(
    RepairOrder order,
    RepairAction action, {
    String? comment,
    int? score,
    Map<String, dynamic>? extraValues,
  }) async {
    await _ensureIdentity();
    final params = RepairParser.buildExecuteActionParams(
      order: order,
      action: action,
      realName: _realName,
      username: _username,
      extraValues: extraValues,
    );

    final result = await _rpc(
      '/v2/workorder/action/executeWithValidate',
      params,
    );
    if (result is Map && result['state'] == true) return true;
    final msg = result is Map && result['error'] != null
        ? '${result['error']}'
        : '操作执行失败，请稍后重试';
    throw CampusException(msg);
  }

  @override
  Future<bool> cancelOrder(RepairOrder order, {RepairAction? action}) async {
    final act = action ??
        order.actions.firstWhere(
          (a) => a.isCancel,
          orElse: () => throw const CampusException('当前环节不支持取消报修'),
        );
    return executeAction(order, act);
  }

  @override
  Future<Uint8List?> fetchAuthenticatedImageBytes(String url) async {
    final bytes = await _client.getBytes(
      '/api/campus/repair/image',
      queryParameters: <String, dynamic>{'url': url},
    );
    return bytes == null ? null : Uint8List.fromList(bytes);
  }
}

class _ServerLeaveGateway implements LeaveGateway {
  _ServerLeaveGateway(this._client);
  final ServerApiClient _client;

  @override
  Future<List<LeaveRecord>> fetchList() async {
    final data = await _client.get<dynamic>('/api/xgxt/leave');
    final list = data is Map ? data['records'] : data;
    return _asMapList(list).map(LeaveRecord.fromJson).toList();
  }

  @override
  Future<LeaveDetail> fetchRecord(String id) async {
    final data = _asMap(
      await _client.get<dynamic>(
        '/api/xgxt/leave',
        queryParameters: <String, dynamic>{'id': id},
      ),
    );
    return LeaveDetail.fromJson(data);
  }

  @override
  Future<List<LeaveDictItem>> fetchTypes() async {
    final data = await _client.get<dynamic>('/api/xgxt/leave/types');
    final list = data is Map ? data['types'] : data;
    return _asMapList(list).map(LeaveDictItem.fromJson).toList();
  }

  @override
  Future<List<RegionNode>> fetchRegions() async {
    final data = await _client.get<dynamic>('/api/xgxt/leave/types');
    final list = data is Map ? data['regions'] : null;
    return _asMapList(list).map(RegionNode.fromJson).toList();
  }

  @override
  Future<LeaveDuration> calculate(String start, String end) async {
    final data = await _client.get<dynamic>(
      '/api/xgxt/leave/duration',
      queryParameters: <String, dynamic>{
        'start': start,
        'end': end,
      },
    );
    return LeaveDuration.fromJson(_asMap(data));
  }

  @override
  Future<void> submit({
    required Map<String, String> fields,
    List<int>? attachmentBytes,
    String? attachmentFilename,
  }) async {
    await _client.post<dynamic>(
      '/api/xgxt/leave',
      data: <String, dynamic>{'fields': fields},
    );
  }

  @override
  Future<void> delete(String id) async {
    await _client.post<dynamic>(
      '/api/xgxt/leave/delete',
      data: <String, dynamic>{'id': id},
    );
  }
}

class _ServerQuestionnaireGateway implements QuestionnaireGateway {
  _ServerQuestionnaireGateway(this._client);
  final ServerApiClient _client;

  @override
  Future<List<QuestionnaireItem>> fetchList() async {
    final data = await _client.get<dynamic>('/api/xgxt/questionnaires');
    final list = data is Map ? data['questionnaires'] : data;
    return _asMapList(list).map(QuestionnaireItem.fromJson).toList();
  }

  @override
  Future<QuestionnaireDetail> fetchDetail(QuestionnaireItem item) async {
    final data = _asMap(
      await _client.get<dynamic>(
        '/api/xgxt/questionnaires/detail',
        queryParameters: <String, dynamic>{'id': item.taskTimeM},
      ),
    );
    return QuestionnaireDetail.fromJson(data);
  }

  @override
  Future<void> submit({
    required QuestionnaireDetail detail,
    required Map<String, dynamic> answers,
  }) async {
    await _client.post<dynamic>(
      '/api/xgxt/questionnaires/submit',
      data: <String, dynamic>{
        'id': detail.dm,
        'answers': answers,
      },
    );
  }
}
