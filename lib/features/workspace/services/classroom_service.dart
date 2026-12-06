import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/network/dio_client.dart';

final classroomServiceProvider = Provider<ClassroomService>((ref) {
  return ClassroomService(gateway: ref.watch(campusApiProvider).classrooms);
});

/// 空教室查询服务（委托给 `chilleast_core` 的 [ClassroomGateway]）。
class ClassroomService {
  final DioClient _dioClient;
  final YdjwxtTokenDelegate? _tokenDelegate;
  ClassroomGateway? _gatewayCache;

  ClassroomService({
    DioClient? dioClient,
    YdjwxtTokenDelegate? tokenDelegate,
    ClassroomGateway? gateway,
  })  : _dioClient = dioClient ?? DioClient(),
        _tokenDelegate = tokenDelegate,
        _gatewayCache = gateway;

  ClassroomGateway get _gateway =>
      _gatewayCache ??= ClassroomGatewayImpl(
        dio: _dioClient.dio,
        tokenDelegate: _tokenDelegate ?? const _UnconfiguredTokenDelegate(),
        logger: appCampusLogger,
      );

  /// 获取空教室筛选条件（教学周历、节次、校区、教学楼、教室类型）。
  Future<ClassroomInquiryOptions> fetchOptions({String campusId = ''}) =>
      _gateway.fetchOptions(campusId: campusId);

  /// 按校区获取教学楼列表。
  Future<List<ClassroomBuilding>> fetchBuildings({String campusId = ''}) =>
      _gateway.fetchBuildings(campusId: campusId);

  /// 查询空教室。
  Future<List<ClassroomModel>> queryClassrooms({
    required String date,
    required String nodeId,
    String buildingId = '',
    String roomTypeCode = '',
  }) =>
      _gateway.queryClassrooms(
        date: date,
        nodeId: nodeId,
        buildingId: buildingId,
        roomTypeCode: roomTypeCode,
      );

  /// 获取借教室规则与须知。
  Future<ClassroomBorrowConfig> fetchBorrowConfig() =>
      _gateway.fetchBorrowConfig();

  /// 获取可选审核人列表。
  Future<List<ClassroomReviewer>> fetchBorrowReviewers({
    required String classroomId,
    String ywcode = '007',
  }) =>
      _gateway.fetchBorrowReviewers(classroomId: classroomId, ywcode: ywcode);

  /// 上传借教室附件。
  Future<void> uploadBorrowAttachment({
    required List<int> bytes,
    required String filename,
  }) =>
      _gateway.uploadBorrowAttachment(bytes: bytes, filename: filename);

  /// 提交借教室申请。
  Future<void> submitBorrowApplication(ClassroomBorrowRequest request) =>
      _gateway.submitBorrowApplication(request);

  /// 获取我的借教室记录。
  Future<List<ClassroomBorrowRecord>> fetchBorrowRecords() =>
      _gateway.fetchBorrowRecords();

  /// 撤销待审核的借教室申请。
  Future<void> revokeBorrowApplication({
    required String shid,
    required String jyid,
  }) =>
      _gateway.revokeBorrowApplication(shid: shid, jyid: jyid);
}

class _UnconfiguredTokenDelegate implements YdjwxtTokenDelegate {
  const _UnconfiguredTokenDelegate();

  @override
  Future<String> getToken({bool forceRefresh = false}) async {
    throw StateError('YdjwxtTokenDelegate is required for ClassroomService');
  }
}
