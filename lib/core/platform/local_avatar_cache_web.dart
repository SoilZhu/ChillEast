import 'dart:convert';

/// Web no-op stub for [deleteLocalAvatars].
Future<void> deleteLocalAvatars() async {}

/// On Web, returns a `data:image/png;base64,...` URI so [NetworkImage] can
/// render it without local filesystem access.
Future<String> saveAvatarBytes(String uid, List<int> bytes) async {
  return 'data:image/png;base64,${base64Encode(bytes)}';
}
