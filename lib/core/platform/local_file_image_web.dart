import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';

bool localFileExistsSync(String path) =>
    path.startsWith('blob:') ||
    path.startsWith('data:') ||
    path.startsWith('http://') ||
    path.startsWith('https://');

Future<Uint8List?> readLocalFileBytes(String path) async {
  if (path.isEmpty) return null;
  try {
    return await XFile(path).readAsBytes();
  } catch (_) {
    return null;
  }
}

ImageProvider? localFileImageProvider(String path) {
  if (!localFileExistsSync(path)) return null;
  return NetworkImage(path);
}

Widget buildLocalFileImage(
  String path, {
  double? width,
  double? height,
  BoxFit? fit,
  Widget Function(BuildContext, Object, StackTrace?)? errorBuilder,
}) {
  if (!localFileExistsSync(path)) {
    return SizedBox(width: width, height: height);
  }
  return Image.network(
    path,
    width: width,
    height: height,
    fit: fit,
    errorBuilder: errorBuilder,
  );
}
