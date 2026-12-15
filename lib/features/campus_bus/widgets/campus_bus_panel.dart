import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';

import '../providers/campus_bus_provider.dart';
import 'campus_bus_tile_map.dart';

Color _cardBg(bool isDark) => isDark ? const Color(0xFF1E1E1E) : Colors.white;
Color _borderColor(bool isDark) =>
    isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE0E0E0);
Color _primaryText(bool isDark) =>
    isDark ? Colors.white : const Color(0xFF202124);
Color _secondaryText(bool isDark) =>
    isDark ? Colors.white70 : const Color(0xFF5F6368);

class CampusBusModeTabs extends StatelessWidget {
  const CampusBusModeTabs({
    super.key,
    required this.current,
    required this.onChanged,
  });

  final CampusBusViewMode current;
  final ValueChanged<CampusBusViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const items = [
      (CampusBusViewMode.both, '全部', kInnerColor),
      (CampusBusViewMode.inner, '内环(顺时针)', kInnerColor),
      (CampusBusViewMode.outer, '外环(逆时针)', kOuterColor),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (mode, label, accent) in items)
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => onChanged(mode),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: current == mode
                        ? accent
                        : (isDark ? Colors.white24 : const Color(0xFFDADCE0)),
                    width: 1,
                  ),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    color: current == mode
                        ? accent
                        : (isDark ? Colors.white70 : Colors.black87),
                    fontWeight:
                        current == mode ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class CampusBusStationHeader extends StatelessWidget {
  const CampusBusStationHeader({
    super.key,
    required this.busState,
    required this.isCompact,
    required this.onPickStation,
    required this.onToggleFavorite,
  });

  final CampusBusState busState;
  final bool isCompact;
  final VoidCallback onPickStation;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final meters = CampusBusTracker.distanceMeters(
      busState.originPoint,
      busState.selectedStop.point,
    ).round();

    return InkWell(
      onTap: onPickStation,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '直线 $meters 米',
              style: TextStyle(
                fontSize: 12,
                color: _secondaryText(isDark),
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    busState.selectedStop.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: _primaryText(isDark),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: _secondaryText(isDark),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class CampusBusArrivalsSection extends StatelessWidget {
  const CampusBusArrivalsSection({
    super.key,
    required this.busState,
    required this.tracker,
    required this.onRetry,
  });

  final CampusBusState busState;
  final CampusBusTracker tracker;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (busState.status == CampusBusFeedStatus.error ||
        busState.status == CampusBusFeedStatus.loading ||
        busState.vehicles.isEmpty) {
      return _emptyBox(context);
    }

    if (busState.viewMode == CampusBusViewMode.both) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _dualLineCard(context, 0)),
            const SizedBox(width: 8),
            Expanded(child: _dualLineCard(context, 1)),
          ],
        ),
      );
    }

    final lineIdx = busState.viewMode == CampusBusViewMode.outer ? 1 : 0;
    final arrivals = tracker.estimateArrivals(
      vehicles: busState.vehicles,
      targetStop: busState.selectedStop,
      line: lineIdx,
    );
    if (arrivals.isEmpty) {
      return _messageBox(
        context,
        '暂无可预计的到站时间',
        '当前方向暂无来车。',
      );
    }

    final top = arrivals.take(2).toList(growable: false);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < top.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: _arrivalCard(context, top[i], dual: false)),
          ],
        ],
      ),
    );
  }

  Widget _dualLineCard(BuildContext context, int lineIdx) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final arrivals = tracker.estimateArrivals(
      vehicles: busState.vehicles,
      targetStop: busState.selectedStop,
      line: lineIdx,
    );
    final color = lineColor(lineIdx);
    final label = lineIdx == 0 ? '内环(顺时针)' : '外环(逆时针)';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _secondaryText(isDark),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: arrivals.isNotEmpty
              ? _arrivalCard(context, arrivals.first, dual: true)
              : Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: _cardBg(isDark),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor(isDark)),
                  ),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '暂无来车',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: _secondaryText(isDark),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _arrivalCard(
    BuildContext context,
    CampusBusArrival arrival, {
    required bool dual,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = lineColor(arrival.line);
    final distText = arrival.meters < 1000
        ? '${arrival.meters.round()} 米'
        : '${(arrival.meters / 1000).toStringAsFixed(1)} 公里';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _cardBg(isDark),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!dual) ...[
            Text(
              '${arrival.busId} 号车',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: _secondaryText(isDark)),
            ),
            const SizedBox(height: 2),
          ],
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: [
              if (arrival.minutes > 0) ...[
                Text(
                  '${arrival.minutes}',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: color,
                    height: 1.2,
                  ),
                ),
                Text(
                  '分钟',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ] else
                Text(
                  arrival.moving ? '即将到站' : '已到站附近',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: color,
                    height: 1.4,
                  ),
                ),
              if (!arrival.moving)
                const Text(
                  '停车中',
                  style: TextStyle(
                    fontSize: 11,
                    color: Color(0xFFD97706),
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${arrival.stopsAway} 站 · $distText',
            style: TextStyle(fontSize: 12, color: _secondaryText(isDark)),
          ),
        ],
      ),
    );
  }

  Widget _emptyBox(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (busState.status == CampusBusFeedStatus.error) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _cardBg(isDark),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _borderColor(isDark)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '暂时无法读取实时数据',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: _primaryText(isDark),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '当前网络或数据源可能受限。',
              style: TextStyle(fontSize: 13, color: _secondaryText(isDark)),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: kInnerColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('重新连接'),
            ),
          ],
        ),
      );
    }

    if (busState.status == CampusBusFeedStatus.loading) {
      return _messageBox(context, '正在获取车辆位置…', '请稍候');
    }

    return _messageBox(context, '暂无可预计的到站时间', '暂无在线车辆。');
  }

  Widget _messageBox(BuildContext context, String title, String body) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg(isDark),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _primaryText(isDark),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            body,
            style: TextStyle(fontSize: 12, color: _secondaryText(isDark)),
          ),
        ],
      ),
    );
  }
}

