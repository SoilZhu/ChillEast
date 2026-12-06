import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chilleast_core/chilleast_core.dart' as core;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/network/cookie_manager.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/utils/atomic_storage_helper.dart';
import '../../../core/utils/secure_storage_helper.dart';
import 'cloud_backup_contracts.dart';
import 'cloudisk_service.dart';

/// 开启时的首次同步结果：下拉覆盖 / 本地推上 / 失败。
enum InitialSyncOutcome { pulled, pushed, failed }

class InitialSyncResult {
  final InitialSyncOutcome outcome;
  final Map<String, dynamic>? backup;

  const InitialSyncResult(this.outcome, [this.backup]);
}

final cloudBackupManagerProvider = Provider<CloudBackupManager>((ref) {
  return CloudBackupManager.withDeps(
    secureStorage: ref.watch(secureStorageHelperProvider),
    cookieManager: ref.watch(appCookieManagerProvider),
    cloudisk: ref.watch(cloudiskServiceProvider),
    backupGateway: ref.watch(campusApiProvider).cloudiskBackup,
    onRelogin: ref.watch(cloudReloginCallbackProvider),
    serializer: ref.watch(cloudBackupSerializerProvider),
  );
});

/// 本地备份 → 学习通云盘自动同步。
///
/// 文件名：`chilleast-backup-b-{stamp}.json`（读取兼容历史 a/b 槽位），
/// stamp 为 `yyyyMMdd-HHmmss`（字典序即时间序，删除失败也能肉眼定位最新）。
/// 写入时固定为槽位 b（兼容老版本/MCP识别正则，且 'b' > 'a' 消除轮换字典序错位），
/// 校验成功后删除**所有**其它同前缀旧文件（即使某次删除失败，下次同步也会收敛清理）。
class CloudBackupManager {
  static final CloudBackupManager instance = CloudBackupManager._internal();
  CloudBackupManager.withDeps({
    SecureStorageHelper? secureStorage,
    AppCookieManager? cookieManager,
    CloudiskService? cloudisk,
    core.CloudiskBackupGateway? backupGateway,
    CloudSessionReloginCallback? onRelogin,
    CloudBackupSerializer? serializer,
  })  : _secureStorage = secureStorage ?? SecureStorageHelper(),
        _cookieManager = cookieManager ?? AppCookieManager(),
        _cloudisk = cloudisk ?? CloudiskService(),
        _backupGateway = backupGateway,
        _onRelogin = onRelogin,
        _serializer = serializer ?? const DefaultCloudBackupSerializer();
  CloudBackupManager._internal() : this.withDeps();

  /// 由 app 层启动时注入外部依赖（auth 静默重登 + profile 备份序列化器）。
  static void configure({
    CloudSessionReloginCallback? onRelogin,
    CloudBackupSerializer? serializer,
  }) {
    if (onRelogin != null) instance._onRelogin = onRelogin;
    if (serializer != null) instance._serializer = serializer;
  }

  static const String filePrefix = 'chilleast-backup-';
  static const String modernFilePrefix = 'chilleast-modern-';
  static const String fixedSlot = 'b';
  static const int defaultKeepCount = 3;
  static const String toggleKey = 'cloud_backup_auto_sync';
  static const String promptDecidedKey = 'cloud_backup_prompt_decided';
  static const String _activeSlotKey = 'cloud_backup_active_slot';
  static const String _activeResidKey = 'cloud_backup_active_resid';
  static const String _activeEncryptedIdKey =
      'cloud_backup_active_encrypted_id';
  static const Duration _debounce = Duration(seconds: 10);

  final _logger = AppLogger.instance;
  final SecureStorageHelper _secureStorage;
  final AppCookieManager _cookieManager;
  final CloudiskService _cloudisk;
  final core.CloudiskBackupGateway? _backupGateway;
  CloudSessionReloginCallback? _onRelogin;
  CloudBackupSerializer _serializer;
  Timer? _debounceTimer;
  bool _running = false;
  bool _requeued = false;
  bool _refreshingAuth = false;

  /// 现代轨文件名（严格去除无意义槽位字母 b，直接携带时间戳）。
  static String buildModernFileName([DateTime? time]) {
    final t = time ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp = '${t.year}${two(t.month)}${two(t.day)}-'
        '${two(t.hour)}${two(t.minute)}${two(t.second)}';
    return '$modernFilePrefix$stamp.json';
  }

  /// 解析现代轨备份文件名 → (stamp)，不匹配返回 null。
  static ({String stamp})? parseModernFileName(String name) {
    final m = RegExp(
      '^${RegExp.escape(modernFilePrefix)}(\\d{8}-\\d{6})\\.json\$',
    ).firstMatch(name);
    if (m == null) return null;
    return (stamp: m.group(1)!);
  }

  /// 兼容轨文件名：维持老版 main 规范（slot 为 a/b，新备份固定使用 'b'）。
  static String buildFileName([String slot = fixedSlot, DateTime? time]) {
    final t = time ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp = '${t.year}${two(t.month)}${two(t.day)}-'
        '${two(t.hour)}${two(t.minute)}${two(t.second)}';
    return '$filePrefix$slot-$stamp.json';
  }

