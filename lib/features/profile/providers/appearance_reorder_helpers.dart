part of 'appearance_provider.dart';

IconData _resolvePluginIcon(String? iconName) {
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

/// 保持小组件显示区始终为 4 个：多余挤入隐藏区顶部，不足从隐藏区顶部补齐。
List<FunctionItem> _normalizeWidgetItemsHelper(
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

List<FunctionItem> _buildPluginPoolHelper(Ref ref) {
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

/// Pure reorder computation helper for home/feed/widget/function item lists.
List<FunctionItem>? computeReorderedFunctionItems({
  required List<FunctionItem> sourceItems,
  required int oldIndex,
  required int newIndex,
  required List<FunctionItem> Function(
    List<FunctionItem> items, {
    String? newestVisibleId,
  }) normalizeWidget,
  required bool isWidgetList,
}) {
  final items = List<FunctionItem>.from(sourceItems);
  final visibleCount = items.where((e) => e.isVisible).length;

  // 1. 修正 oldIndex (UI -> 数据)
  // UI 列表中，HeaderHidden 占据了 visibleCount 这个位置
  final int realOldIndex;
  if (oldIndex > visibleCount) {
    realOldIndex = oldIndex - 1;
  } else if (oldIndex == visibleCount) {
    return null; // 拖动的是标题，忽略
  } else {
    realOldIndex = oldIndex;
  }
  if (realOldIndex < 0 || realOldIndex >= items.length) return null;

  // 2. 判定新可见性与数据索引 (onReorderItem 传入的 newIndex 已扣除移除项偏移)
  // 移除可见区内的项后，HeaderHidden 在 UI 列表中的位置会前移一位至 visibleCount - 1
  final headerIndexAfterRemoval =
      oldIndex < visibleCount ? visibleCount - 1 : visibleCount;
  final newVisibility = newIndex <= headerIndexAfterRemoval;
  final realNewIndex = newVisibility ? newIndex : newIndex - 1;

  final movedItem = items.removeAt(realOldIndex);
  final updatedItem = movedItem.copyWith(isVisible: newVisibility);

  // 3. 插入并重新排序，确保内存中的 list 始终保持 [Visible..., Hidden...]
  items.insert(realNewIndex.clamp(0, items.length), updatedItem);

  items.sort((a, b) {
    if (a.isVisible && !b.isVisible) return -1;
    if (!a.isVisible && b.isVisible) return 1;
    return 0;
  });

  if (isWidgetList) {
    return normalizeWidget(
      items,
      newestVisibleId: newVisibility ? updatedItem.id : null,
    );
  }
  return items;
}

/// Pure reorder computation helper for grouped function module ordering.
({List<String> order, List<String> hidden})? computeReorderedFunctionGroups({
  required List<String> currentOrder,
  required List<String> currentHidden,
  required int oldIndex,
  required int newIndex,
}) {
  final hiddenSet = currentHidden.toSet();
  final visible = currentOrder.where((k) => !hiddenSet.contains(k)).toList();
  final hidden = currentOrder.where((k) => hiddenSet.contains(k)).toList();
  final visibleCount = visible.length;
  if (oldIndex == visibleCount) return null; // 拖动的是标题，忽略

  final all = [...visible, ...hidden];
  final realOldIndex = oldIndex > visibleCount ? oldIndex - 1 : oldIndex;
  if (realOldIndex < 0 || realOldIndex >= all.length) return null;
  final headerIndexAfterRemoval =
      oldIndex < visibleCount ? visibleCount - 1 : visibleCount;
  final isVisible = newIndex <= headerIndexAfterRemoval;
  final realNewIndex = isVisible ? newIndex : newIndex - 1;
  final moving = all.removeAt(realOldIndex);
  all.insert(realNewIndex.clamp(0, all.length), moving);

  if (isVisible) {
    hiddenSet.remove(moving);
  } else {
    hiddenSet.add(moving);
  }
  return (order: all, hidden: hiddenSet.toList());
}
