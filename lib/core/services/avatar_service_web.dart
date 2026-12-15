import 'package:flutter_riverpod/flutter_riverpod.dart';

final avatarServiceProvider = Provider<AvatarService>((ref) => AvatarService());

final customAvatarPathProvider =
    FutureProvider.family<String?, String>((ref, uid) async => null);

/// Web 暂不支持本地自定义头像；保留同一接口，避免页面出现平台分支。
class AvatarService {
  Future<String?> getCustomAvatarPath(String uid) async => null;

  Future<String?> pickFromGallery(String uid) async => null;

  Future<String?> pickFromCamera(String uid) async => null;

  Future<String?> saveCustomAvatarBytes(String uid, List<int> bytes) async =>
      null;

  Future<void> removeCustomAvatar(String uid) async {}
}
