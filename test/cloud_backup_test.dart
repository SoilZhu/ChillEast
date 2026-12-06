import 'dart:convert';
import 'dart:io' as io;

import 'package:chilleast_core/chilleast_core.dart' as core;
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ChillEast/core/utils/secure_storage_helper.dart';
import 'package:ChillEast/features/cloudisk/services/cloud_backup_contracts.dart';
import 'package:ChillEast/features/cloudisk/services/cloud_backup_manager.dart';
import 'package:ChillEast/features/cloudisk/services/cloudisk_service.dart';

void main() {
  group('CloudBackupManager.buildFileName', () {
    test('formats slot + timestamp', () {
      expect(
        CloudBackupManager.buildFileName('a', DateTime(2026, 9, 26, 9, 30, 15)),
        'chilleast-backup-a-20260926-093015.json',
      );
    });

    test('lexicographic order matches chronological order', () {
      final earlier = CloudBackupManager.buildFileName(
          'a', DateTime(2026, 9, 26, 9, 30, 15));
      final later = CloudBackupManager.buildFileName(
          'a', DateTime(2026, 9, 26, 9, 31, 2));
      expect(earlier.compareTo(later) < 0, isTrue);
    });
    test('defaults to slot b', () {
      expect(
        CloudBackupManager.buildFileName(
            CloudBackupManager.fixedSlot, DateTime(2026, 9, 26, 9, 30, 15)),
        'chilleast-backup-b-20260926-093015.json',
      );
    });
  });

  group('CloudBackupManager.parseFileName', () {
    test('round-trips buildFileName', () {
      const name = 'chilleast-backup-b-20260926-093015.json';
      final parsed = CloudBackupManager.parseFileName(name);
      expect(parsed, isNotNull);
      expect(parsed!.slot, 'b');
      expect(parsed.stamp, '20260926-093015');
    });

    test('rejects foreign names', () {
      expect(CloudBackupManager.parseFileName('pubspec.yaml'), isNull);
      expect(
          CloudBackupManager.parseFileName('chilleast-backup-c-20260926.json'),
          isNull);
      expect(
          CloudBackupManager.parseFileName('chilleast-backup-a-latest.json'),
          isNull);
    });
  });

  group('CloudBackupManager.pickTargetSlot', () {
    test('always returns b', () {
      expect(CloudBackupManager.pickTargetSlot(null), 'b');
      expect(CloudBackupManager.pickTargetSlot('a'), 'b');
      expect(CloudBackupManager.pickTargetSlot('b'), 'b');
    });
  });

  group('CloudBackupManager.pickStaleEntries', () {
    List<Map<String, dynamic>> fiveBackups() => [
          {
            'id': 'resid-1',
            'name': 'chilleast-backup-b-20260928-120000.json',
            'encryptedId': 'enc-1',
            'puid': '1',
          },
          {
            'id': 'resid-2',
            'name': 'chilleast-backup-b-20260927-120000.json',
            'encryptedId': 'enc-2',
            'puid': '1',
          },
          {
            'id': 'resid-3',
            'name': 'chilleast-backup-b-20260926-120000.json',
            'encryptedId': 'enc-3',
            'puid': '1',
          },
          {
            'id': 'resid-4',
            'name': 'chilleast-backup-a-20260925-120000.json',
            'encryptedId': 'enc-4',
            'puid': '1',
          },
          {
            'id': 'resid-5',
            'name': 'chilleast-backup-a-20260924-120000.json',
            'encryptedId': 'enc-5',
            'puid': '1',
          },
          {
            'id': 'other',
            'name': 'pubspec.yaml',
            'encryptedId': 'enc-x',
            'puid': '1',
          },
        ];

    test('retains strictly 3 latest backups by default, flags older snapshots', () {
      final stale =
          CloudBackupManager.pickStaleEntries(fiveBackups(), 'resid-1');
      // Latest 3 (resid-1, resid-2, resid-3) are kept. Older 2 are stale.
      expect(stale.map((e) => e['resid']), ['resid-4', 'resid-5']);
    });

    test('guarantees keepResid is kept within the 3 retained snapshots', () {
      // Even if keepResid is resid-4 (chronologically 4th), it must be preserved
      final stale =
          CloudBackupManager.pickStaleEntries(fiveBackups(), 'resid-4');
      // Kept: resid-4 (forced), resid-1, resid-2 (total 3)
      // Stale: resid-3, resid-5
      expect(stale.map((e) => e['resid']), containsAll(['resid-3', 'resid-5']));
      expect(stale.map((e) => e['resid']), isNot(contains('resid-4')));
    });

    test('keeps all entries when count <= 3', () {
      final entries = fiveBackups().take(2).toList();
      final stale = CloudBackupManager.pickStaleEntries(entries, 'resid-1');
      expect(stale, isEmpty);
    });

    test('ignores non-backup files', () {
      final stale =
          CloudBackupManager.pickStaleEntries(fiveBackups(), 'resid-1');
      expect(stale.map((e) => e['resid']), isNot(contains('other')));
    });

    test('supports custom keepCount override', () {
      final stale = CloudBackupManager.pickStaleEntries(
        fiveBackups(),
        'resid-1',
        keepCount: 1,
      );
      expect(stale.map((e) => e['resid']),
          ['resid-2', 'resid-3', 'resid-4', 'resid-5']);
    });
  });

  group('CloudBackupManager.buildModernFileName', () {
    test('formats prefix + timestamp without slot letter', () {
      expect(
        CloudBackupManager.buildModernFileName(DateTime(2026, 9, 26, 9, 30, 15)),
        'chilleast-modern-20260926-093015.json',
      );
    });

    test('lexicographic order matches chronological order', () {
      final earlier = CloudBackupManager.buildModernFileName(
          DateTime(2026, 9, 26, 9, 30, 15));
      final later = CloudBackupManager.buildModernFileName(
          DateTime(2026, 9, 26, 9, 31, 2));
      expect(earlier.compareTo(later) < 0, isTrue);
    });
  });

  group('CloudBackupManager.parseModernFileName', () {
    test('round-trips buildModernFileName', () {
      const name = 'chilleast-modern-20260926-093015.json';
      final parsed = CloudBackupManager.parseModernFileName(name);
      expect(parsed, isNotNull);
      expect(parsed!.stamp, '20260926-093015');
    });

    test('rejects foreign and legacy names', () {
      expect(CloudBackupManager.parseModernFileName('pubspec.yaml'), isNull);
      expect(
          CloudBackupManager.parseModernFileName('chilleast-backup-b-20260926-093015.json'),
          isNull);
      expect(
          CloudBackupManager.parseModernFileName('chilleast-modern-b-20260926-093015.json'),
          isNull);
    });
  });

  group('CloudBackupManager.pickLatestModernBackupEntry', () {
    test('picks newest modern backup entry by stamp', () {
      final entries = [
        {
          'id': 'mod-old',
          'name': 'chilleast-modern-20260925-100000.json',
          'encryptedId': 'enc-1',
          'puid': '1',
        },
        {
          'id': 'mod-new',
          'name': 'chilleast-modern-20260926-100000.json',
          'encryptedId': 'enc-2',
          'puid': '1',
        },
        {
          'id': 'leg-1',
          'name': 'chilleast-backup-b-20260927-100000.json',
          'encryptedId': 'enc-3',
          'puid': '1',
        },
      ];
      final latest = CloudBackupManager.pickLatestModernBackupEntry(entries);
      expect(latest, isNotNull);
      expect(latest!['resid'], 'mod-new');
      expect(latest['stamp'], '20260926-100000');
    });
  });

  group('CloudBackupManager.pickStaleModernEntries', () {
    List<Map<String, dynamic>> fiveModernBackups() => [
          {
            'id': 'm-1',
            'name': 'chilleast-modern-20260928-120000.json',
            'encryptedId': 'enc-1',
            'puid': '1',
          },
          {
            'id': 'm-2',
            'name': 'chilleast-modern-20260927-120000.json',
            'encryptedId': 'enc-2',
            'puid': '1',
          },
          {
            'id': 'm-3',
            'name': 'chilleast-modern-20260926-120000.json',
            'encryptedId': 'enc-3',
            'puid': '1',
          },
          {
            'id': 'm-4',
            'name': 'chilleast-modern-20260925-120000.json',
            'encryptedId': 'enc-4',
            'puid': '1',
          },
          {
            'id': 'm-5',
            'name': 'chilleast-modern-20260924-120000.json',
            'encryptedId': 'enc-5',
            'puid': '1',
          },
        ];

    test('retains strictly 3 latest modern backups', () {
      final stale = CloudBackupManager.pickStaleModernEntries(
          fiveModernBackups(), 'm-1');
      expect(stale.map((e) => e['resid']), ['m-4', 'm-5']);
    });
  });

  group('CloudBackupManager.mergeModernWithLegacy', () {
    test('merges newer legacy settings into modern backup while preserving modern features', () {
      final modern = {
        'format': 'chilleast-modern',
        'version': 1,
        'settings': {
          'languageCode': 'zh',
          'courseReminderMinutes': 10,
          'customCourseColors': {'c1': 0x123456},
          'timetableSubscription': {'enabled': true, 'uuid': 'sub-1'},
          'electricityRoom2': {'room': '602'},
          'appearance': {
            'homeItems': ['a'],
            'feedAutoSort': true,
          },
        },
        'localData': {
          'timetableIcs': 'OLD ICS',
          'examList': [
            {'id': 'ex-1', 'title': '考研数学'}
          ],
          'aiMemories': [
            {'id': 'mem-1', 'content': '常坐东区二楼'}
          ],
        },
      };

      final newerLegacy = {
        'format': 'chilleast-backup',
        'version': 1,
        'settings': {
          'languageCode': 'en',
          'courseReminderMinutes': 30,
          'appearance': {
            'homeItems': ['a', 'b'],
          },
        },
        'localData': {
          'timetableIcs': 'NEW ICS FROM OLD PHONE',
        },
      };

      final merged = CloudBackupManager.mergeModernWithLegacy(modern, newerLegacy);
      expect(merged['format'], 'chilleast-modern');

      final settings = merged['settings'] as Map<String, dynamic>;
      final localData = merged['localData'] as Map<String, dynamic>;

      expect(settings['languageCode'], 'en');
      expect(settings['courseReminderMinutes'], 30);
      expect(settings['appearance']['homeItems'], ['a', 'b']);
      expect(localData['timetableIcs'], 'NEW ICS FROM OLD PHONE');

      expect(settings['customCourseColors'], {'c1': 0x123456});
      expect(settings['timetableSubscription']['uuid'], 'sub-1');
      expect(settings['electricityRoom2'], {'room': '602'});
      expect(settings['appearance']['feedAutoSort'], isTrue);
      expect((localData['examList'] as List).first['id'], 'ex-1');
      expect((localData['aiMemories'] as List).first['id'], 'mem-1');
    });

    test('overrides examList from newer legacy backup if present', () {
      final modern = {
        'format': 'chilleast-modern',
        'version': 1,
        'localData': {
          'examList': [
            {'id': 'ex-old', 'title': '旧考试'}
          ],
        },
      };

      final newerLegacy = {
        'format': 'chilleast-backup',
        'version': 1,
        'localData': {
          'examList': [
            {'id': 'ex-new', 'title': '新考试'}
          ],
        },
      };

      final merged = CloudBackupManager.mergeModernWithLegacy(modern, newerLegacy);
      final localData = merged['localData'] as Map<String, dynamic>;
      expect((localData['examList'] as List).first['id'], 'ex-new');
    });

    test('accepts manualExamList alias from legacy if examList is absent', () {
      final modern = {
        'format': 'chilleast-modern',
        'version': 1,
        'localData': {
          'examList': [
            {'id': 'ex-old', 'title': '旧考试'}
          ],
        },
      };

      final legacyWithAlias = {
        'format': 'chilleast-backup',
        'version': 1,
        'localData': {
          'manualExamList': [
            {'id': 'ex-alias', 'title': '别名考试'}
          ],
        },
      };

      final merged = CloudBackupManager.mergeModernWithLegacy(modern, legacyWithAlias);
      final localData = merged['localData'] as Map<String, dynamic>;
      expect((localData['examList'] as List).first['id'], 'ex-alias');
    });
  });

  group('CloudBackupManager.pickLatestBackupEntry', () {
    List<Map<String, dynamic>> entries() => [
          {
            'id': 'old-resid',
            'name': 'chilleast-backup-a-20260925-220000.json',
            'encryptedId': 'enc-old',
            'puid': '1',
          },
          {
            'id': 'new-resid',
            'name': 'chilleast-backup-b-20260926-093015.json',
            'encryptedId': 'enc-new',
            'puid': '1',
          },
          {
            'id': 'other',
            'name': 'pubspec.yaml',
            'encryptedId': 'enc-x',
            'puid': '1',
          },
          {
            'id': 'broken',
            'name': 'chilleast-backup-a-20260927-000000.json',
            'encryptedId': '',
            'puid': '1',
          },
        ];

    test('picks newest by stamp, ignores foreign and broken entries', () {
      final latest = CloudBackupManager.pickLatestBackupEntry(entries());
      expect(latest, isNotNull);
      expect(latest!['resid'], 'new-resid');
      expect(latest['slot'], 'b');
    });

    test('picks newest by stamp even if newer is slot a and older is slot b', () {
      final crossSlotEntries = [
        {
          'id': 'older-b',
          'name': 'chilleast-backup-b-20260925-100000.json',
          'encryptedId': 'enc-b',
          'puid': '1',
        },
        {
          'id': 'newer-a',
          'name': 'chilleast-backup-a-20260926-100000.json',
          'encryptedId': 'enc-a',
          'puid': '1',
        },
      ];
      final latest = CloudBackupManager.pickLatestBackupEntry(crossSlotEntries);
      expect(latest, isNotNull);
      expect(latest!['resid'], 'newer-a');
      expect(latest['slot'], 'a');
    });

    test('returns null when no backup exists', () {
      expect(
        CloudBackupManager.pickLatestBackupEntry([
          {'id': 'x', 'name': 'pubspec.yaml', 'encryptedId': 'e', 'puid': '1'},
        ]),
        isNull,
      );
    });
  });

  group('CloudiskService.parseSession', () {
    const html = '''
      <script>
      rootdir = "1000000000000000001";
      const _token = "00000000000000000000000000000001";
      const encstr = "00000000000000000000000000000002"
      const currentPuid = "100000000";
      </script>
    ''';

    test('extracts session constants', () {
      final s = CloudiskService.parseSession(html);
      expect(s.puid, '100000000');
      expect(s.rootDirId, '1000000000000000001');
      expect(s.enc, '00000000000000000000000000000002');
      expect(s.token, '00000000000000000000000000000001');
    });

    test('throws auth error on login page', () {
      expect(
        () => CloudiskService.parseSession('<html>passport login</html>'),
        throwsA(isA<CloudiskAuthException>()),
      );
    });

    test('ignores p_auth_token and cx_p_token traps', () {
      // 真实首页文末 script 之前散落着 var p_auth_token = ""、
      // cx_p_token = "…"、href="?p_auth_token=" 等干扰串（见 HAR）。
      const trapped = '''
        <script>var p_auth_token = ""; cx_p_token = "00000000000000000000000000000003";</script>
        <a href="/pcuserpan/squareIndex?customRootId=&p_auth_token=">x</a>
        <script>
        const rootdir = "1000000000000000001";
        const _token = "00000000000000000000000000000001";
        const encstr = "00000000000000000000000000000002"
        const currentPuid = "100000000";
        </script>
      ''';
      final s = CloudiskService.parseSession(trapped);
      expect(s.token, '00000000000000000000000000000001');
      expect(s.puid, '100000000');
    });
  });

  group('CloudBackupManager.pullLatestOnStartup', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('returns null when cloud backup toggle is disabled', () async {
      SharedPreferences.setMockInitialValues({
        CloudBackupManager.toggleKey: false,
      });
      final result =
          await CloudBackupManager.instance.pullLatestOnStartup();
      expect(result, isNull);
    });

    test('returns null when toggle is not set', () async {
      SharedPreferences.setMockInitialValues({});
      final result =
          await CloudBackupManager.instance.pullLatestOnStartup();
      expect(result, isNull);
    });
  });

  group('CloudBackupManager v2 sync (gating, hash dedup, 3-way merge)', () {
    late io.Directory tempDir;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      tempDir = await io.Directory.systemTemp.createTemp('cloud-sync-v2-');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('plugins.flutter.io/path_provider'),
              (call) async => tempDir.path);
      FlutterSecureStorage.setMockInitialValues({});
    });

    tearDownAll(() async {
      await tempDir.delete(recursive: true);
    });

    test('syncNow skips network when not dirty and force is false', () async {
      SharedPreferences.setMockInitialValues({
        CloudBackupManager.toggleKey: true,
        'cloud_backup_is_dirty': false,
      });
      final gateway = _FakeBackupGateway();
      final manager = CloudBackupManager.withDeps(
        secureStorage: _FakeSecureStorage(hasCreds: true),
        backupGateway: gateway,
        serializer: _InMemorySerializer(),
      );

      final ok = await manager.syncNow();
      expect(ok, isFalse);
      expect(gateway.peekCount, 0);
      expect(gateway.writeCount, 0);
    });

    test('syncNow skips upload when content hash matches last synced hash',
        () async {
      final serializer = _InMemorySerializer(
        data: <String, dynamic>{
          'format': 'chilleast-modern',
          'version': 1,
          'settings': <String, dynamic>{'courseReminderMinutes': 15},
          'localData': <String, dynamic>{},
        },
      );
      final initialHash =
          core.CloudiskBackupRules.computeContentHash(serializer.data);
      SharedPreferences.setMockInitialValues({
        CloudBackupManager.toggleKey: true,
        'cloud_backup_is_dirty': true,
        'cloud_backup_last_hash': initialHash,
      });

      final gateway = _FakeBackupGateway();
      final manager = CloudBackupManager.withDeps(
        secureStorage: _FakeSecureStorage(hasCreds: true),
        backupGateway: gateway,
        serializer: serializer,
      );

      final ok = await manager.syncNow();
      expect(ok, isTrue);
      expect(gateway.writeCount, 0);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('cloud_backup_is_dirty'), isNull);
    });

    test(
        'pullLatestOnStartup with dirty local performs 3-way merge without losing offline edits',
        () async {
      final base = <String, dynamic>{
        'format': 'chilleast-modern',
        'version': 1,
        'exportedAt': '2026-12-07T00:00:00.000Z',
        'settings': <String, dynamic>{
          'languageCode': 'zh',
          'courseReminderMinutes': 15,
        },
        'localData': <String, dynamic>{},
      };
      final baseFile = io.File('${tempDir.path}/last_synced_base.json');
      await baseFile.writeAsString(jsonEncode(base));

      final serializer = _InMemorySerializer(
        data: <String, dynamic>{
          'format': 'chilleast-modern',
          'version': 1,
          'exportedAt': '2026-12-07T01:00:00.000Z',
          'settings': <String, dynamic>{
            'languageCode': 'en', // 本地离线修改
            'courseReminderMinutes': 15,
          },
          'localData': <String, dynamic>{},
        },
      );

      final remote = <String, dynamic>{
        'format': 'chilleast-modern',
        'version': 1,
        'exportedAt': '2026-12-07T02:00:00.000Z',
        'settings': <String, dynamic>{
          'languageCode': 'zh',
          'courseReminderMinutes': 30, // 远端修改
        },
        'localData': <String, dynamic>{},
      };

      SharedPreferences.setMockInitialValues({
        CloudBackupManager.toggleKey: true,
        'cloud_backup_is_dirty': true,
        'cloud_backup_last_stamp': '20261207-080000',
      });

      final gateway = _FakeBackupGateway(
        remoteBackup: remote,
        remoteStamp: '20261207-100000',
      );
      final manager = CloudBackupManager.withDeps(
        secureStorage: _FakeSecureStorage(hasCreds: true),
        backupGateway: gateway,
        serializer: serializer,
      );

      final result = await manager.pullLatestOnStartup();
      expect(result, isNotNull);
      final settings = serializer.data['settings'] as Map<String, dynamic>;
      expect(settings['languageCode'], 'en'); // 离线修改被保留
      expect(settings['courseReminderMinutes'], 30); // 远端修改被合入
      expect(gateway.writeCount, 2); // modern + legacy
      // 双轨使用同一时间戳
      expect(
        gateway.writtenTimestamps[0],
        equals(gateway.writtenTimestamps[1]),
      );
    });

    test('pullIfRemoteNewer skips download when remote stamp is not newer',
        () async {
      SharedPreferences.setMockInitialValues({
        CloudBackupManager.toggleKey: true,
        'cloud_backup_last_stamp': '20261207-100000',
      });
      final gateway = _FakeBackupGateway(
        remoteBackup: <String, dynamic>{
          'format': 'chilleast-modern',
          'version': 1,
          'settings': <String, dynamic>{},
          'localData': <String, dynamic>{},
        },
        remoteStamp: '20261207-100000',
      );
      final manager = CloudBackupManager.withDeps(
        secureStorage: _FakeSecureStorage(hasCreds: true),
        backupGateway: gateway,
        serializer: _InMemorySerializer(),
      );

      final result = await manager.pullIfRemoteNewer();
      expect(result, isNull);
      expect(gateway.peekCount, 1);
      expect(gateway.readCount, 0);
    });
  });
}

