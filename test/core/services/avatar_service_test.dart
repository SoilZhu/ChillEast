import 'dart:io';

import 'package:ChillEast/core/services/avatar_service_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late AvatarService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('avatar_service_test_');
    service = AvatarService(documentsDirectoryProvider: () async => tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  group('AvatarService local storage', () {
    test('saves, reads, and removes a local avatar without network', () async {
      final path = await service.saveCustomAvatarBytes('u1', [1, 2, 3, 4]);
      expect(path, isNotNull);
      expect(path, contains('custom_avatar_u1.png'));
      expect(await File(path!).readAsBytes(), [1, 2, 3, 4]);
      expect(await service.getCustomAvatarPath('u1'), path);

      await service.removeCustomAvatar('u1');
      expect(await service.getCustomAvatarPath('u1'), isNull);
      expect(await File(path).exists(), isFalse);
    });

    test('sanitizes uid so a custom avatar cannot escape the directory', () async {
      final path = await service.saveCustomAvatarBytes('../../evil', [9]);
      expect(path, isNotNull);
      expect(path!.startsWith(tempDir.path), isTrue);
      expect(path.contains('..'), isFalse);
    });

    test('rejects empty uid or empty bytes', () async {
      expect(await service.saveCustomAvatarBytes('', [1]), isNull);
      expect(await service.saveCustomAvatarBytes('u1', []), isNull);
    });
  });
}
