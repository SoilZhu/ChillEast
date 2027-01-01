import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/plugins/plugin_manager.dart';
import '../../../core/plugins/plugin_manifest.dart';
import '../../../core/services/home_widget_service.dart';
import '../../../core/storage/local_key_value_store.dart';
import '../../../core/theme/app_tokens.dart';
import '../models/appearance_catalog.dart';
import '../models/appearance_state.dart';
import 'profile_hooks.dart';

part 'appearance_reorder_helpers.dart';

final appearanceProvider =
    NotifierProvider<AppearanceNotifier, AppearanceState>(
  AppearanceNotifier.new,
);

class AppearanceNotifier extends Notifier<AppearanceState> {
  /// 供桌面小组件配置页复用的全量功能池（含图标与配色）。
  static List<FunctionItem> get masterPool =>
      List<FunctionItem>.unmodifiable(AppearanceCatalog.masterPool);

  static List<FunctionItem> get feedPool =>
      List<FunctionItem>.unmodifiable(AppearanceCatalog.feedPool);

  static const List<String> defaultVisibleHomeIds =
      AppearanceCatalog.defaultVisibleHomeIds;

  static const String _homeItemsKey = 'home_function_items';
  static const String _functionItemsKey = 'function_page_items';
  static const String _feedItemsKey = 'home_feed_items';
  static const String _widgetItemsKey = 'widget_function_items';
  static const String _groupOrderKey = 'function_group_order';
  static const String _hiddenGroupsKey = 'hidden_function_groups';
  static const String _feedAutoSortKey = 'feed_auto_sort';

  static List<FunctionItem> get _masterPool => AppearanceCatalog.masterPool;
  static List<FunctionItem> get _feedPool => AppearanceCatalog.feedPool;
  static List<String> _defaultGroupOrder() =>
      AppearanceCatalog.defaultGroupOrder();
  static List<FunctionItem> _getDefaultWidgetItems([List<String>? visibleIds]) =>
      AppearanceCatalog.getDefaultWidgetItems(visibleIds);
  static List<FunctionItem> _getDefaultFeedItems() =>
      AppearanceCatalog.getDefaultFeedItems();
  static List<FunctionItem> _getDefaultHomeItems() =>
      AppearanceCatalog.getDefaultHomeItems();
  static List<FunctionItem> _getDefaultFunctionItems() =>
      AppearanceCatalog.getDefaultFunctionItems();

  static IconData _resolvePluginIcon(String? iconName) {
    switch (iconName) {
      case 'local_laundry_service':
        return Icons.local_laundry_service_outlined;
      case 'water_drop':
        return Icons.water_drop_outlined;
      case 'bolt':
        return Icons.bolt_outlined;
      case 'qr_code_scanner':
        return Icons.qr_code_scanner_rounded;
      case 'build':
        return Icons.build_outlined;
      case 'shopping_bag':
        return Icons.shopping_bag_outlined;
      case 'apps':
        return Icons.apps_rounded;
      default:
        return Icons.extension_outlined;
    }
  }

  List<FunctionItem> _currentPluginPool() {
    final pluginEntries = ref.read(pluginFunctionEntriesProvider);
    return pluginEntries.map((reg) {
      final fullId =
          PluginEntry.fullActionId(reg.plugin.manifest.id, reg.entry.id);
      return FunctionItem(
        id: fullId,
        label: reg.entry.title,
        icon: _resolvePluginIcon(reg.entry.icon),
        color: AppPalette.groupLife,
        isVisible: false,
      );
    }).toList(growable: false);
  }

  List<FunctionItem> _activePool() => [..._masterPool, ..._currentPluginPool()];

