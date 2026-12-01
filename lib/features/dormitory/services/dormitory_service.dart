import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/adapters/host_ports_adapters.dart';
import '../../../../core/network/cookie_manager.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/local_key_value_store.dart';

final dormitoryServiceProvider = Provider<DormitoryService>((ref) {
  return DormitoryService(
    dioClient: ref.watch(dioClientProvider),
    cookieManager: ref.watch(appCookieManagerProvider),
    keyValueStore: ref.watch(keyValueStoreProvider),
  );
});

/// 宿舍信息服务（委托给 `chilleast_core` 的 [DormitoryGatewayImpl]）。
class DormitoryService {
  DormitoryService({
    DioClient? dioClient,
    AppCookieManager? cookieManager,
    KeyValueStore? keyValueStore,
  })  : _dioClient = dioClient ?? DioClient(),
        // ignore: unused_field
        _cookieManager = cookieManager ?? AppCookieManager(),
        _keyValueStore = keyValueStore ??
            const LocalKeyValueStoreAdapter(SharedPreferencesKeyValueStore());

  final DioClient _dioClient;
  final AppCookieManager _cookieManager;
  final KeyValueStore _keyValueStore;
  DormitoryGatewayImpl? _gatewayCache;
  DormitoryGatewayImpl? _storageGatewayCache;

  DormitoryGatewayImpl _buildGateway(Dio dio) => DormitoryGatewayImpl(
        dio: dio,
        keyValueStore: _keyValueStore,
        logger: appCampusLogger,
      );

  DormitoryGatewayImpl get _gateway =>
      _gatewayCache ??= _buildGateway(_dioClient.dio);

  DormitoryGatewayImpl get _storageGateway =>
      _gatewayCache ?? (_storageGatewayCache ??= _buildGateway(Dio()));

  Future<DormitoryInfo?> getCachedDormitoryInfo() =>
      _storageGateway.getCachedDormitoryInfo();

  Future<void> saveCachedDormitoryInfo(DormitoryInfo info) =>
      _storageGateway.saveCachedDormitoryInfo(info);

  Future<void> clearCache() => _storageGateway.clearCache();

  Future<DormitoryInfo> fetchDormitoryInfo({bool forceRefresh = false}) =>
      _gateway.fetchDormitoryInfo(forceRefresh: forceRefresh);
}
