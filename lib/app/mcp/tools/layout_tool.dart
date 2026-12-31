import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mcp/models/mcp_tool.dart';
import '../../../features/profile/models/appearance_state.dart';
import '../../../features/profile/providers/appearance_provider.dart';

/// MCP Tool: 界面布局、功能入口与桌面小组件管理 (manage_layout)
class LayoutTool {
  static const String toolName = 'manage_layout';
  static const List<String> validListTypes = [
    'home',
    'functions',
    'feed',
    'widget',
  ];

  static McpTool create({required Ref ref}) {
    return McpTool(
      name: toolName,
      description: '查看或调整首页快捷按键、功能页入口、首页信息流区块与桌面小组件的显隐和排序，'
          '以及开关首页信息流自动排序。\n'
          '操作动作：\n'
          '- get：查看指定列表（或全部列表）当前可见/隐藏项及顺序、信息流自动排序状态；\n'
          '- set_visibility：显示或隐藏指定项（桌面小组件固定保持 4 个可见项）；\n'
          '- reorder：将指定项移动到目标可见位置（0 开始，置为可见并按顺序插入）；\n'
          '- set_feed_auto_sort：开关首页信息流自动排序。',
      inputSchema: {
        'type': 'object',
        'properties': {
          'action': {
            'type': 'string',
            'enum': ['get', 'set_visibility', 'reorder', 'set_feed_auto_sort'],
            'description': '操作类型，默认为 get。',
            'default': 'get',
          },
          'list_type': {
            'type': 'string',
            'enum': ['home', 'functions', 'feed', 'widget'],
            'description':
                '布局列表类型：home(首页快捷按键)、functions(功能页入口)、feed(首页信息流区块)、widget(桌面小组件快捷入口)。',
          },
          'item_id': {
            'type': 'string',
            'description': '功能或区块 ID（可先通过 action=get 获取合法 ID 列表）。',
          },
          'visible': {
            'type': 'boolean',
            'description': '当 action=set_visibility 时，true 为显示，false 为隐藏。',
          },
          'position': {
            'type': 'integer',
            'minimum': 0,
            'description': '当 action=reorder 时，目标位置索引（从 0 开始）。',
          },
          'feed_auto_sort': {
            'type': 'boolean',
            'description': '当 action=set_feed_auto_sort 时，true 开启自动排序，false 关闭。',
          },
        },
      },
      handler: (arguments) async {
        final action =
            arguments['action']?.toString().trim().toLowerCase() ?? 'get';
        final listType =
            arguments['list_type']?.toString().trim().toLowerCase() ?? '';
        final notifier = ref.read(appearanceProvider.notifier);
        final state = ref.read(appearanceProvider);

        if (action == 'get') {
          if (listType.isNotEmpty) {
            if (!validListTypes.contains(listType)) {
              return McpToolResult.error(
                '无效的 list_type: "$listType"，请使用 home / functions / feed / widget',
              );
            }
            return McpToolResult.json({
              'success': true,
              'list_type': listType,
              'items': _serializeItems(_getItems(state, listType)),
              if (listType == 'feed') 'feed_auto_sort': state.feedAutoSort,
            });
          }

          return McpToolResult.json({
            'success': true,
            'feed_auto_sort': state.feedAutoSort,
            'home': _serializeItems(state.homeItems),
            'functions': _serializeItems(state.functionItems),
            'feed': _serializeItems(state.feedItems),
            'widget': _serializeItems(state.widgetItems),
          });
        }

        if (action == 'set_feed_auto_sort') {
          final raw = arguments['feed_auto_sort'];
          if (raw is! bool) {
            return McpToolResult.error(
              'set_feed_auto_sort 必须提供布尔值 feed_auto_sort',
            );
          }
          await notifier.updateFeedAutoSort(raw);
          return McpToolResult.json({
            'success': true,
            'feed_auto_sort': raw,
            'message': '首页信息流自动排序已${raw ? "开启" : "关闭"}',
          });
        }

        if (!validListTypes.contains(listType)) {
          return McpToolResult.error(
            '请提供有效的 list_type（home / functions / feed / widget）',
          );
        }

        final itemId = arguments['item_id']?.toString().trim() ?? '';
        if (itemId.isEmpty) {
          return McpToolResult.error('请提供 item_id（可先调用 action=get 查看）');
        }

        final currentItems = _getItems(state, listType);
        final currentIndex =
            currentItems.indexWhere((item) => item.id == itemId);
        if (currentIndex == -1) {
          final available =
              currentItems.map((e) => '${e.id}(${e.label})').join('、');
          return McpToolResult.error(
            '在 $listType 中未找到 item_id "$itemId"。可选项：$available',
          );
        }

        final target = currentItems[currentIndex];

        if (action == 'set_visibility') {
          final visible = arguments['visible'];
          if (visible is! bool) {
            return McpToolResult.error('set_visibility 必须提供布尔值 visible');
          }
          if (target.isVisible == visible) {
            return McpToolResult.json({
              'success': true,
              'list_type': listType,
              'item_id': itemId,
              'visible': visible,
              'message': '「${target.label}」当前已经是${visible ? "显示" : "隐藏"}状态',
            });
          }
          if (listType == 'widget' &&
              !visible &&
              currentItems.where((e) => e.isVisible).length <= 4) {
            return McpToolResult.error(
              '桌面小组件固定保持 4 个显示项，请先显示其他功能来替换「${target.label}」',
            );
          }
          notifier.toggleItemVisibility(listType, itemId);
          return McpToolResult.json({
            'success': true,
            'list_type': listType,
            'item_id': itemId,
            'visible': visible,
            'message': '已将「${target.label}」设为${visible ? "显示" : "隐藏"}',
          });
        }

        if (action == 'reorder') {
          final rawPos = arguments['position'];
          if (rawPos is! num) {
            return McpToolResult.error('reorder 必须提供整数 position（从 0 开始）');
          }
          final visibleCount = currentItems.where((e) => e.isVisible).length;
          final uiOldIndex =
              currentIndex >= visibleCount ? currentIndex + 1 : currentIndex;
          final clampedPos = rawPos.toInt().clamp(0, visibleCount);
          notifier.reorderItems(listType, uiOldIndex, clampedPos);
          return McpToolResult.json({
            'success': true,
            'list_type': listType,
            'item_id': itemId,
            'position': clampedPos,
            'message': '已将「${target.label}」移动到第 ${clampedPos + 1} 位',
          });
        }

        return McpToolResult.error(
          '未知操作 action: "$action"，请使用 get / set_visibility / reorder / set_feed_auto_sort',
        );
      },
    );
  }

  static List<FunctionItem> _getItems(AppearanceState state, String listType) =>
      switch (listType) {
        'home' => state.homeItems,
        'feed' => state.feedItems,
        'widget' => state.widgetItems,
        _ => state.functionItems,
      };

  static List<Map<String, dynamic>> _serializeItems(List<FunctionItem> items) {
    return [
      for (var i = 0; i < items.length; i++)
        {
          'index': i,
          'id': items[i].id,
          'label': items[i].label,
          'visible': items[i].isVisible,
        },
    ];
  }
}
