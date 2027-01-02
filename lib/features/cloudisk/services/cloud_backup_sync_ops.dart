part of 'cloud_backup_manager.dart';

extension _CloudBackupSyncOps on CloudBackupManager {
  Future<Map<String, dynamic>?> _pullWithDirtyCheck(
    SharedPreferences prefs,
  ) async {
    final isDirty = prefs.getBool(CloudBackupManager._dirtyStorageKey) ?? false;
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
      _logger.i(
        '☁️ Local offline edits detected with no cloud backup, pushing...',
      );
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
    await prefs.setString(CloudBackupManager._activeSlotKey, fetched.slot);
    await prefs.setString(CloudBackupManager._activeResidKey, fetched.resid);
    await prefs.setString(
      CloudBackupManager._activeEncryptedIdKey,
      fetched.encryptedId,
    );
    if (fetched.stamp.isNotEmpty) {
      await prefs.setString(CloudBackupManager._lastStampKey, fetched.stamp);
    }

    _logger.i('☁️ Local offline edits 3-way merged, syncing to cloud...');
    await _doSync(prefs, force: true, preBuiltModernData: merged);
    return merged;
  }

  /// 先找云端最新备份：有则下载合并/覆盖本地，无则本地推上。
  Future<InitialSyncResult> _pullOrPush(SharedPreferences prefs) async {
    final pulled = await _pullWithDirtyCheck(prefs);
    if (pulled != null) {
      return InitialSyncResult(InitialSyncOutcome.pulled, pulled);
    }
    final isDirty = prefs.getBool(CloudBackupManager._dirtyStorageKey) ?? false;
    if (!isDirty) {
      final ok = await _doSync(prefs, force: true);
      return InitialSyncResult(
        ok ? InitialSyncOutcome.pushed : InitialSyncOutcome.failed,
      );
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

    return CloudBackupLegacyTransport(
      cloudisk: _cloudisk,
      serializer: _serializer,
      logger: _logger,
    ).fetchRemoteBackup();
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
    await prefs.setString(CloudBackupManager._activeSlotKey, fetched.slot);
    await prefs.setString(CloudBackupManager._activeResidKey, fetched.resid);
    await prefs.setString(
      CloudBackupManager._activeEncryptedIdKey,
      fetched.encryptedId,
    );
    await prefs.setString(
      CloudBackupManager._lastHashKey,
      core.CloudiskBackupRules.computeContentHash(fetched.backup),
    );
    if (fetched.stamp.isNotEmpty) {
      await prefs.setString(CloudBackupManager._lastStampKey, fetched.stamp);
    }
    return fetched.backup;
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
    final modernBytes = utf8.encode(const JsonEncoder().convert(modernData));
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
        contentHash == prefs.getString(CloudBackupManager._lastHashKey)) {
      await prefs.remove(CloudBackupManager._dirtyStorageKey);
      _logger.i('☁️ Cloud backup skipped: content hash unchanged');
      return true;
    }

    final gateway = _backupGateway;
    if (gateway != null) {
      // 写前乐观冲突检测：若云端已有更新快照，先拉取做三路合并再上传
      final lastStamp = prefs.getString(CloudBackupManager._lastStampKey);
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
          previousSlot: prefs.getString(CloudBackupManager._activeSlotKey),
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
      await prefs.setString(
        CloudBackupManager._activeSlotKey,
        CloudBackupManager.fixedSlot,
      );
      await prefs.setString(
        CloudBackupManager._activeResidKey,
        modernWritten.resid,
      );
      await prefs.setString(
        CloudBackupManager._activeEncryptedIdKey,
        modernWritten.encryptedId,
      );
      await prefs.setString(CloudBackupManager._lastHashKey, contentHash);
      final writtenStamp =
          core.CloudiskBackupRules.parseFileName(modernWritten.filename)
                  ?.stamp ??
              core.CloudiskBackupRules.buildStamp(now);
      await prefs.setString(CloudBackupManager._lastStampKey, writtenStamp);
      await prefs.remove(CloudBackupManager._dirtyStorageKey);
      _logger.i(
        '☁️ Dual cloud backup synced via CloudiskBackupGateway: '
        '${modernWritten.filename}',
      );
      return true;
    }

    final session = await _cloudisk.ensureSession();
    final modernFilename = CloudBackupManager.buildModernFileName(now);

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
      final legacyFilename =
          CloudBackupManager.buildFileName(CloudBackupManager.fixedSlot, now);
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
      keepCount: CloudBackupManager.defaultKeepCount,
    );

    if (_sessionGeneration != currentGen) {
      return false;
    }

    await _saveSyncedBase(modernData);
    await prefs.setString(
      CloudBackupManager._activeSlotKey,
      CloudBackupManager.fixedSlot,
    );
    await prefs.setString(CloudBackupManager._activeResidKey, modernResid);
    await prefs.setString(
      CloudBackupManager._activeEncryptedIdKey,
      modernUploaded['encryptedId']?.toString() ?? '',
    );
    await prefs.setString(CloudBackupManager._lastHashKey, contentHash);
    final fallbackStamp =
        CloudBackupManager.parseModernFileName(modernFilename)?.stamp ?? '';
    if (fallbackStamp.isNotEmpty) {
      await prefs.setString(CloudBackupManager._lastStampKey, fallbackStamp);
    }
    await prefs.remove(CloudBackupManager._dirtyStorageKey);
    _logger.i('☁️ Dual cloud backup synced: $modernFilename');
    return true;
  }

  Future<void> _pruneDualTracks(
    core.CloudiskSession session, {
    required String keepModernResid,
    String? keepLegacyResid,
    int keepCount = CloudBackupManager.defaultKeepCount,
  }) =>
      CloudBackupLegacyTransport(
        cloudisk: _cloudisk,
        serializer: _serializer,
        logger: _logger,
      ).pruneDualTracks(
        session,
        keepModernResid: keepModernResid,
        keepLegacyResid: keepLegacyResid,
        keepCount: keepCount,
      );
}
