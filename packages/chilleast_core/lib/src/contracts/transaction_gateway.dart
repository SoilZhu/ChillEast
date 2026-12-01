import '../models/transaction_models.dart';

/// Pure-Dart gateway interface for campus card transaction history queries.
abstract interface class TransactionGateway {
  /// Queries transactions between [beginDate] and [endDate] (`yyyy-MM-dd`)
  /// filtered by [tradeType] (`TransactionType.value`).
  Future<List<TransactionRecord>> queryTransactions({
    required String beginDate,
    required String endDate,
    required String tradeType,
  });
}
