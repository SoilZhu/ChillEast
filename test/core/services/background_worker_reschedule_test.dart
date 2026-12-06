import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ChillEast/core/services/background_worker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    // 还原生产实现，避免测试间残留注入的假注册函数
    BackgroundWorker.setRescheduleForTest(null);
  });

  test('并发调用合并为同一次注册，且返回同一个 future', () async {
    var calls = 0;
    final gate = Completer<void>();
    BackgroundWorker.setRescheduleForTest(() async {
      calls++;
      await gate.future;
    });

    final futures = List.generate(
      10,
      (_) => BackgroundWorker.ensurePeriodicReschedule(),
    );

    // single-flight：所有并发调用拿到的是同一个 future 实例
    for (final future in futures.skip(1)) {
      expect(identical(future, futures.first), isTrue);
    }
    expect(calls, 1);

    gate.complete();
    await Future.wait(futures);
    expect(calls, 1);
  });

  test('短时间内连续调用被节流，底层只注册一次', () async {
    var calls = 0;
    BackgroundWorker.setRescheduleForTest(() async {
      calls++;
    });

    for (var i = 0; i < 5; i++) {
      await BackgroundWorker.ensurePeriodicReschedule();
    }

    expect(calls, 1);
  });

  test('注册失败时不记录成功时间，下次调用会重试', () async {
    var calls = 0;
    BackgroundWorker.setRescheduleForTest(() async {
      calls++;
      if (calls == 1) throw StateError('fake failure');
    });

    await BackgroundWorker.ensurePeriodicReschedule();
    await BackgroundWorker.ensurePeriodicReschedule();

    expect(calls, 2);
  });
}