  List<FunctionItem> _syncDynamicEntries(
    List<FunctionItem> current,
    List<FunctionItem> pluginPool,
  ) {
    final byId = {for (final p in pluginPool) p.id: p};
    final result = <FunctionItem>[];
    for (final item in current) {
      if (item.id.startsWith(PluginEntry.idPrefix)) {
        final active = byId[item.id];
        if (active != null) {
          result.add(active.copyWith(isVisible: item.isVisible));
        }
      } else {
        result.add(item);
      }
    }
    for (final p in pluginPool) {
      if (!result.any((e) => e.id == p.id)) {
        result.add(p.copyWith(isVisible: false));
      }
    }
    return result;
  }

  bool _isDisposed = false;

  @override
  AppearanceState build() {
    _isDisposed = false;
    ref.onDispose(() => _isDisposed = true);
    ref.listen<List<RegisteredPluginEntry>>(
      pluginFunctionEntriesProvider,
      (_, __) {
        if (!_isDisposed) {
          Future.microtask(_loadSettings);
        }
      },
    );
    Future.microtask(_loadSettings);
    return AppearanceState(
      homeItems: _getDefaultHomeItems(),
      functionItems: _getDefaultFunctionItems(),
      feedItems: _getDefaultFeedItems(),
      widgetItems: _getDefaultWidgetItems(),
      functionGroupOrder: _defaultGroupOrder(),
      hiddenFunctionGroups: const [],
    );
  }

  Future<void> _loadSettings() async {
    final prefs = ref.read(localKeyValueStoreProvider);

    final homeJson = await prefs.getString(_homeItemsKey);
    final funcJson = await prefs.getString(_functionItemsKey);
    final feedJson = await prefs.getString(_feedItemsKey);
    final widgetJson = await prefs.getString(_widgetItemsKey);

    List<FunctionItem> homeItems =
        _syncDynamicEntries(state.homeItems, _currentPluginPool());
    List<FunctionItem> funcItems = state.functionItems;
    List<FunctionItem> feedItems = state.feedItems;
    List<FunctionItem> widgetItems =
        _syncDynamicEntries(state.widgetItems, _currentPluginPool());

    if (homeJson != null) {
      try {
        final decoded = json.decode(homeJson) as List;
        homeItems = _mergeWithMaster(decoded, isHome: true);
      } catch (e) {
        debugPrint('Error loading home items: $e');
      }
    }

    if (funcJson != null) {
      try {
        final decoded = json.decode(funcJson) as List;
        funcItems = _mergeWithMaster(decoded, isHome: false);
      } catch (e) {
        debugPrint('Error loading function items: $e');
      }
    }

    if (feedJson != null) {
      try {
        final decoded = json.decode(feedJson) as List;
        feedItems = _mergeFeedItems(decoded);
      } catch (e) {
        debugPrint('Error loading feed items: $e');
      }
    }

    if (widgetJson != null) {
      try {
        final decoded = json.decode(widgetJson) as List;
        widgetItems = _mergeWithMaster(decoded, isHome: false, isWidget: true);
      } catch (e) {
        debugPrint('Error loading widget items: $e');
      }
    } else {
      final oldQuickIds = await prefs.getString(HomeWidgetService.quickIdsKey);
      if (oldQuickIds != null) {
        try {
          final decoded = json.decode(oldQuickIds) as List;
          final ids = decoded
              .map((e) => e.toString())
              .where(HomeWidgetService.allFunctionIds.contains)
              .toList();
          if (ids.isNotEmpty) {
            widgetItems = _getDefaultWidgetItems(ids);
          }
        } catch (e) {
          debugPrint('Error migrating old widget quick ids: $e');
        }
      }
    }

    // 确保小组件显示中的功能始终为 4 个（多余挤入隐藏，不足从隐藏补齐）
    widgetItems = _normalizeWidgetItems(widgetItems);

    state = state.copyWith(
      homeItems: homeItems,
      functionItems: funcItems,
      feedItems: feedItems,
      widgetItems: widgetItems,
    );

    final groupOrderJson = await prefs.getString(_groupOrderKey);
    final hiddenGroupsJson = await prefs.getString(_hiddenGroupsKey);
    if (groupOrderJson != null) {
      try {
        state = state.copyWith(
            functionGroupOrder: _mergeGroupOrder(json.decode(groupOrderJson)));
      } catch (e) {
        debugPrint('Error loading group order: $e');
      }
    }
    if (hiddenGroupsJson != null) {
      try {
        final decoded = json.decode(hiddenGroupsJson);
        if (decoded is List) {
          state = state.copyWith(
            hiddenFunctionGroups: decoded.map((e) => e.toString()).toList(),
          );
        }
      } catch (e) {
        debugPrint('Error loading hidden groups: $e');
      }
    }

    final feedAutoSort = (await prefs.getBool(_feedAutoSortKey)) ?? false;
    state = state.copyWith(feedAutoSort: feedAutoSort);
  }

