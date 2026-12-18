import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';

final jwxtGatewayProvider = Provider<JwxtGateway>((ref) {
  return ref.watch(campusApiProvider).jwxt;
});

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
