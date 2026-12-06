import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final updateServiceProvider = Provider<UpdateService>((ref) => UpdateService());

/// Web no-op stub for [UpdateService] (APK updates are Android-only).
class UpdateService {
  static Future<void> cleanHistoricalApks({String? excludePath}) async {}

  Future<void> checkUpdate(
    BuildContext context, {
    bool showNoUpdate = false,
  }) async {}

  static bool isNewerVersion(String latest, String current) => false;

  Future<void> startDownload(
    BuildContext context,
    String url,
    String version, {
    bool isForceUpdate = false,
  }) async {}
}