  /// 备份导入后重新从持久化层加载（新功能自动合并追加）。
  Future<void> reload() async {
    await _loadSettings();
    final visibleWidgetIds =
        state.widgetItems.where((e) => e.isVisible).map((e) => e.id).toList();
    try {
      await HomeWidgetService().saveWidgetQuickIds(visibleWidgetIds);
    } catch (e) {
      debugPrint('Error syncing widget items to HomeWidgetService: $e');
    }
  }

  /// 分组顺序合并：保留用户顺序，新分组追加到末尾
  List<String> _mergeGroupOrder(dynamic decoded) {
    final validKeys = functionGroups.map((g) => g.titleKey).toSet();
    final order = <String>[];
    if (decoded is List) {
      for (final e in decoded) {
        final key = e.toString();
        if (validKeys.contains(key) && !order.contains(key)) {
          order.add(key);
        }
      }
    }
    for (final key in validKeys) {
      if (!order.contains(key)) order.add(key);
    }
    return order;
  }

  List<FunctionItem> _mergeWithMaster(List decoded,
      {required bool isHome, bool isWidget = false}) {
    final pool = (isHome || isWidget) ? _activePool() : _masterPool;
    List<FunctionItem> items = [];
    for (var data in decoded) {
      final id = data['id'];
      final template = pool.firstWhere((item) => item.id == id,
          orElse: () => const FunctionItem(
              id: 'unknown',
              label: '未知',
              icon: Icons.help_outline,
              color: Colors.grey));
      if (template.id != 'unknown') {
        items.add(FunctionItem.fromJson(data, template));
      }
    }

    // 检查是否有 pool 中新增的项（不在保存的列表中）
    // 老用户已保存的首页列表缺项会在这里补上并默认隐藏，实现迁移
    for (var masterItem in pool) {
      if (!items.any((item) => item.id == masterItem.id)) {
        // 功能页新增项默认显示，首页/小组件新增项（及插件）默认隐藏
        final isPlugin = masterItem.id.startsWith(PluginEntry.idPrefix);
        final defaultVisible = isPlugin
            ? false
            : (isHome
                ? defaultVisibleHomeIds.contains(masterItem.id)
                : (isWidget ? false : true));
        items.add(masterItem.copyWith(isVisible: defaultVisible));
      }
    }

    return items;
  }

