import '../../core/services/home_widget_service.dart';
import '../../l10n/app_localizations.dart';

/// Feature-backed balance builder for [HomeWidgetService].
class HomeWidgetBalanceBuilder {
  /// Builds campus card and dormitory electricity balance data for Android widgets.
  static Future<Map<String, dynamic>> buildBalanceData(
    AppLocalizations l10n,
  ) async {
    final hasCardInfo = HomeWidgetService.cachedHasCardInfo;
    final cardSubtitle =
        hasCardInfo ? l10n.campusCardBalance : l10n.campusCardRecharge;

    final formattedRooms = <Map<String, dynamic>>[];
    for (final room in HomeWidgetService.cachedElectricityRooms) {
      final areaName = (room['areaName'] as String?) ?? '';
      final buildingName = (room['buildingName'] as String?) ?? '';
      final roomName = (room['roomName'] as String?) ?? '';
      final roomId = (room['roomId'] as String?) ?? '';
      final roomDisplayName = roomName.isNotEmpty ? roomName : roomId;
      final eleTitle =
          areaName.isNotEmpty ? areaName : l10n.dormitoryElectricity;
      final String eleSubtitle;
      if (buildingName.isNotEmpty) {
        eleSubtitle = buildingName.endsWith(roomDisplayName)
            ? buildingName
            : '$buildingName $roomDisplayName';
      } else {
        eleSubtitle = roomDisplayName;
      }

      formattedRooms.add({
        'slot': room['slot'] ?? 0,
        'title': eleTitle,
        'subtitle': eleSubtitle,
        'shortName': eleSubtitle.isNotEmpty ? eleSubtitle : eleTitle,
        'rawBalance': room['rawBalance'],
      });
    }

    return HomeWidgetService.buildBalanceMap(
      cardTitle: l10n.campusCardBalance,
      cardSubtitle: cardSubtitle,
      cardBalance: HomeWidgetService.cachedCardBalance,
      hasCardInfo: hasCardInfo,
      electricityTitle: l10n.dormitoryElectricity,
      unboundTitle: l10n.widgetUnboundDormitory,
      unboundHint: l10n.widgetTapToBindDormitory,
      rooms: formattedRooms,
    );
  }
}