  /// 解析兼容轨备份文件名 → (slot, stamp)，不匹配返回 null。
  static ({String slot, String stamp})? parseFileName(String name) {
    final m = RegExp(
      '^${RegExp.escape(filePrefix)}([ab])-(\\d{8}-\\d{6})\\.json\$',
    ).firstMatch(name);
    if (m == null) return null;
    return (slot: m.group(1)!, stamp: m.group(2)!);
  }

  /// 目标槽位：固定为 b，兼容历史调用。
  static String pickTargetSlot([String? activeSlot]) => fixedSlot;

  /// 从目录条目中挑出最新的现代备份文件（按 stamp 字典序即时间序）。
  static Map<String, String>? pickLatestModernBackupEntry(
    List<Map<String, dynamic>> entries,
  ) {
    Map<String, String>? best;
    for (final e in entries) {
      final name = e['name']?.toString() ?? '';
      final parsed = parseModernFileName(name);
      if (parsed == null) continue;
      final resid = e['id']?.toString() ?? '';
      final encryptedId = e['encryptedId']?.toString() ?? '';
      if (resid.isEmpty || encryptedId.isEmpty) continue;
      if (best == null || parsed.stamp.compareTo(best['stamp']!) > 0) {
        best = {
          'resid': resid,
          'encryptedId': encryptedId,
          'puid': e['puid']?.toString() ?? '',
          'name': name,
          'stamp': parsed.stamp,
        };
      }
    }
    return best;
  }

  /// 从目录条目中挑出最新的兼容备份文件（按 stamp 字典序即时间序）。
  /// 忽略非备份文件；无备份返回 null。
  static Map<String, String>? pickLatestBackupEntry(
    List<Map<String, dynamic>> entries,
  ) {
    Map<String, String>? best;
    for (final e in entries) {
      final name = e['name']?.toString() ?? '';
      final parsed = parseFileName(name);
      if (parsed == null) continue;
      final resid = e['id']?.toString() ?? '';
      final encryptedId = e['encryptedId']?.toString() ?? '';
      if (resid.isEmpty || encryptedId.isEmpty) continue;
      if (best == null || parsed.stamp.compareTo(best['stamp']!) > 0) {
        best = {
          'resid': resid,
          'encryptedId': encryptedId,
          'puid': e['puid']?.toString() ?? '',
          'name': name,
          'slot': parsed.slot,
          'stamp': parsed.stamp,
        };
      }
    }
    return best;
  }

  /// 从目录条目中挑出需删除的现代备份 resid（严格保留包含本次 [keepResid] 在内的最新 [keepCount] 份）。
  static List<Map<String, String>> pickStaleModernEntries(
    List<Map<String, dynamic>> entries,
    String keepResid, {
    int keepCount = defaultKeepCount,
  }) {
    final valid = <({String resid, String encryptedId, String puid, String stamp})>[];
    for (final e in entries) {
      final name = e['name']?.toString() ?? '';
      final parsed = parseModernFileName(name);
      if (parsed == null) continue;
      final resid = e['id']?.toString() ?? '';
      final encryptedId = e['encryptedId']?.toString() ?? '';
      if (resid.isEmpty || encryptedId.isEmpty) continue;
      valid.add((
        resid: resid,
        encryptedId: encryptedId,
        puid: e['puid']?.toString() ?? '',
        stamp: parsed.stamp,
      ));
    }

    valid.sort((a, b) => b.stamp.compareTo(a.stamp));

    final keptResids = <String>{};
    if (keepResid.isNotEmpty && valid.any((v) => v.resid == keepResid)) {
      keptResids.add(keepResid);
    }

    for (final item in valid) {
      if (keptResids.length >= keepCount) break;
      keptResids.add(item.resid);
    }

    final stale = <Map<String, String>>[];
    for (final item in valid) {
      if (!keptResids.contains(item.resid) && item.resid != keepResid) {
        stale.add({
          'resid': item.resid,
          'encryptedId': item.encryptedId,
          'puid': item.puid,
        });
      }
    }
    return stale;
  }

  /// 从目录条目中挑出需删除的兼容备份 resid（严格保留包含本次 [keepResid] 在内的最新 [keepCount] 份）。
  static List<Map<String, String>> pickStaleEntries(
    List<Map<String, dynamic>> entries,
    String keepResid, {
    int keepCount = defaultKeepCount,
  }) {
    final valid = <({String resid, String encryptedId, String puid, String stamp})>[];
    for (final e in entries) {
      final name = e['name']?.toString() ?? '';
      final parsed = parseFileName(name);
      if (parsed == null) continue;
      final resid = e['id']?.toString() ?? '';
      final encryptedId = e['encryptedId']?.toString() ?? '';
      if (resid.isEmpty || encryptedId.isEmpty) continue;
      valid.add((
        resid: resid,
        encryptedId: encryptedId,
        puid: e['puid']?.toString() ?? '',
        stamp: parsed.stamp,
      ));
    }

    valid.sort((a, b) => b.stamp.compareTo(a.stamp));

    final keptResids = <String>{};
    if (keepResid.isNotEmpty && valid.any((v) => v.resid == keepResid)) {
      keptResids.add(keepResid);
    }

    for (final item in valid) {
      if (keptResids.length >= keepCount) break;
      keptResids.add(item.resid);
    }

    final stale = <Map<String, String>>[];
    for (final item in valid) {
      if (!keptResids.contains(item.resid) && item.resid != keepResid) {
        stale.add({
          'resid': item.resid,
          'encryptedId': item.encryptedId,
          'puid': item.puid,
        });
      }
    }
    return stale;
  }

