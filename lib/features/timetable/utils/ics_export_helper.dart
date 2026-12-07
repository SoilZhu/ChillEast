import '../../../core/platform/file_export_helper.dart';

/// ICS 文件导出工具
class IcsExportHelper {
  /// 保存 ICS 内容到文件并分享（Web 端触发浏览器下载）
  static Future<void> saveAndShareIcs(String icsContent, String filename) async {
    try {
      await exportAndShareTextFile(
        fileName: filename,
        content: icsContent,
        mimeType: 'text/calendar',
        text: '湖南农业大学课表',
      );
    } catch (e) {
      throw Exception('ICS 导出失败: $e');
    }
  }

  /// 仅保存 ICS 文件（不分享）
  static Future<String> saveIcs(String icsContent, String filename) async {
    try {
      return await saveTempTextFile(
        fileName: filename,
        content: icsContent,
      );
    } catch (e) {
      throw Exception('ICS 保存失败: $e');
    }
  }
}
