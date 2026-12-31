import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/home_widget_service.dart';
import '../../../core/storage/local_key_value_store.dart';
import '../models/appearance_catalog.dart';
import '../models/appearance_state.dart';
import 'profile_hooks.dart';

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

  bool _isDisposed = false;

  @override
  AppearanceState build() {
    _isDisposed = false;
    ref.onDispose(() => _isDisposed = true);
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

    List<FunctionItem> homeItems = state.homeItems;
    List<FunctionItem> funcItems = state.functionItems;
    List<FunctionItem> feedItems = state.feedItems;
    List<FunctionItem> widgetItems = state.widgetItems;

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
    List<FunctionItem> items = [];
    for (var data in decoded) {
      final id = data['id'];
      final template = _masterPool.firstWhere((item) => item.id == id,
          orElse: () => const FunctionItem(
              id: 'unknown',
              label: '未知',
              icon: Icons.help_outline,
              color: Colors.grey));
      if (template.id != 'unknown') {
        items.add(FunctionItem.fromJson(data, template));
      }
    }

    // 检查是否有 masterPool 中新增的项（不在保存的列表中）
    // 老用户已保存的首页列表只有 7 项，缺的 8 项会在这里补上并默认隐藏，实现迁移
    for (var masterItem in _masterPool) {
      if (!items.any((item) => item.id == masterItem.id)) {
        // 功能页新增项默认显示，首页/小组件新增项默认隐藏（除非在首页默认显示名单里）
        final defaultVisible = isHome
            ? defaultVisibleHomeIds.contains(masterItem.id)
            : (isWidget ? false : true);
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
    try {
      await HomeWidgetService().saveWidgetQuickIds(visibleWidgetIds);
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
    final items = List<FunctionItem>.from(
      listType == 'home'
          ? state.homeItems
          : (listType == 'feed'
              ? state.feedItems
              : (listType == 'widget'
                  ? state.widgetItems
                  : state.functionItems)),
    );
    final visibleCount = items.where((e) => e.isVisible).length;

    // 1. 修正 oldIndex (UI -> 数据)
    // UI 列表中，HeaderHidden 占据了 visibleCount 这个位置
    int realOldIndex = oldIndex;
    if (oldIndex > visibleCount) {
      realOldIndex = oldIndex - 1;
    } else if (oldIndex == visibleCount) {
      return; // 拖动的是标题，忽略
    }

    // 2. 修正 newIndex (UI -> 数据)
    int realNewIndex = newIndex;
    if (newIndex > visibleCount) {
      realNewIndex = newIndex - 1;
    }

    // 处理 ReorderableListView 的 newIndex 偏移特性
    if (realNewIndex > realOldIndex) realNewIndex -= 1;

    final movedItem = items.removeAt(realOldIndex);

    // 3. 判定新可见性
    // 如果 newIndex <= visibleCount，说明被拖到了标题之前（或原位），设为可见
    // 如果 newIndex > visibleCount，说明被拖到了标题之后，设为隐藏
    bool newVisibility = movedItem.isVisible;
    if (newIndex <= visibleCount) {
      newVisibility = true;
    } else {
      newVisibility = false;
    }

    final updatedItem = movedItem.copyWith(isVisible: newVisibility);

    // 4. 插入并重新排序，确保内存中的 list 始终保持 [Visible..., Hidden...]
    items.insert(
        realNewIndex > items.length ? items.length : realNewIndex, updatedItem);

    items.sort((a, b) {
      if (a.isVisible && !b.isVisible) return -1;
      if (!a.isVisible && b.isVisible) return 1;
      return 0;
    });

    List<FunctionItem> finalItems = items;
    if (listType == 'widget') {
      finalItems = _normalizeWidgetItems(
        items,
        newestVisibleId: newVisibility ? updatedItem.id : null,
      );
    }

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
    final hiddenSet = state.hiddenFunctionGroups.toSet();
    final visible =
        state.functionGroupOrder.where((k) => !hiddenSet.contains(k)).toList();
    final hidden =
        state.functionGroupOrder.where((k) => hiddenSet.contains(k)).toList();
    final visibleCount = visible.length;
    if (oldIndex == visibleCount) return; // 拖动的是标题，忽略

    final all = [...visible, ...hidden];
    int realOldIndex = oldIndex > visibleCount ? oldIndex - 1 : oldIndex;
    if (realOldIndex < 0 || realOldIndex >= all.length) return;
    int realNewIndex = newIndex > visibleCount ? newIndex - 1 : newIndex;
    if (realNewIndex > realOldIndex) realNewIndex -= 1;
    final moving = all.removeAt(realOldIndex);
    all.insert(realNewIndex.clamp(0, all.length), moving);

    if (newIndex <= visibleCount) {
      hiddenSet.remove(moving);
    } else {
      hiddenSet.add(moving);
    }
    state = state.copyWith(
      functionGroupOrder: all,
      hiddenFunctionGroups: hiddenSet.toList(),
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