class CampusBusRouteDiagram extends StatefulWidget {
  const CampusBusRouteDiagram({
    super.key,
    required this.busState,
    required this.tracker,
    required this.onSelectStop,
    required this.onTapVehicle,
  });

  final CampusBusState busState;
  final CampusBusTracker tracker;
  final ValueChanged<CampusBusStop> onSelectStop;
  final ValueChanged<CampusBusVehicle> onTapVehicle;

  @override
  State<CampusBusRouteDiagram> createState() => _CampusBusRouteDiagramState();
}

class _CampusBusRouteDiagramState extends State<CampusBusRouteDiagram> {
  static const double _stopWidth = 64.0;
  static const double _trackCenterY = 37.0;

  final ScrollController _scrollController = ScrollController();
  double _lastViewportWidth = 0;
  CampusBusPoint? _lastCenteredStop;
  bool _pendingAnimate = false;

  @override
  void didUpdateWidget(covariant CampusBusRouteDiagram oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.busState.selectedStop.point !=
            widget.busState.selectedStop.point ||
        oldWidget.busState.viewMode != widget.busState.viewMode) {
      _lastCenteredStop = null;
      _pendingAnimate = true;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  List<CampusBusStop> _orderedStops() {
    final stops = widget.tracker.routes[0].stops;
    final startIdx = stops.indexWhere((s) => s.name == '丰泽公寓南门');
    if (startIdx <= 0) return stops;
    return [...stops.sublist(startIdx), ...stops.sublist(0, startIdx)];
  }

  void _centerSelected({required bool animate, required double viewportWidth}) {
    if (!mounted || !_scrollController.hasClients) return;
    final stops = _orderedStops();
    final totalWidth = stops.length * _stopWidth;
    final maxExtent = (totalWidth - viewportWidth).clamp(0.0, double.infinity);
    if (maxExtent <= 0) return;

    final idx = stops.indexWhere(
      (s) => s.point == widget.busState.selectedStop.point,
    );
    if (idx < 0) return;
    final target =
        ((idx + 0.5) * _stopWidth - viewportWidth / 2).clamp(0.0, maxExtent);
    _lastCenteredStop = widget.busState.selectedStop.point;

    if (animate) {
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    } else {
      _scrollController.jumpTo(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final busState = widget.busState;
    final baseRoute = widget.tracker.routes[0];
    final stops = _orderedStops();
    final totalWidth = stops.length * _stopWidth;
    final startPos = stops.first.pos;
    final length = baseRoute.length;

    final visibleBuses = busState.viewMode == CampusBusViewMode.both
        ? busState.vehicles
        : busState.vehicles
            .where((v) => v.line == busState.activeLine)
            .toList(growable: false);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth != _lastViewportWidth ||
            _lastCenteredStop != busState.selectedStop.point) {
          _lastViewportWidth = constraints.maxWidth;
          final animate = _pendingAnimate;
          _pendingAnimate = false;
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _centerSelected(
              animate: animate,
              viewportWidth: constraints.maxWidth,
            ),
          );
        }

        return SingleChildScrollView(
          controller: _scrollController,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: SizedBox(
            width: totalWidth,
            height: 214,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Track lines + crisp centered directional chevrons
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: 74,
                  child: CustomPaint(
                    painter: _RouteDiagramTrackPainter(
                      viewMode: busState.viewMode,
                      stopCount: stops.length,
                      stopWidth: _stopWidth,
                      centerY: _trackCenterY,
                    ),
                  ),
                ),

                // Stops
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final stop in stops) _buildStopColumn(stop, isDark),
                  ],
                ),

