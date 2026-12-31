import 'dart:convert';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/contracts/backup_contracts.dart';

final deepSeekGatewayProvider = Provider<DeepSeekGateway>((ref) {
  return ref.watch(campusApiProvider).deepseek;
});

final deepSeekSiteInfoProvider =
    FutureProvider.autoDispose<DeepSeekSiteInfo>((ref) {
  return ref.watch(deepSeekGatewayProvider).fetchSiteInfo();
});

final deepSeekConversationsProvider =
    FutureProvider.autoDispose<List<DeepSeekConversation>>((ref) {
  return ref.watch(deepSeekGatewayProvider).listConversations();
});

class DeepSeekConversationPrefs {
  const DeepSeekConversationPrefs({
    this.pinOverrides = const {},
    this.hiddenIds = const {},
  });

  final Map<String, bool> pinOverrides;
  final Set<String> hiddenIds;

  bool isPinned(String id, {required bool remotePinned}) {
    return pinOverrides[id] ?? remotePinned;
  }

  DeepSeekConversationPrefs copyWith({
    Map<String, bool>? pinOverrides,
    Set<String>? hiddenIds,
  }) {
    return DeepSeekConversationPrefs(
      pinOverrides: pinOverrides ?? this.pinOverrides,
      hiddenIds: hiddenIds ?? this.hiddenIds,
    );
  }
}

final deepSeekConversationPrefsProvider = NotifierProvider<
    DeepSeekConversationPrefsNotifier, DeepSeekConversationPrefs>(
  DeepSeekConversationPrefsNotifier.new,
);

/// Local persistence for conversation pin/delete actions because
/// [DeepSeekGateway] does not currently expose server-side pin/delete APIs.
class DeepSeekConversationPrefsNotifier
    extends Notifier<DeepSeekConversationPrefs> {
  static const _pinOverridesKey = 'deepseek_conv_pin_overrides_v1';
  static const _hiddenIdsKey = 'deepseek_conv_hidden_ids_v1';

  @override
  DeepSeekConversationPrefs build() {
    Future<void>.microtask(_load);
    return const DeepSeekConversationPrefs();
  }

  Future<void> reload() => _load();

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawPins = prefs.getString(_pinOverridesKey);
      final rawHidden = prefs.getStringList(_hiddenIdsKey);

      final pinOverrides = <String, bool>{};
      if (rawPins != null && rawPins.isNotEmpty) {
        final decoded = jsonDecode(rawPins);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            if (entry.key is String && entry.value is bool) {
              pinOverrides[entry.key as String] = entry.value as bool;
            }
          }
        }
      }

      final hiddenIds = rawHidden?.toSet() ?? const <String>{};
      state = DeepSeekConversationPrefs(
        pinOverrides: pinOverrides,
        hiddenIds: hiddenIds,
      );
    } catch (_) {
      // Ignore storage errors (e.g. unmocked SharedPreferences in widget tests).
    }
  }

  Future<void> setPinned(String id, bool pinned) async {
    final nextPins = Map<String, bool>.from(state.pinOverrides);
    nextPins[id] = pinned;
    state = state.copyWith(pinOverrides: nextPins);
    await _persist();
  }

  Future<void> hideConversation(String id) async {
    final nextHidden = Set<String>.from(state.hiddenIds)..add(id);
    final nextPins = Map<String, bool>.from(state.pinOverrides)..remove(id);
    state = DeepSeekConversationPrefs(
      pinOverrides: nextPins,
      hiddenIds: nextHidden,
    );
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_pinOverridesKey, jsonEncode(state.pinOverrides));
      await prefs.setStringList(_hiddenIdsKey, state.hiddenIds.toList());
      ref.read(backupDirtyNotifierProvider).markDirty();
    } catch (_) {
      // Ignore storage errors.
    }
  }
}
