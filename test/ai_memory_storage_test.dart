import 'dart:convert';
import 'dart:io';

import 'package:ChillEast/core/ai/models/ai_memory_item.dart';
import 'package:ChillEast/core/ai/services/ai_memory_storage.dart';
import 'package:ChillEast/core/mcp/tools/memory_tool.dart';
import 'package:ChillEast/core/utils/atomic_storage_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('chilleast_mem_');
  });

  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  File mainFile() => File('${dir.path}/${AiMemoryStorage.fileName}');
  File bakFile() => File('${mainFile().path}.bak');
  AiMemoryStorage storage() => AiMemoryStorage(baseDirectory: dir);

  test('文件不存在时返回空列表（新用户是合法情况）', () async {
    final list = await storage().readMemories();
    expect(list, isEmpty);
  });

  test('损坏且没有备份时抛异常并隔离原文件', () async {
    await mainFile().writeAsString('{broken json');
    await expectLater(
      storage().readMemories(),
      throwsA(isA<AiMemoryReadException>()),
    );
    expect(mainFile().existsSync(), false);
    expect(
      dir.listSync().any((e) => e.path.contains('.corrupted.')),
      true,
    );
  });

  test('损坏但备份有效时从备份恢复', () async {
    final now = DateTime.now();
    final item = AiMemoryItem(
      id: 'm1',
      content: '宿舍在沁苑10栋502',
      createdAt: now,
      updatedAt: now,
    );
    await mainFile().writeAsString('{broken json');
    await bakFile().writeAsString(jsonEncode([item.toJson()]));

    final list = await storage().readMemories();
    expect(list.length, 1);
    expect(list.first.content, '宿舍在沁苑10栋502');
    // 恢复后主文件重新变成合法 JSON
    expect(jsonDecode(await mainFile().readAsString()), isA<List>());
  });

  test('读失败后 addMemory 抛异常，不会用空列表覆盖', () async {
    await mainFile().writeAsString('{broken json');
    await expectLater(
      storage().addMemory('新记忆'),
      throwsA(isA<AiMemoryReadException>()),
    );
    // 原文件已被隔离，没有生成新的空列表文件
    expect(mainFile().existsSync(), false);
  });

  test('memory 工具在读失败时返回错误而不是成功', () async {
    await mainFile().writeAsString('{broken json');
    final tool = MemoryAddTool.create(storage: storage());
    final result = await tool.execute({'content': '新记忆'});
    expect(result.isError, true);
    expect(result.content.first.text ?? '', contains('已中止写入'));
  });

  test('损坏的当前文件不会覆盖掉上一份好的 .bak', () async {
    final file = File('${dir.path}/data.json');
    await AtomicStorageHelper.atomicWriteString(file, '{"a":1}');
    await AtomicStorageHelper.atomicWriteString(file, '{"a":2}');
    // 此时 .bak 应为 {"a":1}
    expect(jsonDecode(await File('${file.path}.bak').readAsString()), {'a': 1});

    await file.writeAsString('{broken');
    await AtomicStorageHelper.atomicWriteString(file, '{"a":3}');

    expect(jsonDecode(await File('${file.path}.bak').readAsString()), {'a': 1});
    expect(jsonDecode(await file.readAsString()), {'a': 3});
  });
}
