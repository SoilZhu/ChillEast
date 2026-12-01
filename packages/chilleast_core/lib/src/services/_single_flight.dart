import 'dart:async';

/// Internal single-flight session coordinator for domain gateways.
class SingleFlightCoordinator {
  final Future<void> Function({required bool force}) _establishSession;
  final void Function()? _onInvalidate;

  bool _sessionReady = false;
  Future<void>? _inFlight;

  SingleFlightCoordinator({
    required Future<void> Function({required bool force}) establishSession,
    void Function()? onInvalidate,
  })  : _establishSession = establishSession,
        _onInvalidate = onInvalidate;

  bool get isSessionReady => _sessionReady;

  Future<void> ensureSession({bool force = false}) async {
    if (!force && _sessionReady) return;
    final running = _inFlight;
    if (running != null) return running;

    if (force) {
      _sessionReady = false;
    }

    final future = _establishSession(force: force);
    _inFlight = future;
    try {
      await future;
      _sessionReady = true;
    } finally {
      if (identical(_inFlight, future)) {
        _inFlight = null;
      }
    }
  }

  void reset() {
    _sessionReady = false;
    _inFlight = null;
    _onInvalidate?.call();
  }

  Future<T> runWithSessionRetry<T>(
    Future<T> Function() action, {
    bool Function(Object error)? shouldRetryError,
    bool Function(T result)? shouldRetryResult,
    bool ensureBeforeRun = true,
  }) async {
    if (ensureBeforeRun) {
      await ensureSession();
    }

    try {
      final result = await action();
      if (shouldRetryResult != null && shouldRetryResult(result)) {
        reset();
        await ensureSession(force: true);
        return await action();
      }
      return result;
    } catch (error) {
      if (shouldRetryError != null && shouldRetryError(error)) {
        reset();
        await ensureSession(force: true);
        return await action();
      }
      rethrow;
    }
  }
}
