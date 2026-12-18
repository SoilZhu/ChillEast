import 'dart:async';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../adapters/host_ports_adapters.dart';
import '../storage/local_key_value_store.dart';

/// Shared [WebVpnProxyController] updated by [CampusProxyModeNotifier].
final webVpnProxyControllerProvider = Provider<WebVpnProxyController>((ref) {
  return WebVpnProxyController(
    logger: ref.read(campusLoggerProvider),
  );
});

/// Persisted campus network proxy mode (`auto`, `direct`, or `webvpn`).
final campusProxyModeProvider =
    NotifierProvider<CampusProxyModeNotifier, CampusProxyMode>(
  CampusProxyModeNotifier.new,
);

class CampusProxyModeNotifier extends Notifier<CampusProxyMode> {
  static const String storageKey = 'campus_proxy_mode';

  @override
  CampusProxyMode build() {
    Future.microtask(_loadMode);
    return CampusProxyMode.auto;
  }

  Future<void> _loadMode() async {
    try {
      final raw =
          await ref.read(localKeyValueStoreProvider).getString(storageKey);
      if (raw == null || raw.isEmpty) return;
      final loaded = CampusProxyMode.fromStorage(raw);
      ref.read(webVpnProxyControllerProvider).setMode(loaded);
      if (state != loaded) {
        state = loaded;
      }
    } catch (_) {
      // Keep default auto mode on storage failure.
    }
  }

  Future<void> setMode(CampusProxyMode mode) async {
    ref.read(webVpnProxyControllerProvider).setMode(mode);
    if (state == mode) return;
    state = mode;
    try {
      await ref
          .read(localKeyValueStoreProvider)
          .setString(storageKey, mode.storageValue);
    } catch (_) {
      // Ignore persistence errors; in-memory mode still applies.
    }
  }
}
