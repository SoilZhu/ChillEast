part of 'appearance_provider.dart';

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
  int realOldIndex = oldIndex;
  if (oldIndex > visibleCount) {
    realOldIndex = oldIndex - 1;
  } else if (oldIndex == visibleCount) {
    return null; // 拖动的是标题，忽略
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
  final newVisibility = newIndex <= visibleCount;
  final updatedItem = movedItem.copyWith(isVisible: newVisibility);

  // 4. 插入并重新排序，确保内存中的 list 始终保持 [Visible..., Hidden...]
  items.insert(
    realNewIndex > items.length ? items.length : realNewIndex,
    updatedItem,
  );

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
  int realOldIndex = oldIndex > visibleCount ? oldIndex - 1 : oldIndex;
  if (realOldIndex < 0 || realOldIndex >= all.length) return null;
  int realNewIndex = newIndex > visibleCount ? newIndex - 1 : newIndex;
  if (realNewIndex > realOldIndex) realNewIndex -= 1;
  final moving = all.removeAt(realOldIndex);
  all.insert(realNewIndex.clamp(0, all.length), moving);

  if (newIndex <= visibleCount) {
    hiddenSet.remove(moving);
  } else {
    hiddenSet.add(moving);
  }
  return (order: all, hidden: hiddenSet.toList());
}
