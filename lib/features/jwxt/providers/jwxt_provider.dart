import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';

final jwxtGatewayProvider = Provider<JwxtGateway>((ref) {
  return ref.watch(campusApiProvider).jwxt;
});

/// Incremented when the user taps the JWXT AppBar refresh button so kept-alive tabs re-fetch.
final jwxtRefreshTickProvider = StateProvider<int>((ref) => 0);

final jwxtPersonalTimetableProvider =
    FutureProvider.autoDispose<List<JwxtTimetableCellEntry>>((ref) {
  return ref.watch(jwxtGatewayProvider).fetchPersonalTimetable();
});

final jwxtTrainingProgramProvider =
    FutureProvider.autoDispose<JwxtTrainingProgram>((ref) {
  return ref.watch(jwxtGatewayProvider).fetchTrainingProgram();
});

final jwxtTrainingPlanExecutionProvider =
    FutureProvider.autoDispose<List<JwxtTrainingPlanCourse>>((ref) {
  return ref.watch(jwxtGatewayProvider).fetchTrainingPlanExecution();
});