  /// 信息流合并：保留用户顺序与显隐，新增区块默认追加为可见
  List<FunctionItem> _mergeFeedItems(List decoded) {
    final items = <FunctionItem>[];
    for (var data in decoded) {
      final id = data['id'];
      // 迁移老版本合并的 feed_balance -> feed_electricity + feed_campus_card
      if (id == 'feed_balance') {
        final visible = data['isVisible'] is bool ? data['isVisible'] as bool : true;
        for (final splitId in const ['feed_electricity', 'feed_campus_card']) {
          if (items.any((item) => item.id == splitId)) continue;
          final template = _feedPool.firstWhere((m) => m.id == splitId);
          items.add(template.copyWith(isVisible: visible));
        }
        continue;
      }
      FunctionItem? template;
      for (final master in _feedPool) {
        if (master.id == id) {
          template = master;
          break;
        }
      }
      if (template != null && !items.any((item) => item.id == template!.id)) {
        items.add(FunctionItem.fromJson(data, template));
      }
    }

    for (var masterItem in _feedPool) {
      if (!items.any((item) => item.id == masterItem.id)) {
        // 快捷功能是后加入的，老用户存档里没有，默认插到最顶部
        if (masterItem.id == 'feed_quick') {
          items.insert(0, masterItem);
        } else if (masterItem.id == 'feed_homework') {
          final agendaIdx = items.indexWhere((e) => e.id == 'feed_agenda');
          if (agendaIdx != -1) {
            items.insert(agendaIdx + 1, masterItem);
          } else {
            items.add(masterItem);
          }
        } else {
          items.add(masterItem);
        }
      }
    }

    return items;
  }

  Future<void> updateHomeItems(List<FunctionItem> items) async {
    state = state.copyWith(homeItems: items);
    _saveSettings();
  }

  Future<void> updateFunctionItems(List<FunctionItem> items) async {
    state = state.copyWith(functionItems: items);
    _saveSettings();
  }

  Future<void> updateFeedItems(List<FunctionItem> items) async {
    state = state.copyWith(feedItems: items);
    _saveSettings();
  }

  Future<void> updateWidgetItems(List<FunctionItem> items) async {
    state = state.copyWith(widgetItems: items);
    _saveSettings();
  }

  Future<void> _saveSettings() async {
    final currentState = state;
    final prefs = ref.read(localKeyValueStoreProvider);
    String enc(List<FunctionItem> list) =>
        json.encode(list.map((e) => e.toJson()).toList());
    await prefs.setString(_homeItemsKey, enc(currentState.homeItems));
    await prefs.setString(_functionItemsKey, enc(currentState.functionItems));
    await prefs.setString(_feedItemsKey, enc(currentState.feedItems));
    await prefs.setString(_widgetItemsKey, enc(currentState.widgetItems));
    await prefs.setString(
        _groupOrderKey, json.encode(currentState.functionGroupOrder));
    await prefs.setString(
        _hiddenGroupsKey, json.encode(currentState.hiddenFunctionGroups));

    final visibleWidgetIds = currentState.widgetItems
        .where((e) => e.isVisible)
        .map((e) => e.id)
        .toList();
    final dynamicMeta = <String, Map<String, dynamic>>{};
    for (final reg in ref.read(pluginFunctionEntriesProvider)) {
      final fullId =
          PluginEntry.fullActionId(reg.plugin.manifest.id, reg.entry.id);
      dynamicMeta[fullId] = {
        'label': reg.entry.title,
        'emoji': PluginEntry.emojiForIcon(reg.entry.icon),
        'icon': reg.entry.icon ?? 'extension',
        'color': 0xFF09C489,
      };
    }
    try {
      await HomeWidgetService().saveWidgetQuickIds(
        visibleWidgetIds,
        dynamicMeta: dynamicMeta,
      );
    } catch (e) {
      debugPrint('Error syncing widget items to HomeWidgetService: $e');
    }
    if (_isDisposed) return;
    ref.read(profileCloudBackupMarkDirtyProvider)();
  }

