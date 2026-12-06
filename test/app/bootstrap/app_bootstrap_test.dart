import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ChillEast/app/bootstrap/app_bootstrap.dart';
import 'package:ChillEast/app/bootstrap/startup_tasks.dart';

/// 纯 Dart 单测：只注入假任务，不触碰任何平台插件。
void main() {
  group('AppBootstrap', () {
    test('initialize() 并发 / 重复调用时每个 beforeFirstFrame 任务只跑一次', () async {
      final order = <String>[];
      final bootstrap = AppBootstrap(
        StartupTasks(
          beforeFirstFrame: [
            () async {
              order.add('picker');
              await Future<void>.delayed(Duration.zero);
            },
            () async {
              order.add('date');
              await Future<void>.delayed(Duration.zero);
            },
            () async {
              order.add('network');
              await Future<void>.delayed(Duration.zero);
            },
            () async {
              order.add('session');
            },
          ],
          afterFirstFrame: [],
        ),
      );

      // 两次并发调用 + 一次成功后的再次调用，都应复用同一个 single-flight。
      await Future.wait([
        bootstrap.initialize(),
        bootstrap.initialize(),
      ]);
      await bootstrap.initialize();

      expect(order, ['picker', 'date', 'network', 'session']);
    });

    test('initializeAfterFirstFrame() 重复调用时每个 afterFirstFrame 任务只跑一次',
        () async {
      var first = 0;
      var second = 0;
      final done = Completer<void>();
      final bootstrap = AppBootstrap(
        StartupTasks(
          beforeFirstFrame: [],
          afterFirstFrame: [
            () async {
              first++;
            },
            () async {
              second++;
              done.complete();
            },
          ],
        ),
      );

      bootstrap.initializeAfterFirstFrame();
      bootstrap.initializeAfterFirstFrame();
      await done.future;

      expect(first, 1);
      expect(second, 1);
    });

    test('beforeFirstFrame 任务首次失败后守卫清空，重试时任务共执行两次', () async {
      var attempts = 0;
      final bootstrap = AppBootstrap(
        StartupTasks(
          beforeFirstFrame: [
            () async {
              attempts++;
              if (attempts == 1) throw StateError('boom');
            },
          ],
          afterFirstFrame: [],
        ),
      );

      await expectLater(bootstrap.initialize(), throwsStateError);
      await bootstrap.initialize();

      expect(attempts, 2);
    });
  });
}
