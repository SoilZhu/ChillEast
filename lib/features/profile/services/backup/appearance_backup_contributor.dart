import 'dart:convert';

import '../../../../core/services/home_widget_service.dart';
import '../../models/appearance_state.dart';
import '../../providers/appearance_provider.dart';
import 'backup_contributor.dart';
import 'backup_storage_utils.dart';

/// Exports, reconciles, and preserves unknown items for `settings.appearance`.
class AppearanceBackupContributor extends BackupContributor {
  const AppearanceBackupContributor();

  static const Set<String> knownAppearanceKeys = {
    'homeItems',
    'functionItems',
    'feedItems',
    'widgetItems',
    'functionGroupOrder',
    'hiddenFunctionGroups',
    'feedAutoSort',
  };

  @override
  String get id => 'appearance';

  @override
  Set<String> get knownSettingsKeys => const {'appearance'};

  @override
  Set<String> get nestedUnknownSettingsKeys => const {'appearance'};

  @override
  Future<void> exportSettings(
    BackupContext context,
    Map<String, dynamic> settings,
  ) async {
    final prefs = context.prefs;
    settings['appearance'] = {
      'homeItems':
          BackupStorageUtils.decodeJson(prefs.getString('home_function_items')),
      'functionItems':
          BackupStorageUtils.decodeJson(prefs.getString('function_page_items')),
      'feedItems':
          BackupStorageUtils.decodeJson(prefs.getString('home_feed_items')),
      'widgetItems': BackupStorageUtils.decodeJson(
          prefs.getString('widget_function_items')),
      'functionGroupOrder': BackupStorageUtils.decodeJson(
          prefs.getString('function_group_order')),
      'hiddenFunctionGroups': BackupStorageUtils.decodeJson(
          prefs.getString('hidden_function_groups')),
      'feedAutoSort': prefs.getBool('feed_auto_sort') ?? false,
    };
  }

  @override
  Future<void> importSettings(
    BackupContext context,
    Map<String, dynamic> settings,
  ) async {
    if (!settings.containsKey('appearance')) return;
    final appearance = settings['appearance'] is Map
        ? Map<String, dynamic>.from(settings['appearance'] as Map)
        : <String, dynamic>{};

    final prefs = context.prefs;
    final masterIds = AppearanceNotifier.masterPool.map((e) => e.id).toList();
    final defaultHomeVis = {
      for (final id in masterIds)
        id: AppearanceNotifier.defaultVisibleHomeIds.contains(id)
    };
    final defaultFuncVis = {for (final id in masterIds) id: true};
    final defaultWidgetVis = {
      for (final id in masterIds)
        id: HomeWidgetService.defaultQuickIds.contains(id)
    };

    if (appearance.containsKey('homeItems')) {
      final localList =
          BackupStorageUtils.decodeJson(prefs.getString('home_function_items'));
      final merged = reconcileFunctionItems(
        cloudList: appearance['homeItems'],
        localList: localList,
        masterIds: masterIds,
        defaultVisibility: defaultHomeVis,
      );
      await prefs.setString('home_function_items', jsonEncode(merged));
    }

    if (appearance.containsKey('functionItems')) {
      final localList =
          BackupStorageUtils.decodeJson(prefs.getString('function_page_items'));
      final merged = reconcileFunctionItems(
        cloudList: appearance['functionItems'],
        localList: localList,
        masterIds: masterIds,
        defaultVisibility: defaultFuncVis,
      );
      await prefs.setString('function_page_items', jsonEncode(merged));
    }

    if (appearance.containsKey('feedItems')) {
      final feedIds = AppearanceNotifier.feedPool.map((e) => e.id).toList();
      final defaultFeedVis = {for (final id in feedIds) id: true};
      final localList =
          BackupStorageUtils.decodeJson(prefs.getString('home_feed_items'));
      final merged = reconcileFunctionItems(
        cloudList: appearance['feedItems'],
        localList: localList,
        masterIds: feedIds,
        defaultVisibility: defaultFeedVis,
      );
      await prefs.setString('home_feed_items', jsonEncode(merged));
    }

    if (appearance.containsKey('feedAutoSort')) {
      await prefs.setBool('feed_auto_sort', appearance['feedAutoSort'] == true);
    }

    if (appearance.containsKey('widgetItems')) {
      final localList = BackupStorageUtils.decodeJson(
          prefs.getString('widget_function_items'));
      final merged = reconcileFunctionItems(
        cloudList: appearance['widgetItems'],
        localList: localList,
        masterIds: masterIds,
        defaultVisibility: defaultWidgetVis,
      );
      await prefs.setString('widget_function_items', jsonEncode(merged));

      var quickIds = merged
          .where((item) => item['isVisible'] == true)
          .map((item) => item['id']?.toString())
          .where((id) =>
              id != null && HomeWidgetService.allFunctionIds.contains(id))
          .take(4)
          .cast<String>()
          .toList();
      if (quickIds.isEmpty) {
        quickIds = List<String>.from(HomeWidgetService.defaultQuickIds);
        for (final item in merged) {
          if (quickIds.contains(item['id']?.toString())) {
            item['isVisible'] = true;
          }
        }
        await prefs.setString('widget_function_items', jsonEncode(merged));
      }
      await prefs.setString(
          HomeWidgetService.quickIdsKey, jsonEncode(quickIds));
    }

    if (appearance.containsKey('functionGroupOrder')) {
      final validKeys = functionGroups.map((g) => g.titleKey).toList();
      final localOrder = BackupStorageUtils.decodeJson(
          prefs.getString('function_group_order'));
      final mergedOrder = reconcileKeys(
        cloudList: appearance['functionGroupOrder'],
        localList: localOrder,
        validMasterKeys: validKeys,
      );
      await prefs.setString('function_group_order', jsonEncode(mergedOrder));
    }

    if (appearance.containsKey('hiddenFunctionGroups')) {
      final validKeys = functionGroups.map((g) => g.titleKey).toSet();
      final raw = appearance['hiddenFunctionGroups'];
      if (raw is List) {
        final filtered = raw
            .map((e) => e.toString())
            .where(validKeys.contains)
            .toSet()
            .toList();
        await prefs.setString('hidden_function_groups', jsonEncode(filtered));
      }
    }
  }

