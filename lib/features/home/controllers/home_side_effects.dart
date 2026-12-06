import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/home_widget_service.dart';
import '../../../core/state/auth_state.dart';
import '../providers/home_hooks.dart';

/// Pre-warms the payment code endpoint in the background when authenticated so
/// opening the payment code screen hits the service cache immediately.
void prewarmPaymentCode(WidgetRef ref) {
  if (ref.read(authStateProvider).status == AuthStatus.authenticated) {
    final prewarm = ref.read(homePrewarmPaymentCodeProvider);
    if (prewarm != null) {
      Future(() async {
        try {
          await prewarm();
        } catch (_) {}
      });
    }
  }
}

/// Throttles home-screen widget sync calls so timetable and homework loads share
/// a single cooldown window.
class HomeWidgetSyncThrottler {
  final Duration minInterval;
  final Future<void> Function() _syncCallback;
  DateTime _lastSync = DateTime.fromMillisecondsSinceEpoch(0);

  HomeWidgetSyncThrottler({
    this.minInterval = const Duration(seconds: 30),
    Future<void> Function()? syncCallback,
  }) : _syncCallback = syncCallback ?? (() => HomeWidgetService().syncWidgets());

  /// Triggers a widget sync if at least [minInterval] has elapsed since the
  /// previous sync.
  void syncDebounced({DateTime? now}) {
    final current = now ?? DateTime.now();
    if (current.difference(_lastSync).inSeconds < minInterval.inSeconds) {
      return;
    }
    _lastSync = current;
    unawaited(_syncCallback());
  }
}
