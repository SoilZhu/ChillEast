import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/adapters/host_ports_adapters.dart';
import 'campus_card_service.dart';

export 'package:chilleast_core/chilleast_core.dart' show TransactionRecord;

final transactionServiceProvider = Provider((ref) => TransactionService(
      ref,
      gateway: ref.watch(campusApiProvider).transactions,
    ));

/// 校园卡流水查询服务（委托给 `chilleast_core` 的 [TransactionGateway]）。
class TransactionService {
  final Ref _ref;
  final TransactionGateway? _gateway;

  TransactionService(
    this._ref, {
    TransactionGateway? gateway,
  }) : _gateway = gateway;

  TransactionGateway get _resolvedGateway =>
      _gateway ??
      (throw StateError(
        'TransactionService requires an injected TransactionGateway',
      ));

  Future<List<TransactionRecord>> queryTransactions({
    required String beginDate,
    required String endDate,
    required String tradeType,
    bool isRetry = false,
  }) async {
    if (isRetry) {
      await _ref
          .read(campusCardServiceProvider)
          .ensureCardPayAuthenticated(force: true);
    }
    return _resolvedGateway.queryTransactions(
      beginDate: beginDate,
      endDate: endDate,
      tradeType: tradeType,
    );
  }
}