  @override
  void extractUnknownSettings(
    Map<dynamic, dynamic> rawSettings,
    Map<String, dynamic> unknownSettings,
  ) {
    final rawApp = rawSettings['appearance'];
    if (rawApp is! Map) return;

    final unknownApp = <String, dynamic>{};
    for (final entry in rawApp.entries) {
      final key = entry.key.toString();
      if (!knownAppearanceKeys.contains(key)) {
        unknownApp[key] = entry.value;
      }
    }

    final masterIds = AppearanceNotifier.masterPool.map((e) => e.id).toSet();
    final feedIds = AppearanceNotifier.feedPool.map((e) => e.id).toSet();
    final validGroupKeys = functionGroups.map((g) => g.titleKey).toSet();

    final unknownListItems = <String, dynamic>{};

    for (final listKey in ['homeItems', 'functionItems', 'widgetItems']) {
      _collectUnknownMapItems(
          rawApp[listKey], listKey, masterIds, unknownListItems);
    }
    _collectUnknownMapItems(
        rawApp['feedItems'], 'feedItems', feedIds, unknownListItems);

    for (final groupKey in ['functionGroupOrder', 'hiddenFunctionGroups']) {
      final rawGroups = rawApp[groupKey];
      if (rawGroups is List) {
        final unknownGroups = rawGroups
            .map((e) => e?.toString())
            .where((k) => k != null && !validGroupKeys.contains(k))
            .cast<String>()
            .toList();
        if (unknownGroups.isNotEmpty) {
          unknownListItems[groupKey] = unknownGroups;
        }
      }
    }

    if (unknownListItems.isNotEmpty) {
      unknownApp['_unknownListItems'] = unknownListItems;
    }

    if (unknownApp.isNotEmpty) {
      unknownSettings['appearance'] = unknownApp;
    }
  }

  @override
  void mergeUnknownSettings(
    Map<String, dynamic> baseSettings,
    Map<dynamic, dynamic> unknownSettings,
  ) {
    final unknownApp = unknownSettings['appearance'];
    if (unknownApp is! Map) return;

    final baseApp = baseSettings['appearance'] is Map
        ? Map<String, dynamic>.from(baseSettings['appearance'] as Map)
        : <String, dynamic>{};

    for (final entry in unknownApp.entries) {
      final key = entry.key.toString();
      if (key != '_unknownListItems') {
        baseApp[key] = entry.value;
      }
    }

    final unknownListItems = unknownApp['_unknownListItems'];
    if (unknownListItems is Map) {
      for (final listKey in [
        'homeItems',
        'functionItems',
        'widgetItems',
        'feedItems',
      ]) {
        _mergeUnknownMapItems(baseApp, unknownListItems, listKey);
      }
      for (final groupKey in ['functionGroupOrder', 'hiddenFunctionGroups']) {
        _mergeUnknownStringKeys(baseApp, unknownListItems, groupKey);
      }
    }

    baseSettings['appearance'] = baseApp;
  }

