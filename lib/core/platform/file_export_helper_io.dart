import 'dart:io';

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
