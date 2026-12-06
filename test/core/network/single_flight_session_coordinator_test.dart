import 'dart:async';

import 'package:ChillEast/core/network/single_flight_session_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SingleFlightSessionCoordinator', () {
    test('ensureSession coalesces concurrent callers into a single flight',
        () async {
      var establishCount = 0;
      final gate = Completer<void>();

      final coordinator = SingleFlightSessionCoordinator(
        establishSession: ({required bool force}) async {
          establishCount++;
          await gate.future;
        },
      );

      final futures = [
        coordinator.ensureSession(),
        coordinator.ensureSession(),
        coordinator.ensureSession(),
      ];

      expect(establishCount, 1);
      expect(coordinator.isSessionReady, isFalse);

      gate.complete();
      await Future.wait(futures);

      expect(establishCount, 1);
      expect(coordinator.isSessionReady, isTrue);

      // Subsequent non-forced calls should reuse the ready session.
      await coordinator.ensureSession();
      expect(establishCount, 1);
    });

    test('ensureSession clears in-flight state on failure and allows retry',
        () async {
      var attempts = 0;
      final coordinator = SingleFlightSessionCoordinator(
        establishSession: ({required bool force}) async {
          attempts++;
          if (attempts == 1) {
            throw StateError('transient failure');
          }
        },
      );

      await expectLater(
        coordinator.ensureSession(),
        throwsA(isA<StateError>()),
      );
      expect(coordinator.isSessionReady, isFalse);

      await coordinator.ensureSession();
      expect(attempts, 2);
      expect(coordinator.isSessionReady, isTrue);
    });

    test('reset invalidates session and invokes onInvalidate callback',
        () async {
      var establishCount = 0;
      var invalidateCount = 0;
      final coordinator = SingleFlightSessionCoordinator(
        establishSession: ({required bool force}) async {
          establishCount++;
        },
        onInvalidate: () {
          invalidateCount++;
        },
      );

      await coordinator.ensureSession();
      expect(coordinator.isSessionReady, isTrue);
      expect(establishCount, 1);

      coordinator.reset();
      expect(coordinator.isSessionReady, isFalse);
      expect(invalidateCount, 1);

      await coordinator.ensureSession();
      expect(establishCount, 2);
      expect(coordinator.isSessionReady, isTrue);
    });

    test('runWithSessionRetry retries once on matching error with force=true',
        () async {
      final forceFlags = <bool>[];
      var actionCalls = 0;

      final coordinator = SingleFlightSessionCoordinator(
        establishSession: ({required bool force}) async {
          forceFlags.add(force);
        },
      );

      final result = await coordinator.runWithSessionRetry<String>(
        () async {
          actionCalls++;
          if (actionCalls == 1) {
            throw const FormatException('unauthorized');
          }
          return 'ok';
        },
        shouldRetryError: (error) => error is FormatException,
      );

      expect(result, 'ok');
      expect(actionCalls, 2);
      expect(forceFlags, [false, true]);
    });

    test('runWithSessionRetry does not retry non-matching errors', () async {
      var actionCalls = 0;
      var establishCalls = 0;

      final coordinator = SingleFlightSessionCoordinator(
        establishSession: ({required bool force}) async {
          establishCalls++;
        },
      );

      await expectLater(
        coordinator.runWithSessionRetry<String>(
          () async {
            actionCalls++;
            throw ArgumentError('bad input');
          },
          shouldRetryError: (error) => error is FormatException,
        ),
        throwsA(isA<ArgumentError>()),
      );

      expect(actionCalls, 1);
      expect(establishCalls, 1);
    });

    test('runWithSessionRetry retries once on matching result when lazy',
        () async {
      final forceFlags = <bool>[];
      var actionCalls = 0;

      final coordinator = SingleFlightSessionCoordinator(
        establishSession: ({required bool force}) async {
          forceFlags.add(force);
        },
      );

      final result = await coordinator.runWithSessionRetry<int>(
        () async {
          actionCalls++;
          return actionCalls == 1 ? 302 : 200;
        },
        ensureBeforeRun: false,
        shouldRetryResult: (status) => status == 302,
      );

      expect(result, 200);
      expect(actionCalls, 2);
      expect(forceFlags, [true]);
    });

    test('runWithSessionRetry only retries once even if retry still fails',
        () async {
      var actionCalls = 0;
      var establishCalls = 0;

      final coordinator = SingleFlightSessionCoordinator(
        establishSession: ({required bool force}) async {
          establishCalls++;
        },
      );

      final result = await coordinator.runWithSessionRetry<int>(
        () async {
          actionCalls++;
          return 401;
        },
        ensureBeforeRun: false,
        shouldRetryResult: (status) => status == 401,
      );

      expect(result, 401);
      expect(actionCalls, 2);
      expect(establishCalls, 1);
    });
  });
}
