import 'dart:math' as math;

import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../providers/campus_bus_provider.dart';
import 'campus_bus_map_layers.dart';

export 'campus_bus_map_layers.dart'
    show kInnerColor, kOuterColor, kPendingColor, lineColor;

class CampusBusTileMap extends StatefulWidget {
  const CampusBusTileMap({
    super.key,
    required this.busState,
    required this.tracker,
    required this.isCompact,
    required this.onSelectStop,
    required this.onSelectNearest,
    required this.onSwitchViewMode,
    required this.onSelectLayer,
    required this.onRefresh,
    required this.onBack,
    this.bottomOverlayPadding = 22.0,
  });

  final CampusBusState busState;
  final CampusBusTracker tracker;
  final bool isCompact;
  final ValueChanged<CampusBusStop> onSelectStop;
  final VoidCallback onSelectNearest;
  final ValueChanged<CampusBusViewMode> onSwitchViewMode;
  final ValueChanged<CampusBusMapLayer> onSelectLayer;
  final VoidCallback onRefresh;
  final VoidCallback onBack;
  final double bottomOverlayPadding;

  @override
  State<CampusBusTileMap> createState() => _CampusBusTileMapState();
}

class _CampusBusTileMapState extends State<CampusBusTileMap>
    with SingleTickerProviderStateMixin {
  static const double _world = 256.0 * (1 << 17);
  static const List<String> _pinSides = [
    'left',
    'up',
    'down',
    'up',
    'down',
    'left',
    'left',
    'left',
    'down',
    'down',
    'down',
    '',
  ];

  late final Offset _centerPixel;
  double _zoom = 1.0;
  double _panX = 0.0;
  double _panY = 0.0;

  double _gestureStartZoom = 1.0;
  Offset _gestureLastFocal = Offset.zero;
  Size _lastSize = Size.zero;

  late final Ticker _ticker;
  final Map<int, _SpriteState> _sprites = {};

  @override
  void initState() {
    super.initState();
    _centerPixel = _pixel(CampusBusTracker.mapCenter);
    _ticker = createTicker((_) {
      if (!mounted) return;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      var anyActive = false;
      for (final sprite in _sprites.values) {
        if (sprite.delta != 0 && nowMs - sprite.startMs < 2900) {
          anyActive = true;
          break;
        }
      }
      setState(() {});
      if (!anyActive) {
        _ticker.stop();
      }
    });
    _syncSprites();
  }

  @override
  void didUpdateWidget(covariant CampusBusTileMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.busState.vehicles != widget.busState.vehicles ||
        oldWidget.busState.viewMode != widget.busState.viewMode) {
      _syncSprites();
    }
    if (oldWidget.busState.focusRequestId != widget.busState.focusRequestId &&
        widget.busState.focusPoint != null &&
        _lastSize != Size.zero) {
      _focusOn(widget.busState.focusPoint!, _lastSize);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  static double _asinh(double x) => math.log(x + math.sqrt(x * x + 1));

  static Offset _pixel(CampusBusPoint point) {
    final x = (point.lng + 180.0) / 360.0 * _world;
    final sinLat = math.tan(point.lat * math.pi / 180.0);
    final y = (1.0 - _asinh(sinLat) / math.pi) * _world / 2.0;
    return Offset(x, y);
  }

  double _computeScale(Size size) {
    final wScale = (size.width - 107) / 685;
    final hScale = (size.height - 155) / 715;
    return _zoom * math.max(0.2, math.min(wScale, hScale));
  }

  Offset _screen(CampusBusPoint point, Size size, double scale) {
    final p = _pixel(point);
    return Offset(
      (p.dx - _centerPixel.dx) * scale + size.width / 2 + _panX,
      (p.dy - _centerPixel.dy) * scale + size.height / 2 + _panY - 7,
    );
  }

  void _focusOn(CampusBusPoint point, Size size) {
    final scale = _computeScale(size);
    final p = _pixel(point);
    setState(() {
      _panX = (_centerPixel.dx - p.dx) * scale;
      _panY = (_centerPixel.dy - p.dy) * scale;
    });
  }

  void _magnify(double factor, [Offset focal = Offset.zero]) {
    final next = (_zoom * factor).clamp(0.72, 4.0);
    if (next == _zoom) return;
    setState(() {
      _panX = focal.dx + (_panX - focal.dx) * next / _zoom;
      _panY = focal.dy + (_panY - focal.dy) * next / _zoom;
      _zoom = next;
    });
  }

  void _fit() {
    setState(() {
      _zoom = 1.0;
      _panX = 0.0;
      _panY = 0.0;
    });
  }

  void _syncSprites() {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final activeLine = widget.busState.activeLine;
    final visible = activeLine == null
        ? widget.busState.vehicles
        : widget.busState.vehicles
            .where((v) => v.line == activeLine)
            .toList(growable: false);
    final visibleIds = visible.map((v) => v.id).toSet();

    _sprites.removeWhere((id, _) => !visibleIds.contains(id));

    var needsTicker = false;
    for (final bus in visible) {
      final length = widget.tracker.routes[bus.line >= 0 ? bus.line : 0].length;
      final existing = _sprites[bus.id];
      if (existing == null || existing.line != bus.line) {
        _sprites[bus.id] = _SpriteState(
          bus: bus,
          line: bus.line,
          startPos: bus.pos,
          targetPos: bus.pos,
          delta: 0,
          startMs: nowMs,
        );
      } else {
        existing.bus = bus;
        if (existing.targetPos != bus.pos) {
          final currentPos = existing.displayPos(nowMs);
          final delta =
              ((bus.pos - currentPos) % length + 1.5 * length) % length -
                  length / 2;
          existing.targetPos = bus.pos;
          existing.startMs = nowMs;
          if (delta.abs() > 120) {
            existing.startPos = bus.pos;
            existing.delta = 0;
          } else {
            existing.startPos = currentPos;
            existing.delta = delta.abs() < 1.5 ? 0 : delta;
            if (existing.delta != 0) needsTicker = true;
          }
        }
      }
    }
    if (needsTicker && !_ticker.isActive) {
      _ticker.start();
    }
  }

  void _showBusDetails(CampusBusVehicle bus) {
    final status = bus.offline
        ? '离线 · 最后位置'
        : bus.moving
            ? (bus.line == 0
                ? '内环(顺时针)'
                : bus.line == 1
                    ? '外环(逆时针)'
                    : '方向待定')
            : '${bus.line == 0 ? '内环(顺时针) · ' : bus.line == 1 ? '外环(逆时针) · ' : ''}停车中';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${bus.id} 号车'),
        content: Text('$status · ${bus.nearText}'),
        actions: [
          if (bus.line >= 0)
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                widget.onSwitchViewMode(
                  bus.line == 0
                      ? CampusBusViewMode.inner
                      : CampusBusViewMode.outer,
                );
              },
              child: const Text('查看该方向到站时间 →'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        _lastSize = size;
        final scale = _computeScale(size);
        final smallLabels = scale < 0.29;

        return Listener(
          onPointerSignal: (event) {
            if (event is PointerScrollEvent) {
              final factor = event.scrollDelta.dy > 0 ? 0.86 : 1.16;
              _magnify(
                factor,
                Offset(
                  event.localPosition.dx - size.width / 2,
                  event.localPosition.dy - size.height / 2 + 7,
                ),
              );
            }
          },
          child: GestureDetector(
            onScaleStart: (details) {
              _gestureStartZoom = _zoom;
              _gestureLastFocal = details.localFocalPoint;
            },
            onScaleUpdate: (details) {
              final delta = details.localFocalPoint - _gestureLastFocal;
              _gestureLastFocal = details.localFocalPoint;
              setState(() {
                _panX += delta.dx;
                _panY += delta.dy;
                if (details.scale != 1.0) {
                  final next = (_gestureStartZoom * details.scale).clamp(0.72, 4.0);
                  final focal = Offset(
                    details.localFocalPoint.dx - size.width / 2,
                    details.localFocalPoint.dy - size.height / 2 + 7,
                  );
                  _panX = focal.dx + (_panX - focal.dx) * next / _zoom;
                  _panY = focal.dy + (_panY - focal.dy) * next / _zoom;
                  _zoom = next;
                }
              });
            },
            onScaleEnd: (details) {
              _gestureStartZoom = _zoom;
            },
            onScaleCancel: () {
              _gestureStartZoom = _zoom;
            },
            child: ClipRect(
              child: Container(
                color: isDark ? const Color(0xFF1A2224) : const Color(0xFFE8EFEC),
                child: Stack(
                  children: [
                    // 1. Tile layer
                    ..._buildTiles(size, scale),

                    // 2. Route tracks + directional arrows
                    CustomPaint(
                      size: size,
                      painter: CampusBusTrackPainter(
                        tracker: widget.tracker,
                        viewMode: widget.busState.viewMode,
                        scale: scale,
                        project: (pt) => _screen(pt, size, scale),
                      ),
                    ),

                    // 3. Stop pins
                    ..._buildPins(size, scale, smallLabels),

                    // 4. Animated buses
                    ..._buildCars(size, scale),

                    // 5. Top-left back button
                    Positioned(
                      left: widget.isCompact ? 12 : 16,
                      top: widget.isCompact
                          ? MediaQuery.paddingOf(context).top + 10
                          : 16,
                      child: CircleMapButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: '返回',
                        onTap: widget.onBack,
                      ),
                    ),

                    // 6. Bottom-left nearest & refresh circular buttons
                    Positioned(
                      left: widget.isCompact ? 12 : 16,
                      bottom: widget.isCompact
                          ? widget.bottomOverlayPadding
                          : 20,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircleMapButton(
                            icon: Icons.my_location_rounded,
                            tooltip: '最近站点',
                            onTap: () {
                              _fit();
                              widget.onSelectNearest();
                            },
                          ),
                          const SizedBox(width: 8),
                          CircleMapButton(
                            icon: Icons.refresh_rounded,
                            tooltip: '刷新',
                            onTap: widget.onRefresh,
                          ),
                        ],
                      ),
                    ),

                    // 7. Attribution
                    Positioned(
                      right: widget.isCompact ? 12 : 10,
                      bottom: widget.isCompact
                          ? widget.bottomOverlayPadding
                          : 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .cardColor
                              .withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '© 腾讯地图',
                          style: TextStyle(
                            fontSize: 10,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildTiles(Size size, double scale) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final level = scale > 1.35
        ? 18
        : scale < 0.64
            ? 16
            : 17;
    final factor = math.pow(2, 17 - level).toDouble();
    final tileSize = 256 * scale * factor;
    final left = _centerPixel.dx * scale - size.width / 2 - _panX;
    final top = _centerPixel.dy * scale - size.height / 2 - _panY + 7;

    final startCol = (left / tileSize).floor();
    final endCol = ((left + size.width) / tileSize).floor();
    final startRow = (top / tileSize).floor();
    final endRow = ((top + size.height) / tileSize).floor();

    final tiles = <Widget>[];
    for (var col = startCol; col <= endCol; col++) {
      for (var row = startRow; row <= endRow; row++) {
        final url = CampusBusMapLayer.tencent
            .tileUrl(col, row, level, dark: isDark);
        tiles.add(
          Positioned(
            key: ValueKey('tile-tencent-${isDark ? 4 : 1}-$level-$col-$row'),
            left: col * tileSize - left,
            top: row * tileSize - top,
            width: tileSize + 0.6,
            height: tileSize + 0.6,
            child: Opacity(
              opacity: isDark ? 1.0 : 0.92,
              child: Image.network(
                url,
                fit: BoxFit.fill,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
        );
      }
    }
    return tiles;
  }

  List<Widget> _buildPins(Size size, double scale, bool smallLabels) {
    final stops = widget.tracker.routes[0].stops;
    final selectedPt = widget.busState.selectedStop.point;
    final accent = widget.busState.viewMode == CampusBusViewMode.outer
        ? kOuterColor
        : kInnerColor;

    final widgets = <Widget>[];
    for (var i = 0; i < stops.length; i++) {
      final stop = stops[i];
      final pos = _screen(stop.point, size, scale);
      final selected = stop.point == selectedPt;
      final side = _pinSides[i];
      final dotSize = selected
          ? (widget.isCompact ? 17.0 : 21.0)
          : (widget.isCompact ? 14.0 : 17.0);

      widgets.add(
        Positioned(
          left: pos.dx - 70,
          top: pos.dy - 30,
          width: 140,
          height: 60,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              GestureDetector(
                onTap: () => widget.onSelectStop(stop),
                child: Container(
                  width: dotSize,
                  height: dotSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? const Color(0xFFFC9D14) : Colors.white,
                    border: Border.all(
                      color: selected ? Colors.white : accent,
                      width: 3,
                    ),
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: const Color(0xFFFFBA39).withValues(alpha: 0.45),
                              spreadRadius: 5,
                            ),
                          ]
                        : null,
                  ),
                ),
              ),
              if (!smallLabels || selected)
                _positionedLabel(
                  side: side,
                  dotSize: dotSize,
                  selected: selected,
                  accent: accent,
                  name: stop.name,
                  isCompact: widget.isCompact,
                  onTap: () => widget.onSelectStop(stop),
                ),
            ],
          ),
        ),
      );
    }
    return widgets;
  }

  Widget _positionedLabel({
    required String side,
    required double dotSize,
    required bool selected,
    required Color accent,
    required String name,
    required bool isCompact,
    required VoidCallback onTap,
  }) {
    final chip = GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 5 : 6,
          vertical: isCompact ? 2 : 3,
        ),
        decoration: BoxDecoration(
          color: selected ? accent : const Color(0xF5FFFFFF),
          borderRadius: BorderRadius.circular(6),
          boxShadow: const [
            BoxShadow(
              color: Color(0x2B193F48),
              blurRadius: 6,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: Text(
          name,
          style: TextStyle(
            fontSize: isCompact ? 11 : 13,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : const Color(0xFF1C3439),
          ),
        ),
      ),
    );

    final offset = dotSize / 2 + 6;
    return switch (side) {
      'left' => Positioned(right: 70 + offset, child: chip),
      'up' => Positioned(bottom: 30 + offset, child: chip),
      'down' => Positioned(top: 30 + offset, child: chip),
      _ => Positioned(left: 70 + offset, child: chip),
    };
  }

  List<Widget> _buildCars(Size size, double scale) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final dual = widget.busState.viewMode == CampusBusViewMode.both;
    final widgets = <Widget>[];

    for (final sprite in _sprites.values) {
      final bus = sprite.bus;
      final lineIdx = bus.line >= 0 ? bus.line : 0;
      final route = widget.tracker.routes[lineIdx];
      final pos = (sprite.displayPos(nowMs) % route.length + route.length) %
          route.length;

      final pt = widget.tracker.pointAlongRoute(lineIdx, pos);
      final beforePt = widget.tracker.pointAlongRoute(lineIdx, pos - 6);
      final afterPt = widget.tracker.pointAlongRoute(lineIdx, pos + 6);

      var screenPos = _screen(pt, size, scale);
      final before = _screen(beforePt, size, scale);
      final after = _screen(afterPt, size, scale);
      final dx = after.dx - before.dx;
      final dy = after.dy - before.dy;
      final dist = math.sqrt(dx * dx + dy * dy);
      final angle = math.atan2(dy, dx);

      if (dual && bus.line >= 0 && dist > 0) {
        screenPos = Offset(
          screenPos.dx - dy / dist * 2.6,
          screenPos.dy + dx / dist * 2.6,
        );
      }

      widgets.add(
        Positioned(
          left: screenPos.dx - 22,
          top: screenPos.dy - 22,
          width: 44,
          height: 44,
          child: GestureDetector(
            onTap: () => _showBusDetails(bus),
            child: Opacity(
              opacity: bus.offline ? 0.55 : 1.0,
              child: BusMarker(
                busId: bus.id,
                color: bus.offline ? kPendingColor : lineColor(bus.line),
                angle: angle,
                offline: bus.offline,
              ),
            ),
          ),
        ),
      );
    }
    return widgets;
  }
}

class _SpriteState {
  _SpriteState({
    required this.bus,
    required this.line,
    required this.startPos,
    required this.targetPos,
    required this.delta,
    required this.startMs,
  });

  CampusBusVehicle bus;
  int line;
  double startPos;
  double targetPos;
  double delta;
  int startMs;

  double displayPos(int nowMs) {
    final t = ((nowMs - startMs) / 2900.0).clamp(0.0, 1.0);
    return startPos + delta * t;
  }
}
