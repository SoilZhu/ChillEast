import 'dart:convert';
import 'dart:io';

import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'backup/ai_backup_contributor.dart';
import 'backup/appearance_backup_contributor.dart';
import 'backup/backup_contributor.dart';
import 'backup/general_settings_backup_contributor.dart';
import 'backup/homework_exam_backup_contributor.dart';
import 'backup/timetable_backup_contributor.dart';
import 'backup/unknown_fields_store.dart';

export 'backup/backup_contributor.dart';

/// 设置与本地资料导出（备份为单个 JSON 文件）。
///
/// 通过 [BackupContributor] 插件化架构协调各领域配置与本地数据导出/恢复：
/// - SharedPreferences 中的用户设置（语言、通知、外观、课表开关、电费房间等）
/// - App 文档目录下的本地资料（课表 ICS/元数据/课程/规则、手动作业/考试、AI 记忆）
/// - 未知字段暗盒（forward-compatible passthrough）
///
/// 出于安全考虑，**不包含** SecureStorage 中的登录敏感数据：
/// 学号/密码、Token 等均不会写入备份。
/// AI Key 例外：仅当用户填写了自定义 Key、且与 App 内置默认 Key
///（打包时 --dart-define=DEFAULT_AI_API_KEY 注入）不同时，才会一并导出，
/// 方便换机恢复；默认 Key 本身不会写入备份。
class BackupExportService {
  static const String legacyBackupFormat = 'chilleast-backup';
  static const String modernBackupFormat = 'chilleast-modern';
  static const String backupFormat = modernBackupFormat;
  static const int backupVersion = 1;
  static const String unknownPassthroughFile = 'unknown_backup_passthrough.json';

  /// Default ordered registry of domain contributors.
  static const List<BackupContributor> defaultContributors = [
    GeneralSettingsBackupContributor(),
    AppearanceBackupContributor(),
    TimetableBackupContributor(),
    HomeworkExamBackupContributor(),
    AiBackupContributor(),
  ];

  static bool isSupportedFormat(String? format) =>
      format == modernBackupFormat || format == legacyBackupFormat;

  /// 从给定的备份数据中提取本版本不认识的未知字段与配置项（暗盒）。
  static Map<String, dynamic> extractUnknownFields(
    Map<String, dynamic> backup, {
    List<BackupContributor> contributors = defaultContributors,
  }) =>
      UnknownFieldsStore.extract(backup, contributors);

  /// 将未知字段暗盒合并回基础备份数据中（回填拼接）。
  static Map<String, dynamic> mergeUnknownFields(
    Map<String, dynamic> base,
    Map<String, dynamic> unknown, {
    List<BackupContributor> contributors = defaultContributors,
  }) =>
      UnknownFieldsStore.merge(base, unknown, contributors);

  /// 保存未知字段暗盒到本地存储（全量替换；为空时自动删除文件以防幽灵数据）。
  static Future<void> saveUnknownFields(
    Map<String, dynamic> unknownFields,
  ) =>
      UnknownFieldsStore.save(unknownPassthroughFile, unknownFields);

  /// 从本地存储加载未知字段暗盒。
  static Future<Map<String, dynamic>?> loadUnknownFields() =>
      UnknownFieldsStore.load(unknownPassthroughFile);

  /// 清除未知字段暗盒（退出登录时隔离调用）。
  static Future<void> clearUnknownFields() =>
      UnknownFieldsStore.clear(unknownPassthroughFile);

  /// 组装备份 JSON（纯 Map，可直接 jsonEncode）。
  /// [format] 默认走现代轨 'chilleast-modern'，导出文件走 'chilleast-backup'。
  static Future<Map<String, dynamic>> buildBackupData({
    String format = modernBackupFormat,
    List<BackupContributor> contributors = defaultContributors,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final context = BackupContext(prefs: prefs);

    String? appVersion;
    try {
      final info = await PackageInfo.fromPlatform();
      appVersion = '${info.version}+${info.buildNumber}';
    } catch (_) {}

    final settings = <String, dynamic>{};
    final localData = <String, dynamic>{};
    for (final contributor in contributors) {
      await contributor.exportSettings(context, settings);
      await contributor.exportLocalData(context, localData);
    }

    final baseData = <String, dynamic>{
      'format': format,
      'version': backupVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'appVersion': appVersion,
      'settings': settings,
      'localData': localData,
    };

    final unknown = await loadUnknownFields();
    if (unknown != null && unknown.isNotEmpty) {
      return mergeUnknownFields(baseData, unknown, contributors: contributors);
    }
    return baseData;
  }

  /// 组装备份 JSON 并写入临时文件，返回文件路径。
  /// 手动导出统一写入 legacyBackupFormat ('chilleast-backup')，确保老版本 main 亦可顺利手动导入。
  static Future<String> writeBackupFile() async {
    final data = await buildBackupData(format: legacyBackupFormat);
    final tempDir = await getTemporaryDirectory();
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final file = File('${tempDir.path}/chilleast-backup-$stamp.json');
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(data),
    );
    return file.path;
  }

  /// 导出并调起系统分享。返回分享的文件路径。
  static Future<String> exportAndShare({String? shareText}) async {
    final path = await writeBackupFile();
    await Share.shareXFiles([XFile(path)], text: shareText);
    return path;
  }

  /// 解析并校验备份 JSON 文本，返回备份 Map。
  /// 格式不对抛 [FormatException]，版本过新抛 [UnsupportedError]。
  static Map<String, dynamic> parseBackupJson(String raw) {
    dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      throw const FormatException('不是有效的 JSON 备份文件');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('不是有效的备份文件');
    }
    if (!isSupportedFormat(decoded['format']?.toString())) {
      throw const FormatException('不是自在东湖备份文件');
    }
    final version = decoded['version'];
    final v = version is int ? version : int.tryParse('$version') ?? -1;
    if (v < 1) throw const FormatException('无法识别的备份版本');
    if (v > backupVersion) {
      throw UnsupportedError('备份版本过新（v$v），请先升级 App 后再导入');
    }
    return decoded;
  }

  /// 读取备份文件并解析校验。
  static Future<Map<String, dynamic>> readBackupFile(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      throw const FormatException('备份文件不存在');
    }
    return parseBackupJson(await file.readAsString());
  }

  /// 将备份数据写回 SharedPreferences / 文档目录文件 / SecureStorage。
  /// 语义为：
  /// - 云端有且本地有的项：使用云端数据覆盖本地并应用。
  /// - 云端没有本地有的项：继续使用本地的项目，不删除、不清空。
  /// - 云端有本地没有的项：进入未知字段暗盒暂存，待后续上传/导出时保真回填，避免高版本功能数据被抹杀。
  static Future<void> applyBackupData(
    Map<String, dynamic> backup, {
    List<BackupContributor> contributors = defaultContributors,
  }) async {
    if (!isSupportedFormat(backup['format']?.toString())) {
      throw const FormatException('不是自在东湖备份文件');
    }

    final unknownFields =
        extractUnknownFields(backup, contributors: contributors);
    await saveUnknownFields(unknownFields);

    final settings = backup['settings'] is Map
        ? Map<String, dynamic>.from(backup['settings'] as Map)
        : <String, dynamic>{};
    final localData = backup['localData'] is Map
        ? Map<String, dynamic>.from(backup['localData'] as Map)
        : <String, dynamic>{};

    final prefs = await SharedPreferences.getInstance();
    final context = BackupContext(prefs: prefs);

    for (final contributor in contributors) {
      await contributor.importSettings(context, settings);
      await contributor.importLocalData(context, localData);
    }
  }
}
