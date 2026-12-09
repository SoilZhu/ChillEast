import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

@JS('document')
external JSObject get _document;

@JS('Blob')
external JSFunction get _blobConstructor;

@JS('URL')
external JSObject get _urlObj;

Future<String> saveTempTextFile({
  required String fileName,
  required String content,
}) async {
  await exportAndShareTextFile(
    fileName: fileName,
    content: content,
    mimeType: 'text/calendar',
  );
  return fileName;
}

/// Triggers a browser file download on Web without requiring `package:web` or
/// `extension type` (compatible with Dart SDK `>=3.0.0`).
Future<void> exportAndShareTextFile({
  required String fileName,
  required String content,
  String mimeType = 'text/plain',
  String? subject,
  String? text,
}) async {
  final bytes = utf8.encode(content);
  final jsBytes = Uint8List.fromList(bytes).toJS;
  final options =
      <String, Object?>{'type': '$mimeType;charset=utf-8'}.jsify()! as JSObject;
  final blob = _blobConstructor.callAsConstructor<JSObject>(
    <JSAny>[jsBytes].toJS,
    options,
  );
  final url = _urlObj.callMethod<JSString>('createObjectURL'.toJS, blob).toDart;

  try {
    final anchor =
        _document.callMethod<JSObject>('createElement'.toJS, 'a'.toJS);
    anchor.setProperty('href'.toJS, url.toJS);
    anchor.setProperty('download'.toJS, fileName.toJS);
    anchor.callMethod<JSAny?>('click'.toJS);
  } finally {
    _urlObj.callMethod<JSAny?>('revokeObjectURL'.toJS, url.toJS);
  }
}

/// Triggers a browser file download for binary [bytes] on Web.
Future<void> exportAndShareBinaryFile({
  required String fileName,
  required Uint8List bytes,
  String mimeType = 'application/octet-stream',
  String? subject,
  String? text,
}) async {
  final jsBytes = bytes.toJS;
  final options = <String, Object?>{'type': mimeType}.jsify()! as JSObject;
  final blob = _blobConstructor.callAsConstructor<JSObject>(
    <JSAny>[jsBytes].toJS,
    options,
  );
  final url = _urlObj.callMethod<JSString>('createObjectURL'.toJS, blob).toDart;

  try {
    final anchor =
        _document.callMethod<JSObject>('createElement'.toJS, 'a'.toJS);
    anchor.setProperty('href'.toJS, url.toJS);
    anchor.setProperty('download'.toJS, fileName.toJS);
    anchor.callMethod<JSAny?>('click'.toJS);
  } finally {
    _urlObj.callMethod<JSAny?>('revokeObjectURL'.toJS, url.toJS);
  }
}
