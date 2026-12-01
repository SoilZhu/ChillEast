import 'dart:convert';
import '../contracts/campus_exception.dart';

/// 图书馆座位系统纯 Dart 解析与协议拼装工具
class LibraryParser {
  LibraryParser._();

  /// 安全解析图书馆接口返回的 Map 结构，兼容 String / dynamic
  static Map<String, dynamic> parseResponseMap(
    dynamic raw, [
    String defaultError = '获取数据失败',
  ]) {
    if (raw == null) {
      throw CampusException(defaultError);
    }
    Map<String, dynamic>? map;
    if (raw is Map<String, dynamic>) {
      map = raw;
    } else if (raw is Map) {
      map = raw.cast<String, dynamic>();
    } else if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is Map<String, dynamic>) {
            map = decoded;
          } else if (decoded is Map) {
            map = decoded.cast<String, dynamic>();
          }
        } catch (_) {}
      }
      if (map == null) {
        if (trimmed.contains('<html') || trimmed.contains('<!DOCTYPE html>')) {
          throw const CampusException('登录会话已过期，请尝试重新登录');
        }
        throw CampusException('$defaultError: $trimmed');
      }
    } else {
      throw CampusException(defaultError);
    }

    if (map['success'] != true) {
      final msg =
          map['msg']?.toString() ?? map['message']?.toString() ?? defaultError;
      throw CampusException(msg);
    }

    return map;
  }

  /// 从 HTML 字符串中正则提取 `submit_enc` 隐藏域的值
  static String? extractSubmitEncFromHtml(String html) {
    final reg1 = RegExp(r'id="submit_enc"[^>]*?value="(.*?)"');
    final m1 = reg1.firstMatch(html);
    if (m1 != null && (m1.group(1)?.isNotEmpty ?? false)) {
      return m1.group(1);
    }
    final reg2 = RegExp(r'value="(.*?)"[^>]*?id="submit_enc"');
    final m2 = reg2.firstMatch(html);
    if (m2 != null && (m2.group(1)?.isNotEmpty ?? false)) {
      return m2.group(1);
    }
    return null;
  }

  /// 构造预约签名的原始待哈希字符串（基于超星 submitVerify.min.js 逆向）
  static String buildReserveSignatureRaw(
    Map<String, dynamic> params,
    String submitEnc,
  ) {
    final sortedKeys = params.keys.toList()..sort();
    final parts = <String>[];
    for (final k in sortedKeys) {
      parts.add('[$k=${params[k] ?? ''}]');
    }
    parts.add('[$submitEnc]');
    return parts.join('');
  }

  /// 解析已占用座位集合
  static Set<String> parseUsedSeats(Map<String, dynamic> resData) {
    final usedSet = <String>{};
    final seatReserves = resData['seatReserves'] as List<dynamic>? ?? [];
    for (final item in seatReserves) {
      if (item is String) {
        usedSet.add(item);
      } else if (item is Map && item['seatNum'] != null) {
        usedSet.add(item['seatNum'].toString());
      }
    }
    return usedSet;
  }

  /// 解析分类层级列表（type 0: 一级, type 1: 二级楼层, type 2: 三级阅览室）
  static List<String> parseLevelNames(Map<String, dynamic> resData, int type) {
    final levelsRaw = resData['levels'] as List<dynamic>? ?? [];
    final key = type == 0
        ? 'firstLevelName'
        : (type == 1 ? 'secondLevelName' : 'thirdLevelName');

    final result = <String>[];
    for (final item in levelsRaw) {
      if (item is Map && item[key] != null) {
        final val = item[key].toString().trim();
        if (val.isNotEmpty && !result.contains(val)) {
          result.add(val);
        }
      }
    }
    return result;
  }

  /// 规范化座位号（去除前导零）
  static String normalizeSeatNum(String seatNum) {
    final value = seatNum.trim();
    final parsed = int.tryParse(value);
    return parsed == null ? value : parsed.toString();
  }

  /// 构造座位二维码页面 URL（用作直接签到的 Referer）
  static String buildSeatCodePageUrl({
    required String officeBase,
    required int roomId,
    required String seatNum,
    required int reserveId,
  }) {
    final normalizedSeatNum = normalizeSeatNum(seatNum);
    final paddedSeatNum = normalizedSeatNum.isEmpty
        ? ''
        : int.tryParse(normalizedSeatNum)?.toString().padLeft(3, '0') ??
            normalizedSeatNum;

    return Uri.parse('$officeBase/front/apps/seat/code').replace(
      queryParameters: {
        if (roomId > 0) 'id': roomId.toString(),
        if (normalizedSeatNum.isNotEmpty) 'seatNum': normalizedSeatNum,
        if (paddedSeatNum.isNotEmpty) 'num': paddedSeatNum,
        'reserveId': reserveId.toString(),
        if (roomId > 0) 'room': roomId.toString(),
        'signType': '1',
      },
    ).toString();
  }
}
