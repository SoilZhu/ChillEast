import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../ai/models/ai_attachment.dart';

/// Bridges incoming OS share intents (Android `ACTION_SEND` / `ACTION_SEND_MULTIPLE`)
/// into [AiAttachment] items.
class ShareIntentService {
  ShareIntentService._();

  static const MethodChannel _channel = MethodChannel('share_intent');

  /// Registers a listener for warm-start share intents (`onNewIntent`).
  static void setSharedAttachmentsListener(
    void Function(List<AiAttachment> attachments)? listener,
  ) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    if (listener == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onSharedAttachments') {
        final parsed = _parsePayload(call.arguments);
        if (parsed.isNotEmpty) {
          listener(parsed);
        }
      }
    });
  }

  /// Fetches and clears any attachments captured on cold start.
  static Future<List<AiAttachment>> consumeInitialSharedAttachments() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const [];
    }
    try {
      final raw = await _channel.invokeMethod<dynamic>('getInitialSharedAttachments');
      return _parsePayload(raw);
    } catch (_) {
      return const [];
    }
  }

  static List<AiAttachment> _parsePayload(dynamic raw) {
    if (raw is! List) return const [];
    final items = <AiAttachment>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      final path = (entry['path'] ?? '').toString().trim();
      if (path.isEmpty) continue;
      final name = (entry['name'] ?? '').toString().trim();
      final mimeType = (entry['mimeType'] ?? '').toString().trim();
      final sizeRaw = entry['sizeBytes'];
      final sizeBytes = sizeRaw is int
          ? sizeRaw
          : (sizeRaw is num ? sizeRaw.toInt() : 0);
      items.add(AiAttachment.fromLocalFile(
        path: path,
        name: name.isNotEmpty ? name : null,
        mimeType: mimeType.isNotEmpty ? mimeType : null,
        sizeBytes: sizeBytes,
      ));
    }
    return items;
  }
}
