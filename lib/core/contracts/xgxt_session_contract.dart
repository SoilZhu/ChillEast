import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Feature-agnostic interface for authenticating an XGXT CAS session.
abstract class XgxtSessionContract {
  Future<void> performXgxtCasLogin();
}

/// Riverpod provider for [XgxtSessionContract].
///
/// Must be overridden in the app's root `ProviderScope` with the concrete
/// implementation from `features/xgxt`.
final xgxtSessionContractProvider = Provider<XgxtSessionContract>((ref) {
  throw UnimplementedError(
    'xgxtSessionContractProvider must be overridden with an XgxtSessionContract implementation',
  );
});
