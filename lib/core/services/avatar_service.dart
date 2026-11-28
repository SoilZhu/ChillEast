import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 本地自定义头像：用户从相册/相机选一张图，裁剪成正方形、缩到 512px，
/// 以 PNG 存进应用文档目录，只在本地使用，不上传服务器。
class AvatarService {
  AvatarService({Directory? baseDirectory}) : _baseDirectory = baseDirectory;

  final Directory? _baseDirectory;

  static const int outputSize = 512;
  static const String _keyPrefix = 'custom_avatar_';

  String _key(String uid) => '$_keyPrefix$uid';

  Future<Directory> _dir() async =>
      _baseDirectory ?? await getApplicationDocumentsDirectory();

  Future<File> _fileFor(String uid) async {
    final dir = await _dir();
    return File(p.join(dir.path, 'avatar_custom_$uid.png'));
  }

  /// 返回该用户已保存的自定义头像路径；文件不存在则顺手清掉失效记录。
  Future<String?> customPathFor(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString(_key(uid));
    if (path == null || path.isEmpty) return null;
    final file = File(path);
    if (await file.exists()) return path;
    await prefs.remove(_key(uid));
    return null;
  }

  /// 保存自定义头像，返回最终文件路径。
  Future<String> saveCustomAvatar({
    required String uid,
    required String sourcePath,
  }) async {
    final bytes = await File(sourcePath).readAsBytes();
    final png = await _squarePng(bytes);

    final file = await _fileFor(uid);
    final parent = file.parent;
    if (!await parent.exists()) {
      await parent.create(recursive: true);
    }

    final tmp = File('${file.path}.tmp');
    await tmp.writeAsBytes(png, flush: true);
    if (await file.exists()) {
      await file.delete();
    }
    await tmp.rename(file.path);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(uid), file.path);
    return file.path;
  }

  /// 删除自定义头像，恢复系统头像。
  Future<void> removeCustomAvatar(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString(_key(uid));
    if (path != null && path.isNotEmpty) {
      try {
        final f = File(path);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    await prefs.remove(_key(uid));
  }

  /// 解码 → 居中裁成正方形 → 缩到 [outputSize] → PNG。
  Future<Uint8List> _squarePng(Uint8List input) async {
    final codec = await ui.instantiateImageCodec(input);
    final frame = await codec.getNextFrame();
    final image = frame.image;

    final side = math.min(image.width, image.height).toDouble();
    final src = ui.Rect.fromLTWH(
      (image.width - side) / 2,
      (image.height - side) / 2,
      side,
      side,
    );

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final dst = ui.Rect.fromLTWH(
      0,
      0,
      outputSize.toDouble(),
      outputSize.toDouble(),
    );
    canvas.drawImageRect(
      image,
      src,
      dst,
      ui.Paint()..filterQuality = ui.FilterQuality.high,
    );

    final picture = recorder.endRecording();
    final output = await picture.toImage(outputSize, outputSize);
    final data = await output.toByteData(format: ui.ImageByteFormat.png);

    image.dispose();
    output.dispose();
    picture.dispose();

    if (data == null) {
      throw const FormatException('头像编码失败');
    }
    return data.buffer.asUint8List();
  }
}
