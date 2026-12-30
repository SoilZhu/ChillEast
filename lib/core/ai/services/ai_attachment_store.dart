import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/ai_attachment.dart';

/// In-memory store for parsed Office documents in the current AI session,
/// shared between [AiAssistantNotifier] and the attachment MCP tools.
class AiAttachmentStore {
  final Map<String, ParsedDocument> _docs = {};

  void put(ParsedDocument doc) {
    _docs[doc.attachmentId] = doc;
  }

  ParsedDocument? get(String attachmentId) => _docs[attachmentId];

  List<ParsedDocument> getAll() => _docs.values.toList(growable: false);

  void remove(String attachmentId) => _docs.remove(attachmentId);

  void clear() => _docs.clear();

  bool get isEmpty => _docs.isEmpty;
}

final aiAttachmentStoreProvider = Provider<AiAttachmentStore>((ref) {
  return AiAttachmentStore();
});
