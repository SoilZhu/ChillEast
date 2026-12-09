import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

Future<String> saveTempTextFile({
  required String fileName,
  required String content,
}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsString(content);
  return file.path;
}

/// Writes [content] to a temporary file and opens the system share sheet on IO,
/// or triggers a browser download on Web.
Future<void> exportAndShareTextFile({
  required String fileName,
  required String content,
  String mimeType = 'text/plain',
  String? subject,
  String? text,
}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsString(content);
  await Share.shareXFiles(
    [XFile(file.path, mimeType: mimeType)],
    subject: subject,
    text: text,
  );
}

/// Writes binary [bytes] to a temporary file and opens the system share sheet.
Future<void> exportAndShareBinaryFile({
  required String fileName,
  required Uint8List bytes,
  String mimeType = 'application/octet-stream',
  String? subject,
  String? text,
}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsBytes(bytes);
  await Share.shareXFiles(
    [XFile(file.path, mimeType: mimeType)],
    subject: subject,
    text: text,
  );
}
