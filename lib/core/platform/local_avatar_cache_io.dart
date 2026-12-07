import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Deletes cached `avatar_<uid>.png` files from the documents directory on IO.
Future<void> deleteLocalAvatars() async {
  final dir = await getApplicationDocumentsDirectory();
  await for (final entity in dir.list()) {
    final name = entity.path.split(Platform.pathSeparator).last;
    if (entity is File && name.startsWith('avatar_') && name.endsWith('.png')) {
      try {
        await entity.delete();
      } catch (_) {}
    }
  }
}

Future<String> saveAvatarBytes(String uid, List<int> bytes) async {
  final directory = await getApplicationDocumentsDirectory();
  final savePath = p.join(directory.path, 'avatar_$uid.png');
  await File(savePath).writeAsBytes(bytes);
  return savePath;
}
