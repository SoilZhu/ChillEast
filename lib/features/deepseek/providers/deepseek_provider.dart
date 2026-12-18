import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';

final deepSeekGatewayProvider = Provider<DeepSeekGateway>((ref) {
  return ref.watch(campusApiProvider).deepseek;
});

final deepSeekSiteInfoProvider =
    FutureProvider.autoDispose<DeepSeekSiteInfo>((ref) {
  return ref.watch(deepSeekGatewayProvider).fetchSiteInfo();
});

final deepSeekConversationsProvider =
    FutureProvider.autoDispose<List<DeepSeekConversation>>((ref) {
  return ref.watch(deepSeekGatewayProvider).listConversations();
});
