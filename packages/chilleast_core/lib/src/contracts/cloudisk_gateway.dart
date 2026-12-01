import '../models/cloudisk_models.dart';

/// Pure-Dart gateway interface for Chaoxing Cloudisk (`pan-yz.cldisk.com`).
abstract interface class CloudiskGateway {
  /// Invalidates cached cloudisk session parameters.
  void invalidateSession();

  /// Ensures a valid [CloudiskSession], performing SSO redirect chain if needed.
  Future<CloudiskSession> ensureSession({bool forceRefresh = false});

  /// Lists entries inside [parentId].
  Future<CloudiskListResult> listRes({
    required String parentId,
    int page = 1,
    int size = 60,
  });

  /// Uploads a JSON/byte file into [folderId] and returns server receipt metadata.
  Future<Map<String, dynamic>> uploadJson({
    required String folderId,
    required String filename,
    required List<int> bytes,
  });

  /// Deletes a resource from cloudisk.
  Future<void> deleteRes({
    required String resid,
    required String encryptedId,
    required String puid,
  });

  /// Downloads file bytes for [resid].
  Future<List<int>> downloadBytes({
    required String resid,
    required String encryptedId,
    required String puid,
    required String folderId,
  });
}
