import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';

final emailApplyGatewayProvider = Provider<EmailApplyGateway>((ref) {
  return ref.watch(campusApiProvider).emailApply;
});

final emailApplyFormStateProvider =
    FutureProvider.autoDispose<EmailApplyFormState>((ref) {
  return ref.watch(emailApplyGatewayProvider).loadFormState();
});
