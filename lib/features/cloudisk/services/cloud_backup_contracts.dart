import 'dart:convert';
import 'dart:io' as io;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 静默重登回调：由 app 层注入 auth 实现，避免 cloudisk 直接依赖 auth。
typedef CloudSessionReloginCallback = Future<Map<Uri, List<io.Cookie>>> Function(
  String username,
  String password,
);

/// 云备份序列化/恢复契约：由 app 层注入 profile 的 BackupExportService 实现，
/// 避免 cloudisk 直接依赖 profile。
abstract class CloudBackupSerializer {
  String get modernBackupFormat;
  String get legacyBackupFormat;
  Future<void> clearUnknownFields();
  Map<String, dynamic> parseBackupJson(String jsonStr);
  Future<void> applyBackupData(Map<String, dynamic> backup);
  Future<Map<String, dynamic>> buildBackupData({required String format});
}

/// 隔离测试或未注册实现时的兜底序列化器。
class DefaultCloudBackupSerializer implements CloudBackupSerializer {
  const DefaultCloudBackupSerializer();

  @override
  String get modernBackupFormat => 'chilleast-modern';

  @override
  String get legacyBackupFormat => 'chilleast-backup';

  @override
  Future<void> clearUnknownFields() async {}

  @override
  Map<String, dynamic> parseBackupJson(String jsonStr) {
    final decoded = jsonDecode(jsonStr);
    if (decoded is Map<String, dynamic>) return decoded;
    throw const FormatException('Invalid backup JSON');
  }

  @override
  Future<void> applyBackupData(Map<String, dynamic> backup) async {}

  @override
  Future<Map<String, dynamic>> buildBackupData({required String format}) async =>
      {'format': format, 'version': 1};
}

/// 由 app 层 override 注入的静默重登回调 Provider。
final cloudReloginCallbackProvider =
    Provider<CloudSessionReloginCallback?>((ref) => null);

/// 由 app 层 override 注入的备份序列化器 Provider。
final cloudBackupSerializerProvider = Provider<CloudBackupSerializer>(
  (ref) => const DefaultCloudBackupSerializer(),
);