                // Live bus markers: inner on top, outer on bottom
                for (final bus in visibleBuses)
                  _buildBusOnRail(bus, stops, startPos, length, totalWidth),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStopColumn(CampusBusStop stop, bool isDark) {
    final selected = stop.point == widget.busState.selectedStop.point;
    final nearest = stop.point == widget.busState.nearestStop.point;
    final accent = widget.busState.viewMode == CampusBusViewMode.outer
        ? kOuterColor
        : kInnerColor;
    final circleSize = selected ? 22.0 : 16.0;
    final topPad = _trackCenterY - circleSize / 2;

    return SizedBox(
      width: _stopWidth,
      child: InkWell(
        onTap: () => widget.onSelectStop(stop),
        borderRadius: BorderRadius.circular(6),
        child: Column(
          children: [
            SizedBox(height: topPad),
            Container(
              width: circleSize,
              height: circleSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? const Color(0xFFFC9D14) : _cardBg(isDark),
                border: Border.all(
                  color: selected ? Colors.white : accent,
                  width: 3,
                ),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: const Color(0xFFFFBA39).withValues(alpha: 0.45),
                          spreadRadius: 3,
                        ),
                      ]
                    : null,
              ),
            ),
            SizedBox(height: 74 - topPad - circleSize),
            Text(
              stop.name.split('').join('\n'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.15,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? _primaryText(isDark) : _secondaryText(isDark),
              ),
            ),
            if (nearest) ...[
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: kInnerColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  '最近',
                  style: TextStyle(
                    fontSize: 9,
                    color: kInnerColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBusOnRail(
    CampusBusVehicle bus,
    List<CampusBusStop> stops,
    double startPos,
    double length,
    double totalWidth,
  ) {
    final posOnRing0 = bus.line == 1 ? (length - bus.pos) % length : bus.pos;
    final shiftedPos = (posOnRing0 - startPos + length) % length;
    final shiftedStopsPos = stops
        .map((s) => (s.pos - startPos + length) % length)
        .toList(growable: false);

    var idx = shiftedStopsPos.indexWhere((p) => p > shiftedPos);
    idx = idx < 0 ? stops.length - 1 : (idx - 1).clamp(0, stops.length - 1);
    final segStart = shiftedStopsPos[idx];
    final segEnd = idx + 1 < stops.length ? shiftedStopsPos[idx + 1] : length;
    final frac =
        (shiftedPos - segStart) / ((segEnd - segStart) == 0 ? 1 : (segEnd - segStart));
    final slot = (idx + 0.5 + frac).clamp(0.4, stops.length - 0.4);
    final left = (slot / stops.length) * totalWidth - 18;
    final color = bus.offline ? kPendingColor : lineColor(bus.line);
    final isOuter = bus.line == 1;

    return Positioned(
      left: left,
      top: isOuter ? 49.0 : 4.0,
      child: GestureDetector(
        onTap: () => widget.onTapVehicle(bus),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.white, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.directions_bus_rounded,
                size: 11,
                color: Colors.white,
              ),
              const SizedBox(width: 2),
              Text(
                '${bus.id}',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RouteDiagramTrackPainter extends CustomPainter {
  _RouteDiagramTrackPainter({
    required this.viewMode,
    required this.stopCount,
    required this.stopWidth,
    required this.centerY,
  });

  final CampusBusViewMode viewMode;
  final int stopCount;
  final double stopWidth;
  final double centerY;

  @override
  void paint(Canvas canvas, Size size) {
    final startX = stopWidth / 2;
    final endX = size.width - stopWidth / 2;

    void drawTrack(double y, double thickness, Color color, bool forward) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = thickness
        ..strokeCap = StrokeCap.butt;
      canvas.drawLine(Offset(startX, y), Offset(endX, y), paint);

      final arrowPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      final dir = forward ? 1.0 : -1.0;
      for (var i = 0; i < stopCount - 1; i++) {
        final cx = startX + (i + 0.5) * stopWidth;
        final path = Path()
          ..moveTo(cx - 2.5 * dir, y - 2.8)
          ..lineTo(cx + 2.0 * dir, y)
          ..lineTo(cx - 2.5 * dir, y + 2.8);
        canvas.drawPath(path, arrowPaint);
      }
    }

    if (viewMode == CampusBusViewMode.both) {
      drawTrack(centerY - 4.0, 7.5, kInnerColor, true);
      drawTrack(centerY + 4.0, 7.5, kOuterColor, false);
    } else if (viewMode == CampusBusViewMode.inner) {
      drawTrack(centerY, 10, kInnerColor, true);
    } else {
      drawTrack(centerY, 10, kOuterColor, false);
    }
  }

  @override
  bool shouldRepaint(covariant _RouteDiagramTrackPainter oldDelegate) =>
      oldDelegate.viewMode != viewMode ||
      oldDelegate.stopCount != stopCount ||
      oldDelegate.stopWidth != stopWidth ||
      oldDelegate.centerY != centerY;
}
