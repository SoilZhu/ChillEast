import 'package:meta/meta.dart';

/// 学习通云盘会话常量
@immutable
class CloudiskSession {
  final String puid;
  final String rootDirId;
  final String enc;
  final String token;

  const CloudiskSession({
    required this.puid,
    required this.rootDirId,
    required this.enc,
    required this.token,
  });

  Map<String, dynamic> toJson() => {
        'puid': puid,
        'rootDirId': rootDirId,
        'enc': enc,
        'token': token,
      };
}

/// 学习通云盘目录列表结果
@immutable
class CloudiskListResult {
  final int totalCount;
  final List<Map<String, dynamic>> entries;

  const CloudiskListResult({
    required this.totalCount,
    required this.entries,
  });

  Map<String, dynamic> toJson() => {
        'totalCount': totalCount,
        'entries': entries,
      };
}
