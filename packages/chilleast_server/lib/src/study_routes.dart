import 'package:chilleast_core/chilleast_core.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'middleware.dart';
import 'request_helpers.dart';

/// Registers study (`/api/study/homework`) and campus notice
/// (`/api/campus/notices*`) HTTP endpoints on [router].
void registerStudyAndNoticeRoutes(
  Router router, {
  HomeworkGateway? homeworkGateway,
  NoticeGateway? noticeGateway,
  CampusSessionManager? sessionManager,
}) {
  if (homeworkGateway != null) {
    final h = _HomeworkHandler(homeworkGateway, sessionManager);
    router.get('/api/study/homework', h.handleHomework);
  }
  if (noticeGateway != null) {
    final h = _NoticeHandler(noticeGateway);
    router.get('/api/campus/notices', h.handleNotices);
    router.get('/api/campus/notices/detail', h.handleNoticeDetail);
    router.post('/api/campus/notices/read', h.handleMarkRead);
  }
}

class _HomeworkHandler {
  const _HomeworkHandler(this._gateway, this._sessionManager);

  final HomeworkGateway _gateway;
  final CampusSessionManager? _sessionManager;

  Future<Response> handleHomework(Request request) async {
    final statusParam =
        (optionalQueryParam(request, 'status') ?? 'pending').toLowerCase();
    final courseName = optionalQueryParam(request, 'courseName') ?? '';
    final keyword = optionalQueryParam(request, 'keyword') ?? '';
    final studentId = optionalQueryParam(request, 'studentId') ??
        _sessionManager?.identity?.username ??
        '';

    final list = await _gateway.fetchHomeworkList(studentId: studentId);
    final filtered = list.where((hw) {
      if (statusParam != 'all') {
        if (statusParam == 'pending' && hw.status != HomeworkStatus.pending) {
          return false;
        }
        if (statusParam == 'completed' &&
            hw.status != HomeworkStatus.completed) {
          return false;
        }
        if (statusParam == 'archived' && hw.status != HomeworkStatus.archived) {
          return false;
        }
      }
      if (courseName.isNotEmpty &&
          !hw.courseName.toLowerCase().contains(courseName.toLowerCase())) {
        return false;
      }
      if (keyword.isNotEmpty &&
          !hw.title.toLowerCase().contains(keyword.toLowerCase()) &&
          !hw.courseName.toLowerCase().contains(keyword.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();

    return jsonOkResponse(filtered.map((e) => e.toJson()).toList());
  }
}

class _NoticeHandler {
  const _NoticeHandler(this._gateway);

  final NoticeGateway _gateway;

  Future<Response> handleNotices(Request request) async {
    final lastValue = optionalQueryParam(request, 'lastValue');
    final year = optionalIntQueryParam(request, 'year');

    final result = await _gateway.fetchMessageList(
      lastValue: lastValue,
      year: year,
    );
    return jsonOkResponse(<String, Object?>{
      'messages': result.messages.map((m) => m.toJson()).toList(),
      'lastValue': result.nextLastValue,
      'hasMore': result.hasMore,
    });
  }

  Future<Response> handleNoticeDetail(Request request) async {
    final uuid = requireQueryParam(request, 'uuid');
    final detail = await _gateway.fetchNoticeDetail(uuid);
    return jsonOkResponse(detail);
  }

  Future<Response> handleMarkRead(Request request) async {
    final body = await readJsonBody(request);
    final noticeId = requireStringField(body, 'id');
    await _gateway.setNoticeRead(noticeId);
    return jsonOkResponse(const <String, Object?>{'success': true});
  }
}
