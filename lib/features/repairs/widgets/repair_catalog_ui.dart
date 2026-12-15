import 'package:flutter/material.dart';
import 'package:chilleast_core/chilleast_core.dart';

/// UI presentation helpers for [RepairCatalog], keeping `repair_models.dart`
/// and `repair_service.dart` free of Flutter Material dependencies.
extension RepairCatalogUi on RepairCatalog {
  Color get color {
    switch (id) {
      case '5bbbaf0a-b7b7-11eb-b305-4bcc6b2984af':
        return const Color(0xFFEF6C00);
      case 'b4435ca0-99f6-11ec-bf7a-177427586306':
        return const Color(0xFF1976D2);
      case 'f11e3e78-9ace-11ec-9f07-f7b2f4ca88d7':
        return const Color(0xFFD84315);
      case 'ffa62964-9539-11ec-a409-0f7763ad71f7':
        return const Color(0xFF00897B);
      default:
        return const Color(0xFF00897B);
    }
  }

  IconData get icon {
    switch (id) {
      case '5bbbaf0a-b7b7-11eb-b305-4bcc6b2984af':
        return Icons.home_repair_service_outlined;
      case 'b4435ca0-99f6-11ec-bf7a-177427586306':
        return Icons.wifi_tethering_error_rounded;
      case 'f11e3e78-9ace-11ec-9f07-f7b2f4ca88d7':
        return Icons.devices_other_outlined;
      case 'ffa62964-9539-11ec-a409-0f7763ad71f7':
        return Icons.apps_outlined;
      default:
        return Icons.home_repair_service_outlined;
    }
  }
}
