import 'dart:async';

/// Coordinates single-flight session establishment and one-shot reauthentication
/// retries when a session expires or an unauthorized response is encountered.
class SingleFlightSessionCoordinator {
  final Future<void> Function({required bool force}) _establishSession;
  final void Function()? _onInvalidate;

  bool _sessionReady = false;
  Future<void>? _inFlight;

  SingleFlightSessionCoordinator({
    required Future<void> Function({required bool force}) establishSession,
    void Function()? onInvalidate,
  })  : _establishSession = establishSession,
        _onInvalidate = onInvalidate;

  /// Whether a session has been successfully established and not invalidated.
  bool get isSessionReady => _sessionReady;

  /// Ensures a session is ready, coalescing concurrent callers into a single
  /// in-flight establishment future.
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

  /// Marks the current session as invalid and invokes [onInvalidate] if set.
  void reset() {
    _sessionReady = false;
    _inFlight = null;
    _onInvalidate?.call();
  }

  /// Runs [action] and, if the result or thrown error indicates an expired or
  /// unauthorized session, resets the session, forces re-establishment once,
  /// and retries [action] a single time.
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