class _FakeSecureStorage extends SecureStorageHelper {
  _FakeSecureStorage({required this.hasCreds});
  final bool hasCreds;

  @override
  Future<bool> hasCredentials() async => hasCreds;
}

class _InMemorySerializer implements CloudBackupSerializer {
  _InMemorySerializer({Map<String, dynamic>? data})
      : data = data ??
            <String, dynamic>{
              'format': 'chilleast-modern',
              'version': 1,
              'settings': <String, dynamic>{},
              'localData': <String, dynamic>{},
            };

  Map<String, dynamic> data;

  @override
  String get modernBackupFormat => 'chilleast-modern';

  @override
  String get legacyBackupFormat => 'chilleast-backup';

  @override
  Future<void> clearUnknownFields() async {}

  @override
  Map<String, dynamic> parseBackupJson(String jsonStr) =>
      Map<String, dynamic>.from(jsonDecode(jsonStr) as Map);

  @override
  Future<void> applyBackupData(Map<String, dynamic> backup) async {
    data = Map<String, dynamic>.from(backup);
  }

  @override
  Future<Map<String, dynamic>> buildBackupData({required String format}) async {
    return Map<String, dynamic>.from(data)..['format'] = format;
  }
}

class _FakeBackupGateway implements core.CloudiskBackupGateway {
  _FakeBackupGateway({
    this.remoteBackup,
    this.remoteStamp = '20261207-100000',
  });

