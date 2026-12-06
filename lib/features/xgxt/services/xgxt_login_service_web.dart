import 'package:flutter_riverpod/flutter_riverpod.dart';

final xgxtLoginServiceProvider = Provider<XgxtLoginService>((ref) {
  return XgxtLoginService();
});

/// Web stub for [XgxtLoginService]. On Web, `/api/xgxt/*` handles CAS ticket
/// exchange server-side.
class XgxtLoginService {
  XgxtLoginService({
    Object? dioClient,
    Object? cookieManager,
  });

  Future<void> ensureSession() async {}

  Future<void> performXgxtCasLogin() async {}
}
