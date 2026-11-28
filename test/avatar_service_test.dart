import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:ChillEast/core/services/avatar_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 1x1 透明 PNG
const String _png1x1 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('avatar_test_');
  });

  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('保存头像后生成 512x512 PNG，且可查询、可删除', () async {
    final src = File('${dir.path}/src.png');
    await src.writeAsBytes(base64Decode(_png1x1));

    final service = AvatarService(baseDirectory: dir);
    final path = await service.saveCustomAvatar(
      uid: 'u1',
      sourcePath: src.path,
    );

    expect(File(path).existsSync(), true);
    expect(await service.customPathFor('u1'), path);

    final bytes = await File(path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    expect(frame.image.width, AvatarService.outputSize);
    expect(frame.image.height, AvatarService.outputSize);
    frame.image.dispose();

    await service.removeCustomAvatar('u1');
    expect(await service.customPathFor('u1'), isNull);
    expect(File(path).existsSync(), false);
  });

  test('记录存在但文件被删掉时，查询返回 null 并清理记录', () async {
    final src = File('${dir.path}/src.png');
    await src.writeAsBytes(base64Decode(_png1x1));

    final service = AvatarService(baseDirectory: dir);
    final path = await service.saveCustomAvatar(
      uid: 'u2',
      sourcePath: src.path,
    );
    File(path).deleteSync();

    expect(await service.customPathFor('u2'), isNull);
    expect(await service.customPathFor('u2'), isNull);
  });
}
