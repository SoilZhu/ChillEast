import 'dart:typed_data';

import '../models/repair_models.dart';

/// Pure-Dart gateway interface for campus repair platform (`bxpt.hunau.edu.cn`).
abstract interface class RepairGateway {
  /// Current authenticated user ID on the repair platform, if any.
  String? get bxptUserId;

  /// Invalidates the current repair session.
  void invalidateSession();

  /// Fetches repair orders (ongoing, completed, or drafts).
  Future<List<RepairOrder>> fetchOrders({
    required bool ongoing,
    bool isDraft = false,
    int pageIndex = 1,
    int pageSize = 10,
  });

  /// Loads a new repair form session for [catalog].
  Future<RepairFormSession> loadForm(RepairCatalog catalog);

  /// Loads a draft repair form session for [order].
  Future<RepairFormSession> loadDraftForm(RepairOrder order);

  /// Searches CMDB reference choices for [type].
  Future<List<RepairChoice>> references(String type, {String query = ''});

  /// Fetches lookup choices for [lookupType].
  Future<List<RepairChoice>> lookup(
    String lookupType, {
    List<String>? notInNames,
  });

  /// Submits a repair order or saves a draft.
  Future<String> submit(
    RepairFormSession session,
    Map<String, dynamic> values, {
    bool isDraft = false,
  });

  /// Uploads an attachment for [session] and [field].
  Future<RepairAttachment> uploadAttachment(
    RepairFormSession session,
    RepairField field, {
    required List<int> bytes,
    required String fileName,
  });

  /// Deletes an uploaded attachment by [fileId].
  Future<void> deleteAttachment(String fileId);

  /// Fetches attachments associated with a draft order.
  Future<List<RepairAttachment>> fetchDraftAttachments(
    String instanceId,
    String fieldName,
  );

  /// Fetches full details, logs, attachments, and actions for [order].
  Future<RepairOrder> fetchOrderDetail(RepairOrder order);

  /// Fetches full details for [orderId].
  Future<RepairOrder> fetchOrderDetailById(String orderId);

  /// Executes a workflow action on [order].
  Future<bool> executeAction(
    RepairOrder order,
    RepairAction action, {
    Map<String, dynamic>? extraValues,
  });

  /// Cancels [order] using its cancel action.
  Future<bool> cancelOrder(RepairOrder order, {RepairAction? action});

  /// Fetches authenticated image bytes from the repair platform.
  Future<Uint8List?> fetchAuthenticatedImageBytes(String url);
}