  /// 当老版设备产生较新的兼容快照时，将现代全量数据与老版的较新通用修改进行智能合并
  static Map<String, dynamic> mergeModernWithLegacy(
    Map<String, dynamic> modern,
    Map<String, dynamic> legacy, {
    String modernFormat = 'chilleast-modern',
  }) {
    final merged = core.CloudiskBackupRules.merge(modern, legacy);
    merged['format'] = modernFormat;
    return merged;
  }

  static const String _dirtyStorageKey = 'cloud_backup_is_dirty';
  static const String _lastHashKey = 'cloud_backup_last_hash';
  static const String _lastStampKey = 'cloud_backup_last_stamp';
  static const String _syncedBaseFileName = 'last_synced_base.json';
  int _sessionGeneration = 0;

  Future<File?> _syncedBaseFile() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      return File('${dir.path}/$_syncedBaseFileName');
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> _loadSyncedBase() async {
    try {
      final file = await _syncedBaseFile();
      if (file == null) return null;
      final decoded = await AtomicStorageHelper.readJsonWithRecovery(
        file,
        logTag: 'CloudBackupManager',
      );
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry<String, dynamic>('$k', v));
      }
    } catch (_) {}
    return null;
  }

  Future<void> _saveSyncedBase(Map<String, dynamic> backup) async {
    try {
      final file = await _syncedBaseFile();
      if (file == null) return;
      await AtomicStorageHelper.atomicWriteString(file, jsonEncode(backup));
    } catch (e) {
      _logger.w('☁️ Save synced base failed: $e');
    }
  }

  Future<void> _clearSyncedBase() async {
    try {
      final file = await _syncedBaseFile();
      if (file != null && await file.exists()) {
        await file.delete();
      }
      final bak = file == null ? null : File('${file.path}.bak');
      if (bak != null && await bak.exists()) {
        await bak.delete();
      }
    } catch (_) {}
  }

  /// 将上一份 base 中的未过期 deletedRecords 附着到本次导出的 localData 上，
  /// 防止仅本地构造快照时丢失软删除标记。
  Map<String, dynamic> _attachBaseTombstones(
    Map<String, dynamic> localDataDoc,
    Map<String, dynamic>? baseDoc,
  ) {
    if (baseDoc == null) return localDataDoc;
    final baseLocal = baseDoc['localData'];
    if (baseLocal is! Map || baseLocal['deletedRecords'] == null) {
      return localDataDoc;
    }
    final localData = localDataDoc['localData'] is Map
        ? Map<String, dynamic>.from(localDataDoc['localData'] as Map)
        : <String, dynamic>{};
    localData.putIfAbsent('deletedRecords', () => baseLocal['deletedRecords']);
    return Map<String, dynamic>.from(localDataDoc)..['localData'] = localData;
  }

  /// 本地数据有更改时调用（各存储落盘点）。去抖 10s 后同步一次。
  void markDirty() {
    _debounceTimer?.cancel();
    SharedPreferences.getInstance().then((p) {
      p.setBool(_dirtyStorageKey, true);
    }).catchError((_) {});
    _debounceTimer = Timer(_debounce, () => syncNow());
  }

  /// 立即同步一次（开关关闭或无本地变更时直接跳过，除非 force）。
  Future<bool> syncNow({bool force = false}) async {
    if (_running) {
      _requeued = true;
      return false;
    }
    _running = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!force && (prefs.getBool(toggleKey) ?? false) == false) return false;
      if (!force && (prefs.getBool(_dirtyStorageKey) ?? false) == false) {
        return false;
      }
      // 未登录（无保存凭证）则不同步，静默跳过
      if (!await _secureStorage.hasCredentials()) return false;

      try {
        return await _doSync(prefs, force: force);
      } on CloudiskAuthException {
        // 超星会话过期：portal/index 的 Chaoxing Cookie 已失效。
        // HttpLoginService.login 本就是 portal/login→login6→index 全链路，
        // 重登一次即可重新签发 .chaoxing.com 10 件套，无需额外“绑定”请求。
        _cloudisk.invalidateSession();
        if (await _refreshChaoxingSession()) {
          _cloudisk.invalidateSession();
          try {
            return await _doSync(prefs, force: force);
          } on CloudiskAuthException {
            _cloudisk.invalidateSession();
            return false;
          }
        }
        return false;
      }
    } catch (e) {
      _logger.w('☁️ Cloud backup sync failed: $e');
      return false;
    } finally {
      _running = false;
      if (_requeued) {
        _requeued = false;
        markDirty();
      }
    }
  }

  /// 读取已看过的引导版本号。
  Future<int> getLastSeenGuideVersion(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(key) ?? 0;
  }

  /// 记录用户已完成/跳过引导，并保存当前引导版本号。
  Future<void> markOnboardingGuideSeen({
    required String versionKey,
    required int version,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(promptDecidedKey, true);
    await prefs.setInt(versionKey, version);
  }

  /// 退出登录时重置：取消待同步任务并清除云端备份定位
  ///（槽位/resid/开关），避免下个账号复用上个账号的云盘位置。
  /// 下次登录后开关保持默认关闭，由用户手动开启。
  Future<void> resetOnLogout() async {
    _sessionGeneration++;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _running = false;
    _requeued = false;
    _cloudisk.invalidateSession();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(toggleKey);
      await prefs.remove(promptDecidedKey);
      await prefs.remove(_activeSlotKey);
      await prefs.remove(_activeResidKey);
      await prefs.remove(_activeEncryptedIdKey);
      await prefs.remove(_dirtyStorageKey);
      await prefs.remove(_lastHashKey);
      await prefs.remove(_lastStampKey);
      await _clearSyncedBase();
      await _serializer.clearUnknownFields();
    } catch (e) {
      _logger.w('☁️ Cloud backup logout reset failed: $e');
    }
  }

  /// 超星会话过期时用保存的凭证静默重登，把新 Cookie 发布到共享 Jar。
  /// 同一时间只跑一份，避免和前台登录打架。
  Future<bool> _refreshChaoxingSession() async {
    if (_refreshingAuth) return false;
    _refreshingAuth = true;
    final currentGen = _sessionGeneration;
    try {
      final snapshot = await _secureStorage.readAuthSnapshot();
      final u = snapshot.username;
      final p = snapshot.password;
      if (u == null || u.isEmpty || p == null || p.isEmpty) return false;
      final relogin = _onRelogin;
      if (relogin == null) {
        _logger.w('☁️ Silent re-login skipped: no relogin callback configured');
        return false;
      }
      _logger.i('☁️ Chaoxing session expired, silent re-login…');
      final cookies = await relogin(u, p);

      // 校验世代与用户，若登出或换号则丢弃旧 Cookie，避免覆盖新会话
      final latestSnapshot = await _secureStorage.readAuthSnapshot();
      if (_sessionGeneration != currentGen || latestSnapshot.username != u) {
        _logger.w('☁️ Silent re-login aborted: session generation mismatch or logged out');
        return false;
      }

      await _cookieManager.saveHttpLoginCookies(cookies);
      _logger.i('☁️ Silent re-login ok, cookies refreshed');
      return true;
    } catch (e) {
      _logger.w('☁️ Silent re-login failed: $e');
      return false;
    } finally {
      _refreshingAuth = false;
    }
  }

  /// 应用启动并在静默登录后拉取云端最新备份。
  /// 若本地有未同步的离线修改（dirty），先在内存中三路合并后再落盘并推上云端；
  /// 若本地无离线修改，则拉取云端最新备份写回本地并刷新 base 快照。
  Future<Map<String, dynamic>?> pullLatestOnStartup() async {
    if (_running) {
      return null;
    }
    _running = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if ((prefs.getBool(toggleKey) ?? false) == false) return null;
      if (!await _secureStorage.hasCredentials()) return null;

      return await _runWithAuthRetry(
        () => _pullWithDirtyCheck(prefs),
      );
    } catch (e) {
      _logger.w('☁️ Cloud backup startup pull failed: $e');
      return null;
    } finally {
      _running = false;
      if (_requeued) {
        _requeued = false;
        markDirty();
      }
    }
  }

  /// 前台恢复时的轻量更新检查：先 `peekLatestBackup()`（仅 1 次列目录），
  /// 仅当远端最新 stamp 严格大于本地已同步 stamp 时才拉取并三路合并。
  Future<Map<String, dynamic>?> pullIfRemoteNewer() async {
    if (_running) return null;
    final gateway = _backupGateway;
    if (gateway == null) return null;
    _running = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if ((prefs.getBool(toggleKey) ?? false) == false) return null;
      if (!await _secureStorage.hasCredentials()) return null;

      return await _runWithAuthRetry(() async {
        final lastStamp = prefs.getString(_lastStampKey);
        final core.CloudiskBackupArbitration? arb;
        try {
          arb = await gateway.peekLatestBackup();
        } on core.SessionExpiredException catch (e) {
          throw CloudiskAuthException(e.message);
        }
        if (arb == null) return null;
        if (lastStamp != null &&
            lastStamp.isNotEmpty &&
            arb.latestStamp.compareTo(lastStamp) <= 0) {
          return null;
        }
        return _pullWithDirtyCheck(prefs);
      });
    } catch (e) {
      _logger.w('☁️ Cloud backup resume check failed: $e');
      return null;
    } finally {
      _running = false;
      if (_requeued) {
        _requeued = false;
        markDirty();
      }
    }
  }

  Future<T?> _runWithAuthRetry<T>(Future<T?> Function() action) async {
    try {
      return await action();
    } on CloudiskAuthException {
      _cloudisk.invalidateSession();
      if (await _refreshChaoxingSession()) {
        _cloudisk.invalidateSession();
        try {
          return await action();
        } on CloudiskAuthException {
          _cloudisk.invalidateSession();
          return null;
        }
      }
      return null;
    }
  }

  Future<Map<String, dynamic>?> _pullWithDirtyCheck(
    SharedPreferences prefs,
  ) async {
    final isDirty = prefs.getBool(_dirtyStorageKey) ?? false;
    if (!isDirty) {
      return _pullAndApply(prefs);
    }

    // 本地存在离线修改：先构建本地快照，再拉取远端做三路合并，避免先覆盖丢失离线修改
    final currentGen = _sessionGeneration;
    final base = await _loadSyncedBase();
    final rawLocal = await _serializer.buildBackupData(
      format: _serializer.modernBackupFormat,
    );
    final local = _attachBaseTombstones(rawLocal, base);
    final fetched = await _fetchRemoteBackup();

    if (_sessionGeneration != currentGen) {
      _logger.w('☁️ Pull merge aborted: session generation changed');
      return null;
    }

    if (fetched == null) {
      _logger.i('☁️ Local offline edits detected with no cloud backup, pushing...');
      await _doSync(prefs, force: true, preBuiltModernData: local);
      return null;
    }

    final merged = core.CloudiskBackupRules.threeWayMerge(
      base: base ?? const <String, dynamic>{},
      local: local,
      remote: fetched.backup,
      modernFormat: _serializer.modernBackupFormat,
      hasBase: base != null,
    );

    await _serializer.applyBackupData(merged);
    if (_sessionGeneration != currentGen) return null;

    await _saveSyncedBase(merged);
    await prefs.setString(_activeSlotKey, fetched.slot);
    await prefs.setString(_activeResidKey, fetched.resid);
    await prefs.setString(_activeEncryptedIdKey, fetched.encryptedId);
    if (fetched.stamp.isNotEmpty) {
      await prefs.setString(_lastStampKey, fetched.stamp);
    }

    _logger.i('☁️ Local offline edits 3-way merged, syncing to cloud...');
    await _doSync(prefs, force: true, preBuiltModernData: merged);
    return merged;
  }

  /// 开启开关时的首次同步：云上有备份就拉最新覆盖本地，
  /// 云上没有才把本地推上去。调用方在 pulled 时需刷新各 Provider。
  Future<InitialSyncResult> initialSync() async {
    if (_running) {
      _requeued = true;
      return const InitialSyncResult(InitialSyncOutcome.failed);
    }
    _running = true;
    try {
      if (!await _secureStorage.hasCredentials()) {
        return const InitialSyncResult(InitialSyncOutcome.failed);
      }
      final prefs = await SharedPreferences.getInstance();
      try {
        return await _pullOrPush(prefs);
      } on CloudiskAuthException {
        _cloudisk.invalidateSession();
        if (await _refreshChaoxingSession()) {
          _cloudisk.invalidateSession();
          try {
            return await _pullOrPush(prefs);
          } on CloudiskAuthException {
            _cloudisk.invalidateSession();
            return const InitialSyncResult(InitialSyncOutcome.failed);
          }
        }
        return const InitialSyncResult(InitialSyncOutcome.failed);
      }
    } catch (e) {
      _logger.w('☁️ Cloud backup initial sync failed: $e');
      return const InitialSyncResult(InitialSyncOutcome.failed);
    } finally {
      _running = false;
      if (_requeued) {
        _requeued = false;
        markDirty();
      }
    }
  }

  /// 先找云端最新备份：有则下载合并/覆盖本地，无则本地推上。
  Future<InitialSyncResult> _pullOrPush(SharedPreferences prefs) async {
    final pulled = await _pullWithDirtyCheck(prefs);
    if (pulled != null) {
      return InitialSyncResult(InitialSyncOutcome.pulled, pulled);
    }
    final isDirty = prefs.getBool(_dirtyStorageKey) ?? false;
    if (!isDirty) {
      final ok = await _doSync(prefs, force: true);
      return InitialSyncResult(
          ok ? InitialSyncOutcome.pushed : InitialSyncOutcome.failed);
    }
    return const InitialSyncResult(InitialSyncOutcome.pushed);
  }

  Future<
      ({
        Map<String, dynamic> backup,
        String slot,
        String resid,
        String encryptedId,
        String stamp,
      })?> _fetchRemoteBackup() async {
    final gateway = _backupGateway;
    if (gateway != null) {
      final core.LoadedCloudiskBackup loaded;
      try {
        loaded = await gateway.readLatestBackup();
      } on core.CloudiskBackupNotFoundException {
        return null;
      } on core.SessionExpiredException catch (e) {
        throw CloudiskAuthException(e.message);
      }
      final backup = _serializer.parseBackupJson(jsonEncode(loaded.backup));
      final stamp = loaded.legacyStamp != null &&
              loaded.legacyStamp!.compareTo(loaded.stamp) > 0
          ? loaded.legacyStamp!
          : loaded.stamp;
      _logger.i(
        '☁️ Cloud backup fetched via CloudiskBackupGateway '
        '(branch=${loaded.branch.wireName}, file=${loaded.entry.name})',
      );
      return (
        backup: backup,
        slot: loaded.slot,
        resid: loaded.entry.id,
        encryptedId: loaded.entry.encryptedId,
        stamp: stamp,
      );
    }

    final session = await _cloudisk.ensureSession();
    final scan = await _findLatestBackups(session);
    final modernEntry = scan.modern;
    final legacyEntry = scan.legacy;

    if (modernEntry == null && legacyEntry == null) return null;

    Map<String, dynamic> backup;
    String activeSlot = fixedSlot;
    String activeResid = '';
    String activeEncryptedId = '';
    String stamp = '';

    if (modernEntry != null &&
        (legacyEntry == null ||
            modernEntry['stamp']!.compareTo(legacyEntry['stamp']!) >= 0)) {
      final bytes = await _cloudisk.downloadBytes(
        resid: modernEntry['resid']!,
        encryptedId: modernEntry['encryptedId']!,
        puid: modernEntry['puid']!.isNotEmpty
            ? modernEntry['puid']!
            : session.puid,
        folderId: session.rootDirId,
      );
      backup = _serializer.parseBackupJson(utf8.decode(bytes));
      activeResid = modernEntry['resid']!;
      activeEncryptedId = modernEntry['encryptedId']!;
      stamp = modernEntry['stamp'] ?? '';
      _logger.i('☁️ Modern cloud backup pulled: ${modernEntry['name']}');
    } else if (legacyEntry != null && modernEntry == null) {
      final bytes = await _cloudisk.downloadBytes(
        resid: legacyEntry['resid']!,
        encryptedId: legacyEntry['encryptedId']!,
        puid: legacyEntry['puid']!.isNotEmpty
            ? legacyEntry['puid']!
            : session.puid,
        folderId: session.rootDirId,
      );
      backup = _serializer.parseBackupJson(utf8.decode(bytes));
      activeSlot = legacyEntry['slot']!;
      activeResid = legacyEntry['resid']!;
      activeEncryptedId = legacyEntry['encryptedId']!;
      stamp = legacyEntry['stamp'] ?? '';
      _logger.i(
          '☁️ Legacy backup pulled (upgrading to modern): ${legacyEntry['name']}');
    } else {
      final modernBytes = await _cloudisk.downloadBytes(
        resid: modernEntry!['resid']!,
        encryptedId: modernEntry['encryptedId']!,
        puid: modernEntry['puid']!.isNotEmpty
            ? modernEntry['puid']!
            : session.puid,
        folderId: session.rootDirId,
      );
      final legacyBytes = await _cloudisk.downloadBytes(
        resid: legacyEntry!['resid']!,
        encryptedId: legacyEntry['encryptedId']!,
        puid: legacyEntry['puid']!.isNotEmpty
            ? legacyEntry['puid']!
            : session.puid,
        folderId: session.rootDirId,
      );
      final modernJson =
          _serializer.parseBackupJson(utf8.decode(modernBytes));
      final legacyJson =
          _serializer.parseBackupJson(utf8.decode(legacyBytes));
      backup = mergeModernWithLegacy(
        modernJson,
        legacyJson,
        modernFormat: _serializer.modernBackupFormat,
      );
      activeResid = modernEntry['resid']!;
      activeEncryptedId = modernEntry['encryptedId']!;
      stamp = legacyEntry['stamp'] ?? modernEntry['stamp'] ?? '';
      _logger.i('☁️ Merged modern backup with newer legacy backup');
    }

    return (
      backup: backup,
      slot: activeSlot,
      resid: activeResid,
      encryptedId: activeEncryptedId,
      stamp: stamp,
    );
  }

  /// 下载云端最新备份并写回本地。若云端无备份返回 null。
  Future<Map<String, dynamic>?> _pullAndApply(SharedPreferences prefs) async {
    final currentGen = _sessionGeneration;
    final fetched = await _fetchRemoteBackup();
    if (fetched == null) return null;

    if (_sessionGeneration != currentGen) {
      _logger.w('☁️ Pull backup aborted: session generation changed');
      return null;
    }

    await _serializer.applyBackupData(fetched.backup);
    if (_sessionGeneration != currentGen) {
      return null;
    }

    await _saveSyncedBase(fetched.backup);
    await prefs.setString(_activeSlotKey, fetched.slot);
    await prefs.setString(_activeResidKey, fetched.resid);
    await prefs.setString(_activeEncryptedIdKey, fetched.encryptedId);
    await prefs.setString(
      _lastHashKey,
      core.CloudiskBackupRules.computeContentHash(fetched.backup),
    );
    if (fetched.stamp.isNotEmpty) {
      await prefs.setString(_lastStampKey, fetched.stamp);
    }
    return fetched.backup;
  }

  /// 翻页检索云端最新的现代备份与兼容备份（最多 5 页）。
  Future<({Map<String, String>? modern, Map<String, String>? legacy})>
      _findLatestBackups(
    CloudiskSession session,
  ) async {
    Map<String, String>? bestModern;
    Map<String, String>? bestLegacy;
    var page = 1;
    const size = 60;
    for (var i = 0; i < 5; i++) {
      final result =
          await _cloudisk.listRes(parentId: session.rootDirId, page: page);
      final modernCandidate = pickLatestModernBackupEntry(result.entries);
      if (modernCandidate != null &&
          (bestModern == null ||
              modernCandidate['stamp']!.compareTo(bestModern['stamp']!) > 0)) {
        bestModern = modernCandidate;
      }
      final legacyCandidate = pickLatestBackupEntry(result.entries);
      if (legacyCandidate != null &&
          (bestLegacy == null ||
              legacyCandidate['stamp']!.compareTo(bestLegacy['stamp']!) > 0)) {
        bestLegacy = legacyCandidate;
      }
      if (result.entries.length >= result.totalCount ||
          result.entries.length < size) {
        break;
      }
      page++;
    }
    return (modern: bestModern, legacy: bestLegacy);
  }

  Future<bool> _doSync(
    SharedPreferences prefs, {
    bool force = false,
    Map<String, dynamic>? preBuiltModernData,
  }) async {
    final currentGen = _sessionGeneration;
    final now = DateTime.now();

    final base = preBuiltModernData == null ? await _loadSyncedBase() : null;

    // 1. 现代轨（全量数据，format: 'chilleast-modern'）
    var modernData = preBuiltModernData ??
        _attachBaseTombstones(
          await _serializer.buildBackupData(
            format: _serializer.modernBackupFormat,
          ),
          base,
        );

    // 上传前完整性回环反序列化预检
    var modernBytes = utf8.encode(const JsonEncoder().convert(modernData));
    try {
      final decoded = jsonDecode(utf8.decode(modernBytes));
      if (decoded is! Map<String, dynamic> ||
          decoded['format'] != _serializer.modernBackupFormat) {
        throw const FormatException('备份完整性校验失败：缺少合法 modern format 标识');
      }
    } catch (e) {
      _logger.e('☁️ Cloud modern backup pre-upload integrity check failed: $e');
      return false;
    }

    // 内容哈希去重：若规范化内容与上次一致，跳过无意义的重复上传
    var contentHash = core.CloudiskBackupRules.computeContentHash(modernData);
    if (!force &&
        preBuiltModernData == null &&
        contentHash == prefs.getString(_lastHashKey)) {
      await prefs.remove(_dirtyStorageKey);
      _logger.i('☁️ Cloud backup skipped: content hash unchanged');
      return true;
    }

    final gateway = _backupGateway;
    if (gateway != null) {
      // 写前乐观冲突检测：若云端已有更新快照，先拉取做三路合并再上传
      final lastStamp = prefs.getString(_lastStampKey);
      if (preBuiltModernData == null &&
          lastStamp != null &&
          lastStamp.isNotEmpty) {
        try {
          final arb = await gateway.peekLatestBackup();
          if (arb != null && arb.latestStamp.compareTo(lastStamp) > 0) {
            _logger.i(
              '☁️ Remote backup (${arb.latestStamp}) is newer than local '
              'base ($lastStamp), merging before push...',
            );
            final remoteLoaded = await gateway.readLatestBackup();
            if (_sessionGeneration != currentGen) return false;
            modernData = core.CloudiskBackupRules.threeWayMerge(
              base: base ?? const <String, dynamic>{},
              local: modernData,
              remote: remoteLoaded.backup,
              modernFormat: _serializer.modernBackupFormat,
              now: now,
              hasBase: base != null,
            );
            await _serializer.applyBackupData(modernData);
            if (_sessionGeneration != currentGen) return false;
            contentHash =
                core.CloudiskBackupRules.computeContentHash(modernData);
          }
        } on core.SessionExpiredException catch (e) {
          throw CloudiskAuthException(e.message);
        } on core.CloudiskBackupNotFoundException {
          // ignore
        }
      }

      final core.WrittenCloudiskBackup modernWritten;
      try {
        modernWritten = await gateway.writeBackup(modernData, timestamp: now);
      } on core.SessionExpiredException catch (e) {
        throw CloudiskAuthException(e.message);
      }

      if (_sessionGeneration != currentGen) {
        _logger.w('☁️ Sync backup aborted: session generation changed');
        return false;
      }

      try {
        final legacyData = await _serializer.buildBackupData(
          format: _serializer.legacyBackupFormat,
        );
        await gateway.writeBackup(
          legacyData,
          previousSlot: prefs.getString(_activeSlotKey),
          timestamp: now,
        );
      } on core.SessionExpiredException catch (e) {
        throw CloudiskAuthException(e.message);
      } catch (e) {
        _logger.w('☁️ Legacy mirror sync failed: $e');
      }

      if (_sessionGeneration != currentGen) {
        return false;
      }

      await _saveSyncedBase(modernData);
      await prefs.setString(_activeSlotKey, fixedSlot);
      await prefs.setString(_activeResidKey, modernWritten.resid);
      await prefs.setString(_activeEncryptedIdKey, modernWritten.encryptedId);
      await prefs.setString(_lastHashKey, contentHash);
      final writtenStamp =
          core.CloudiskBackupRules.parseFileName(modernWritten.filename)
                  ?.stamp ??
              core.CloudiskBackupRules.buildStamp(now);
      await prefs.setString(_lastStampKey, writtenStamp);
      await prefs.remove(_dirtyStorageKey);
      _logger.i(
        '☁️ Dual cloud backup synced via CloudiskBackupGateway: '
        '${modernWritten.filename}',
      );
      return true;
    }

    final session = await _cloudisk.ensureSession();
    final modernFilename = buildModernFileName(now);

    final modernUploaded = await _cloudisk.uploadJson(
      folderId: session.rootDirId,
      filename: modernFilename,
      bytes: modernBytes,
    );
    final modernResid = modernUploaded['resid'].toString();

    if (_sessionGeneration != currentGen) {
      _logger.w('☁️ Sync backup aborted: session generation changed');
      return false;
    }

    // 2. 兼容轨（format: 'chilleast-backup'，供 main 1.0.12 消费）
    String? legacyResid;
    try {
      final legacyData = await _serializer.buildBackupData(
        format: _serializer.legacyBackupFormat,
      );
      final legacyBytes = utf8.encode(const JsonEncoder().convert(legacyData));
      final legacyFilename = buildFileName(fixedSlot, now);
      final legacyUploaded = await _cloudisk.uploadJson(
        folderId: session.rootDirId,
        filename: legacyFilename,
        bytes: legacyBytes,
      );
      legacyResid = legacyUploaded['resid']?.toString();
    } catch (e) {
      _logger.w('☁️ Legacy mirror sync failed: $e');
    }

    if (_sessionGeneration != currentGen) {
      return false;
    }

    // 3. 独立收敛清理两轨，各自严格滚动保留最新 3 份
    await _pruneDualTracks(
      session,
      keepModernResid: modernResid,
      keepLegacyResid: legacyResid,
      keepCount: defaultKeepCount,
    );

    if (_sessionGeneration != currentGen) {
      return false;
    }

    await _saveSyncedBase(modernData);
    await prefs.setString(_activeSlotKey, fixedSlot);
    await prefs.setString(_activeResidKey, modernResid);
    await prefs.setString(_activeEncryptedIdKey,
        modernUploaded['encryptedId']?.toString() ?? '');
    await prefs.setString(_lastHashKey, contentHash);
    final fallbackStamp = parseModernFileName(modernFilename)?.stamp ?? '';
    if (fallbackStamp.isNotEmpty) {
      await prefs.setString(_lastStampKey, fallbackStamp);
    }
    await prefs.remove(_dirtyStorageKey);
    _logger.i('☁️ Dual cloud backup synced: $modernFilename');
    return true;
  }

  Future<void> _pruneDualTracks(
    CloudiskSession session, {
    required String keepModernResid,
    String? keepLegacyResid,
    int keepCount = defaultKeepCount,
  }) async {
    final allEntries = <Map<String, dynamic>>[];
    var page = 1;
    const size = 60;
    for (var i = 0; i < 5; i++) {
      final result =
          await _cloudisk.listRes(parentId: session.rootDirId, page: page);
      allEntries.addAll(result.entries);
      if (result.entries.length >= result.totalCount ||
          result.entries.length < size) {
        break;
      }
      page++;
    }

    // 1. 清理现代轨（超过 3 份的旧文件）
    final staleModern = pickStaleModernEntries(allEntries, keepModernResid,
        keepCount: keepCount);
    for (final s in staleModern) {
      if (s['encryptedId']!.isEmpty) continue;
      try {
        await _cloudisk.deleteRes(
          resid: s['resid']!,
          encryptedId: s['encryptedId']!,
          puid: s['puid']!.isNotEmpty ? s['puid']! : session.puid,
        );
      } catch (e) {
        _logger.w('☁️ Prune modern backup ${s['resid']} failed: $e');
      }
    }

    // 2. 清理兼容轨（超过 3 份的旧文件）
    if (keepLegacyResid != null) {
      final staleLegacy = pickStaleEntries(allEntries, keepLegacyResid,
          keepCount: keepCount);
      for (final s in staleLegacy) {
        if (s['encryptedId']!.isEmpty) continue;
        try {
          await _cloudisk.deleteRes(
            resid: s['resid']!,
            encryptedId: s['encryptedId']!,
            puid: s['puid']!.isNotEmpty ? s['puid']! : session.puid,
          );
        } catch (e) {
          _logger.w('☁️ Prune legacy backup ${s['resid']} failed: $e');
        }
      }
    }

    // 3. 清理已废弃的旧 sidecar 孤儿文件（如果存在）
    for (final e in allEntries) {
      final name = e['name']?.toString() ?? '';
      if (name == 'chilleast-sidecar-v2.json') {
        final resid = e['id']?.toString() ?? '';
        final encryptedId = e['encryptedId']?.toString() ?? '';
        if (resid.isNotEmpty && encryptedId.isNotEmpty) {
          try {
            await _cloudisk.deleteRes(
              resid: resid,
              encryptedId: encryptedId,
              puid: e['puid']?.toString() ?? session.puid,
            );
          } catch (_) {}
        }
      }
    }
  }
}