  static void _collectUnknownMapItems(
    dynamic rawList,
    String listKey,
    Set<String> knownIds,
    Map<String, dynamic> target,
  ) {
    if (rawList is! List) return;
    final items = rawList
        .whereType<Map>()
        .where((item) {
          final id = item['id']?.toString();
          return id != null && !knownIds.contains(id);
        })
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    if (items.isNotEmpty) {
      target[listKey] = items;
    }
  }

  static void _mergeUnknownMapItems(
    Map<String, dynamic> baseApp,
    Map<dynamic, dynamic> unknownListItems,
    String listKey,
  ) {
    final unknownItems = unknownListItems[listKey];
    if (unknownItems is! List || unknownItems.isEmpty) return;

    final baseList = baseApp[listKey] is List
        ? List<Map<String, dynamic>>.from((baseApp[listKey] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e)))
        : <Map<String, dynamic>>[];
    final existingIds = baseList.map((e) => e['id']?.toString()).toSet();

    for (final item in unknownItems) {
      if (item is Map) {
        final id = item['id']?.toString();
        if (id != null && !existingIds.contains(id)) {
          baseList.add(Map<String, dynamic>.from(item));
          existingIds.add(id);
        }
      }
    }
    baseApp[listKey] = baseList;
  }

  static void _mergeUnknownStringKeys(
    Map<String, dynamic> baseApp,
    Map<dynamic, dynamic> unknownListItems,
    String groupKey,
  ) {
    final unknownGroups = unknownListItems[groupKey];
    if (unknownGroups is! List || unknownGroups.isEmpty) return;

    final baseList = baseApp[groupKey] is List
        ? List<String>.from(
            (baseApp[groupKey] as List).map((e) => e.toString()))
        : <String>[];
    final existingSet = baseList.toSet();

    for (final g in unknownGroups) {
      final str = g.toString();
      if (!existingSet.contains(str)) {
        baseList.add(str);
        existingSet.add(str);
      }
    }
    baseApp[groupKey] = baseList;
  }

  /// Reconciles function items between cloud and local lists.
  static List<Map<String, dynamic>> reconcileFunctionItems({
    required dynamic cloudList,
    required dynamic localList,
    required List<String> masterIds,
    required Map<String, bool> defaultVisibility,
  }) {
    final masterSet = masterIds.toSet();
    final localMap = <String, Map<String, dynamic>>{};
    final localOrder = <String>[];

    if (localList is List) {
      for (final item in localList) {
        if (item is Map) {
          final id = item['id']?.toString();
          if (id != null && masterSet.contains(id)) {
            localMap[id] = Map<String, dynamic>.from(item);
            localOrder.add(id);
          }
        }
      }
    }

    final result = <Map<String, dynamic>>[];
    final addedIds = <String>{};

    if (cloudList is List) {
      for (final item in cloudList) {
        if (item is Map) {
          final id = item['id']?.toString();
          if (id != null && masterSet.contains(id) && !addedIds.contains(id)) {
            final isVisible = item['isVisible'];
            result.add({
              'id': id,
              'isVisible': isVisible is bool
                  ? isVisible
                  : (localMap[id]?['isVisible'] ??
                      defaultVisibility[id] ??
                      false),
            });
            addedIds.add(id);
          }
        }
      }
    }

    for (final id in localOrder) {
      if (!addedIds.contains(id)) {
        result.add(localMap[id]!);
        addedIds.add(id);
      }
    }

    return result;
  }

  /// Reconciles ordered group keys between cloud, local, and master keys.
  static List<String> reconcileKeys({
    required dynamic cloudList,
    required dynamic localList,
    required List<String> validMasterKeys,
  }) {
    final validSet = validMasterKeys.toSet();
    final result = <String>[];
    final added = <String>{};

    void addFrom(dynamic list) {
      if (list is! List) return;
      for (final item in list) {
        final k = item.toString();
        if (validSet.contains(k) && !added.contains(k)) {
          result.add(k);
          added.add(k);
        }
      }
    }

    addFrom(cloudList);
    addFrom(localList);

    for (final k in validMasterKeys) {
      if (!added.contains(k)) {
        result.add(k);
        added.add(k);
      }
    }

    return result;
  }
}