  Map<String, dynamic>? remoteBackup;
  String remoteStamp;
  int peekCount = 0;
  int readCount = 0;
  int writeCount = 0;
  final List<DateTime?> writtenTimestamps = <DateTime?>[];

  @override
  Future<core.CloudiskBackupArbitration?> peekLatestBackup() async {
    peekCount++;
    if (remoteBackup == null) return null;
    final name = 'chilleast-modern-$remoteStamp.json';
    return core.CloudiskBackupArbitration(
      branch: core.CloudiskBackupBranch.modern,
      modern: core.CloudiskEntry(
        raw: <String, dynamic>{'name': name},
        name: name,
        id: 'id-1',
        encryptedId: 'enc-1',
        puid: 'p1',
      ),
      legacy: null,
      modernStamp: remoteStamp,
      legacyStamp: '',
    );
  }

  @override
  Future<core.LoadedCloudiskBackup> readLatestBackup() async {
    readCount++;
    if (remoteBackup == null) {
      throw core.CloudiskBackupNotFoundException(const <String>[]);
    }
    final name = 'chilleast-modern-$remoteStamp.json';
    final entry = core.CloudiskEntry(
      raw: <String, dynamic>{'name': name},
      name: name,
      id: 'id-1',
      encryptedId: 'enc-1',
      puid: 'p1',
    );
    return core.LoadedCloudiskBackup(
      backup: remoteBackup!,
      entry: entry,
      track: core.CloudiskBackupTrack.modern,
      branch: core.CloudiskBackupBranch.modern,
      stamp: remoteStamp,
      slot: 'b',
      modern: entry,
      sources: <String>[name],
      retained: const core.CloudiskBackupRetained(
        keepCount: 3,
        modern: 1,
        legacy: 0,
      ),
      modernStamp: remoteStamp,
      legacyStamp: null,
    );
  }

  @override
  Future<core.WrittenCloudiskBackup> writeBackup(
    Map<String, dynamic> backup, {
    String? previousSlot,
    DateTime? timestamp,
  }) async {
    writeCount++;
    writtenTimestamps.add(timestamp);
    final track = backup['format'] == core.CloudiskBackupFormat.modern
        ? core.CloudiskBackupTrack.modern
        : core.CloudiskBackupTrack.legacy;
    final filename = core.CloudiskBackupRules.buildFileName(
      track,
      timestamp ?? DateTime.now(),
    );
    return core.WrittenCloudiskBackup(
      filename: filename,
      resid: 'resid-$writeCount',
      encryptedId: 'enc-$writeCount',
      track: track,
      pruned: const <String>[],
      pruneSkippedReason: null,
      bytes: 128,
    );
  }
}
