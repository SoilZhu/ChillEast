import 'dart:convert';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'request_helpers.dart';
import 'middleware.dart';

/// Registers Chaoxing Cloudisk HTTP endpoints on [router].
///
/// Supports both `/api/study/cloudisk/*` (matching `chilleast-browser`) and
/// `/api/cloudisk/*`.
void registerCloudiskRoutes(Router router, CloudiskGateway gateway) {
  final h = _CloudiskHandler(gateway);
  for (final prefix in const ['/api/study/cloudisk', '/api/cloudisk']) {
    router.get('$prefix/files', h.handleFiles);
    router.post('$prefix/upload', h.handleUpload);
    router.get('$prefix/download', h.handleDownload);
    router.post('$prefix/delete', h.handleDelete);
  }
}

class _CloudiskHandler {
  const _CloudiskHandler(this._gateway);

  final CloudiskGateway _gateway;

  Future<Response> handleFiles(Request request) async {
    final folderIdParam = optionalQueryParam(request, 'folderId') ?? '';
    final page = optionalIntQueryParam(request, 'page', min: 1) ?? 1;

    final session = await _gateway.ensureSession();
    final folderId =
        folderIdParam.isNotEmpty ? folderIdParam : session.rootDirId;
    final data = await _gateway.listRes(parentId: folderId, page: page);

    return jsonOkResponse(<String, Object?>{
      'rootDirId': session.rootDirId,
      'currentFolderId': folderId,
      'puid': session.puid,
      'totalCount': data.totalCount,
      'files': data.entries,
    });
  }

  Future<Response> handleUpload(Request request) async {
    final body = await readJsonBody(request);
    final filename = requireStringField(body, 'filename');
    final contentBase64 = requireStringField(body, 'contentBase64');
    final folderIdParam = optionalStringField(body, 'folderId') ?? '';

    final cleanB64 =
        contentBase64.replaceFirst(RegExp(r'^data:[^;]+;base64,'), '');
    final List<int> bytes;
    try {
      bytes = base64Decode(cleanB64);
    } on FormatException {
      throw const BadRequestException('Invalid base64 contentBase64');
    }

    final session = await _gateway.ensureSession();
    final folderId =
        folderIdParam.isNotEmpty ? folderIdParam : session.rootDirId;
    final result = await _gateway.uploadJson(
      folderId: folderId,
      filename: filename,
      bytes: bytes,
    );
    return jsonOkResponse(result);
  }

  Future<Response> handleDownload(Request request) async {
    final resid = requireQueryParam(request, 'resid');
    final encryptedId = requireQueryParam(request, 'encryptedId');
    final folderIdParam = optionalQueryParam(request, 'folderId') ?? '';
    final filename = optionalQueryParam(request, 'filename') ?? 'file';

    final session = await _gateway.ensureSession();
    final bytes = await _gateway.downloadBytes(
      resid: resid,
      encryptedId: encryptedId,
      puid: session.puid,
      folderId: folderIdParam.isNotEmpty ? folderIdParam : session.rootDirId,
    );

    return Response.ok(
      bytes,
      headers: <String, String>{
        'Content-Type': 'application/octet-stream',
        'Content-Disposition':
            'attachment; filename="${Uri.encodeComponent(filename)}"',
      },
    );
  }

  Future<Response> handleDelete(Request request) async {
    final body = await readJsonBody(request);
    final resid = requireStringField(body, 'resid');
    final encryptedId = requireStringField(body, 'encryptedId');

    final session = await _gateway.ensureSession();
    await _gateway.deleteRes(
      resid: resid,
      encryptedId: encryptedId,
      puid: session.puid,
    );
    return jsonOkResponse(const <String, Object?>{'deleted': true});
  }
}
