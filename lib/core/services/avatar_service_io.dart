import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final avatarServiceProvider = Provider<AvatarService>((ref) => AvatarService());

/// 当前用户的自定义头像文件路径；不存在时返回 null。
final customAvatarPathProvider =
    FutureProvider.family<String?, String>((ref, uid) async {
  return ref.watch(avatarServiceProvider).getCustomAvatarPath(uid);
});

/// 本地自定义头像：只写入本机文档目录，不上传服务器。
class AvatarService {
  AvatarService({Future<Directory> Function()? documentsDirectoryProvider})
      : _documentsDirectoryProvider = documentsDirectoryProvider;

  static const String _prefix = 'custom_avatar_';

  final Future<Directory> Function()? _documentsDirectoryProvider;

  static String _key(String uid) => '$_prefix${_safeUid(uid)}';

  static String _safeUid(String uid) =>
      uid.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');

  Future<Directory> _documentsDirectory() async {
    final provider = _documentsDirectoryProvider;
    return provider != null ? provider() : getApplicationDocumentsDirectory();
  }

  Future<String?> getCustomAvatarPath(String uid) async {
    if (uid.trim().isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString(_key(uid));
    if (path == null || path.isEmpty) return null;
    if (await File(path).exists()) return path;
    await prefs.remove(_key(uid));
    return null;
  }

  Future<String?> pickFromGallery(String uid) =>
      _pick(uid, ImageSource.gallery);

  Future<String?> pickFromCamera(String uid) => _pick(uid, ImageSource.camera);

  Future<String?> _pick(String uid, ImageSource source) async {
    if (uid.trim().isEmpty) return null;
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 92,
    );
    if (picked == null) return null;

    return saveCustomAvatarBytes(uid, await picked.readAsBytes());
  }

  /// 保存已经读取到的图片字节；便于分享同一保存逻辑与测试。
  Future<String?> saveCustomAvatarBytes(String uid, List<int> bytes) async {
    if (uid.trim().isEmpty || bytes.isEmpty) return null;

    final directory = await _documentsDirectory();
    final target = File(
      p.join(directory.path, 'custom_avatar_${_safeUid(uid)}.png'),
    );
    await target.writeAsBytes(bytes, flush: true);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(uid), target.path);
    return target.path;
  }

  Future<void> removeCustomAvatar(String uid) async {
    if (uid.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString(_key(uid));
    await prefs.remove(_key(uid));
    if (path == null || path.isEmpty) return;
    final file = File(path);
    if (await file.exists()) await file.delete();
  }
}
