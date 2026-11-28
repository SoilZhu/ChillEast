import 'dart:ui';

/// 头像兜底：没有图片时，用姓名的第一个字 + 绿色圆底，
/// 和网页版/手机端的“绿色姓氏头像”保持一致。
String? avatarInitial(String? name) {
  final text = (name ?? '').trim();
  if (text.isEmpty) return null;
  final first = String.fromCharCode(text.runes.first);
  if (first.codeUnitAt(0) >= 0x61 && first.codeUnitAt(0) <= 0x7A) {
    return first.toUpperCase();
  }
  return first;
}

const avatarGreen = Color(0xFF09C489);
