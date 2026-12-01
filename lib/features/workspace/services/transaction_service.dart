import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/adapters/host_ports_adapters.dart';
import '../../../../core/network/dio_client.dart';
import 'campus_card_service.dart';

export '../models/transaction_model.dart';

final transactionServiceProvider = Provider((ref) => TransactionService(
      ref,
      dioClient: ref.watch(dioClientProvider),
    ));

/// 校园卡流水查询服务（委托给 `chilleast_core` 的 [TransactionGatewayImpl]）。
class TransactionService {
  final Ref _ref;
  final DioClient _dioClient;
  TransactionGatewayImpl? _gatewayCache;

  TransactionService(this._ref, {DioClient? dioClient})
      : _dioClient = dioClient ?? DioClient();

  TransactionGatewayImpl get _gateway =>
      _gatewayCache ??= TransactionGatewayImpl(
        dio: _dioClient.dio,
        sessionDelegate: _ref.read(campusCardServiceProvider).gateway,
        logger: appCampusLogger,
      );

  Future<List<TransactionRecord>> queryTransactions({
    required String beginDate,
    required String endDate,
    required String tradeType,
    bool isRetry = false,
  }) async {
    if (isRetry) {
      await _ref.read(campusCardServiceProvider).gateway.ensureAuthenticated(
            force: true,
          );
    }
    return _gateway.queryTransactions(
      beginDate: beginDate,
      endDate: endDate,
      tradeType: tradeType,
    );
  }
}
