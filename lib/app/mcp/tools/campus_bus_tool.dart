import 'package:chilleast_core/chilleast_core.dart';

import '../../../core/mcp/models/mcp_tool.dart';

/// MCP Tool: 校车实时追踪与站点查询 (query_campus_bus)
class CampusBusTool {
  static const String toolName = 'query_campus_bus';
  static const String serviceHours = '07:00 – 21:30';

  static McpTool create({
    CampusBusGateway? gateway,
    CampusBusTracker? tracker,
  }) {
    final busTracker = tracker ?? CampusBusTracker();

    return McpTool(
      name: toolName,
      description:
          '查询校园巴士（小白车）实时位置、运营状态与预计到站时间。支持按目标站点名称查询内环(顺时针)/外环(逆时针)最近来车及预计分钟数，也可列出全部站点。',
      inputSchema: {
        'type': 'object',
        'properties': {
          'action': {
            'type': 'string',
            'enum': ['live', 'stops'],
            'description':
                '操作类型：live(查询实时车辆与到站预计, 默认), stops(列出内环/外环全部站点)。',
            'default': 'live',
          },
          'stop': {
            'type': 'string',
            'description': '目标站点名称或关键词（如“图书馆”、“十一教”、“修业”）。传入后会计算到该站的预计到站时间。',
          },
          'line': {
            'type': 'string',
            'enum': ['all', 'inner', 'outer'],
            'description': '线路过滤：all(全部, 默认), inner(内环/顺时针), outer(外环/逆时针)。',
            'default': 'all',
          },
        },
      },
      handler: (arguments) async {
        final action = (arguments['action'] as String?)?.trim() ?? 'live';
        final lineFilter = (arguments['line'] as String?)?.trim() ?? 'all';

        if (action == 'stops') {
          return McpToolResult.json({
            'success': true,
            'serviceHours': serviceHours,
            'routes': [
              if (lineFilter == 'all' || lineFilter == 'inner')
                {
                  'line': 0,
                  'name': '内环(顺时针)',
                  'stops': busTracker.routes[0].stops
                      .map((s) => s.name)
                      .toList(),
                },
              if (lineFilter == 'all' || lineFilter == 'outer')
                {
                  'line': 1,
                  'name': '外环(逆时针)',
                  'stops': busTracker.routes[1].stops
                      .map((s) => s.name)
                      .toList(),
                },
            ],
          });
        }

        if (gateway == null) {
          return McpToolResult.error('校车实时服务未初始化');
        }

        try {
          final snapshot = await gateway.fetchLiveGps();
          final vehicles = busTracker.process(snapshot);
          final stopQuery = (arguments['stop'] as String?)?.trim() ?? '';

          final filteredVehicles = vehicles.where((v) {
            if (lineFilter == 'inner') return v.line == 0;
            if (lineFilter == 'outer') return v.line == 1;
            return true;
          }).toList();

          final result = <String, dynamic>{
            'success': true,
            'serviceHours': serviceHours,
            'activeVehicleCount':
                filteredVehicles.where((v) => !v.offline).length,
            'totalVehicleCount': filteredVehicles.length,
            'vehicles': filteredVehicles
                .map((v) => {
                      'id': v.id,
                      'line': v.line,
                      'lineName': _lineName(v.line),
                      'moving': v.moving,
                      'offline': v.offline,
                      'nearText': v.nearText,
                    })
                .toList(),
          };

          if (stopQuery.isNotEmpty) {
            final lineIndices = switch (lineFilter) {
              'inner' => [0],
              'outer' => [1],
              _ => [0, 1],
            };
            final arrivalsByLine = <Map<String, dynamic>>[];
            String? matchedStopName;

            for (final lineIdx in lineIndices) {
              final stop = _matchStop(busTracker.routes[lineIdx].stops, stopQuery);
              if (stop == null) continue;
              matchedStopName ??= stop.name;
              final arrivals = busTracker.estimateArrivals(
                vehicles: vehicles,
                targetStop: stop,
                line: lineIdx,
              );
              arrivalsByLine.add({
                'line': lineIdx,
                'lineName': _lineName(lineIdx),
                'stopName': stop.name,
                'arrivals': arrivals
                    .take(3)
                    .map((a) => {
                          'busId': a.busId,
                          'minutes': a.minutes,
                          'stopsAway': a.stopsAway,
                          'meters': a.meters.round(),
                          'moving': a.moving,
                        })
                    .toList(),
              });
            }

            result['matchedStop'] = matchedStopName;
            result['arrivalsByLine'] = arrivalsByLine;
            if (matchedStopName == null) {
              result['stopMatchHint'] =
                  '未找到匹配“$stopQuery”的站点，可调用 action=stops 查看全部站点名称。';
            }
          }

          return McpToolResult.json(result);
        } catch (e) {
          return McpToolResult.error('查询校车实时位置失败: $e');
        }
      },
    );
  }

  static String _lineName(int line) => switch (line) {
        0 => '内环(顺时针)',
        1 => '外环(逆时针)',
        _ => '方向待定',
      };

  static CampusBusStop? _matchStop(
    List<CampusBusStop> stops,
    String query,
  ) {
    final normalized = query.trim().toLowerCase();
    for (final stop in stops) {
      if (stop.name.toLowerCase() == normalized) return stop;
    }
    for (final stop in stops) {
      if (stop.name.toLowerCase().contains(normalized) ||
          normalized.contains(stop.name.toLowerCase())) {
        return stop;
      }
    }
    return null;
  }
}
