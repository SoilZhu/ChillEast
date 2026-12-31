import 'dart:convert';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/contracts/backup_contracts.dart';

final hotWaterServiceProvider = Provider(
  (ref) => HotWaterService(
    ref,
    gateway: ref.watch(campusApiProvider).hotWater,
  ),
);

/// 宿舍热水服务（委托给 `chilleast_core` 的 [HotWaterGateway]）。
class HotWaterService {
  HotWaterService(this._ref, {required HotWaterGateway gateway})
      : _gateway = gateway;

  static const String _lastPoscodeKey = 'hot_water_last_poscode';
  static const String _poscodeHistoryKey = 'hot_water_poscode_history';
  static const int _maxHistory = 6;

  final Ref _ref;
  final HotWaterGateway _gateway;

  Future<HotWaterValveResult> start(String poscode) async {
    final trimmed = poscode.trim();
    final result = await _gateway.start(trimmed);
    await savePoscode(result.poscode.isNotEmpty ? result.poscode : trimmed);
    return result;
  }

  Future<void> stop(String poscode) => _gateway.stop(poscode.trim());

  Future<List<HotWaterRecord>> getRecords() => _gateway.getRecords();

  Future<String?> loadSavedPoscode() async {
    final value = await _ref.read(keyValueStoreProvider).getString(_lastPoscodeKey);
    if (value == null || value.trim().isEmpty) return null;
    return value.trim();
  }

  Future<List<String>> loadPoscodeHistory() async {
    final raw =
        await _ref.read(keyValueStoreProvider).getString(_poscodeHistoryKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  Future<void> savePoscode(String poscode) async {
    final trimmed = poscode.trim();
    if (trimmed.isEmpty) return;
    final store = _ref.read(keyValueStoreProvider);
    await store.setString(_lastPoscodeKey, trimmed);
    final history = await loadPoscodeHistory();
    final updated = [
      trimmed,
      ...history.where((e) => e != trimmed),
    ].take(_maxHistory).toList();
    await store.setString(_poscodeHistoryKey, jsonEncode(updated));
    _ref.read(backupDirtyNotifierProvider).markDirty();
  }

  Future<void> clearSavedPoscode() async {
    final store = _ref.read(keyValueStoreProvider);
    await store.remove(_lastPoscodeKey);
    await store.remove(_poscodeHistoryKey);
    _ref.read(backupDirtyNotifierProvider).markDirty();
  }
}