  void toggleItemVisibility(String listType, String itemId) {
    if (listType == 'home') {
      final newItems = state.homeItems.map((item) {
        if (item.id == itemId) {
          return item.copyWith(isVisible: !item.isVisible);
        }
        return item;
      }).toList();
      updateHomeItems(newItems);
    } else if (listType == 'feed') {
      final newItems = state.feedItems.map((item) {
        if (item.id == itemId) {
          return item.copyWith(isVisible: !item.isVisible);
        }
        return item;
      }).toList();
      updateFeedItems(newItems);
    } else if (listType == 'widget') {
      final target = state.widgetItems.firstWhere(
        (item) => item.id == itemId,
        orElse: () => const FunctionItem(
            id: '', label: '', icon: Icons.help_outline, color: Colors.grey),
      );
      if (target.id.isEmpty) return;
      final currentVisibleCount =
          state.widgetItems.where((e) => e.isVisible).length;
      // 保持小组件显示区始终为 4 个：若当前 <= 4 个且试图隐藏已显示项，直接忽略
      if (target.isVisible && currentVisibleCount <= 4) {
        return;
      }
      final newItems = state.widgetItems.map((item) {
        if (item.id == itemId) {
          return item.copyWith(isVisible: !item.isVisible);
        }
        return item;
      }).toList();
      updateWidgetItems(
        _normalizeWidgetItems(newItems, newestVisibleId: itemId),
      );
    } else {
      final newItems = state.functionItems.map((item) {
        if (item.id == itemId) {
          return item.copyWith(isVisible: !item.isVisible);
        }
        return item;
      }).toList();
      updateFunctionItems(newItems);
    }
  }

  void reorderItems(String listType, int oldIndex, int newIndex) {
    final source = listType == 'home'
        ? state.homeItems
        : (listType == 'feed'
            ? state.feedItems
            : (listType == 'widget'
                ? state.widgetItems
                : state.functionItems));
    final finalItems = computeReorderedFunctionItems(
      sourceItems: source,
      oldIndex: oldIndex,
      newIndex: newIndex,
      normalizeWidget: _normalizeWidgetItems,
      isWidgetList: listType == 'widget',
    );
    if (finalItems == null) return;
    if (listType == 'home') {
      updateHomeItems(finalItems);
    } else if (listType == 'feed') {
      updateFeedItems(finalItems);
    } else if (listType == 'widget') {
      updateWidgetItems(finalItems);
    } else {
      updateFunctionItems(finalItems);
    }
  }

  /// 功能排序（大模块模式）：整组拖拽排序，拖过隐藏线切换显隐
  /// [oldIndex]/[newIndex] 为 UI 层索引（含 header_hidden 占位）
  void reorderFunctionGroups(int oldIndex, int newIndex) {
    final result = computeReorderedFunctionGroups(
      currentOrder: state.functionGroupOrder,
      currentHidden: state.hiddenFunctionGroups,
      oldIndex: oldIndex,
      newIndex: newIndex,
    );
    if (result == null) return;
    state = state.copyWith(
      functionGroupOrder: result.order,
      hiddenFunctionGroups: result.hidden,
    );
    _saveSettings();
  }

  Future<void> updateFeedAutoSort(bool value) async {
    state = state.copyWith(feedAutoSort: value);
    final prefs = ref.read(localKeyValueStoreProvider);
    await prefs.setBool(_feedAutoSortKey, value);
    if (_isDisposed) return;
    ref.read(profileCloudBackupMarkDirtyProvider)();
  }

  /// 保持小组件显示区始终为 4 个：多余挤入隐藏区顶部，不足从隐藏区顶部补齐。
  List<FunctionItem> _normalizeWidgetItems(
    List<FunctionItem> items, {
    String? newestVisibleId,
  }) {
    final visible = items.where((e) => e.isVisible).toList();
    final hidden = items.where((e) => !e.isVisible).toList();
    while (visible.length > 4) {
      final int squeezeIndex = (newestVisibleId != null &&
              visible.last.id == newestVisibleId &&
              visible.length > 1)
          ? visible.length - 2
          : visible.length - 1;
      final squeezed =
          visible.removeAt(squeezeIndex).copyWith(isVisible: false);
      hidden.insert(0, squeezed);
    }
    while (visible.length < 4 && hidden.isNotEmpty) {
      final promoted = hidden.removeAt(0).copyWith(isVisible: true);
      visible.add(promoted);
    }
    return [...visible, ...hidden];
  }
}
