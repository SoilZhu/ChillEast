import 'dart:math' as math;

import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';

import '../providers/campus_bus_provider.dart';

const Color kInnerColor = Color(0xFF09C489);
const Color kOuterColor = Color(0xFF5664D8);
const Color kPendingColor = Color(0xFF647580);

Color lineColor(int line) => switch (line) {
      0 => kInnerColor,
      1 => kOuterColor,
      _ => kPendingColor,
    };

class BusMarker extends StatelessWidget {
  const BusMarker({
    super.key,
    required this.busId,
    required this.color,
    required this.angle,
    required this.offline,
  });

  final int busId;
  final Color color;
  final double angle;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Transform.rotate(
          angle: angle,
          child: Container(
            width: 36,
            height: 22,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x40123640),
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: 6,
                height: 14,
                margin: const EdgeInsets.only(right: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF173444),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ),
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
          child: Text(
            '$busId',
            style: TextStyle(
              color: Colors.white,
              fontSize: busId > 9 ? 11 : 12,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
        ),
        if (offline)
          Positioned(
            bottom: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF49525A),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                '离线',
                style: TextStyle(fontSize: 9, color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }
}

class CampusBusTrackPainter extends CustomPainter {
  CampusBusTrackPainter({
    required this.tracker,
    required this.viewMode,
    required this.scale,
    required this.project,
  });

  final CampusBusTracker tracker;
  final CampusBusViewMode viewMode;
  final double scale;
  final Offset Function(CampusBusPoint) project;

  List<Offset> _offsetLoop(List<Offset> pts, double d) {
    final n = pts.length;
    return List<Offset>.generate(n, (i) {
      final p = pts[i];
      final prev = pts[(i - 1 + n) % n];
      final next = pts[(i + 1) % n];
      final v1x = p.dx - prev.dx;
      final v1y = p.dy - prev.dy;
      final l1 = math.sqrt(v1x * v1x + v1y * v1y);
      final v2x = next.dx - p.dx;
      final v2y = next.dy - p.dy;
      final l2 = math.sqrt(v2x * v2x + v2y * v2y);

      final n1x = l1 > 0 ? v1y / l1 : 0.0;
      final n1y = l1 > 0 ? -v1x / l1 : 0.0;
      final n2x = l2 > 0 ? v2y / l2 : 0.0;
      final n2y = l2 > 0 ? -v2x / l2 : 0.0;

      var nx = n1x + n2x;
      var ny = n1y + n2y;
      final nl = math.sqrt(nx * nx + ny * ny);
      if (nl < 0.2) {
        return Offset(p.dx + n1x * d, p.dy + n1y * d);
      }
      nx /= nl;
      ny /= nl;
      final dot = math.max(0.5, nx * n1x + ny * n1y);
      final k = math.min(1.6, 1.0 / dot);
      return Offset(p.dx + nx * d * k, p.dy + ny * d * k);
    });
  }

  Path _buildPath(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    return path..close();
  }

  void _drawArrows(Canvas canvas, int lineIdx, double shift, double strokeW) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final seg in tracker.routes[lineIdx].segments) {
      if (seg.size * scale < 27) continue;
      final start = project(seg.point);
      final angle = math.atan2(-seg.unitNorth, seg.unitEast);
      final shifted = Offset(
        start.dx + seg.unitNorth * shift,
        start.dy + seg.unitEast * shift,
      );
      canvas.save();
      canvas.translate(shifted.dx, shifted.dy);
      canvas.rotate(angle);
      canvas.translate(seg.size * scale * 0.43, 0);
      final arrow = Path()
        ..moveTo(-3, -3)
        ..lineTo(1, 0)
        ..lineTo(-3, 3);
      canvas.drawPath(arrow, paint);
      canvas.restore();
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final pts = CampusBusTracker.loopPoints.map(project).toList(growable: false);
    final centerPath = _buildPath(pts);

    if (viewMode == CampusBusViewMode.both) {
      final casing = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 13
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(centerPath, casing);

      final innerPaint = Paint()
        ..color = kInnerColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(_buildPath(_offsetLoop(pts, -2.6)), innerPaint);

      final outerPaint = Paint()
        ..color = kOuterColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(_buildPath(_offsetLoop(pts, 2.6)), outerPaint);

      _drawArrows(canvas, 0, 2.6, 1.8);
      _drawArrows(canvas, 1, 2.6, 1.8);
    } else {
      final lineIdx = viewMode == CampusBusViewMode.outer ? 1 : 0;
      final casing = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(centerPath, casing);

      final routePaint = Paint()
        ..color = lineColor(lineIdx)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(centerPath, routePaint);

      _drawArrows(canvas, lineIdx, 0, 2.4);
    }
  }

  @override
  bool shouldRepaint(covariant CampusBusTrackPainter oldDelegate) => true;
}

class CircleMapButton extends StatelessWidget {
  const CircleMapButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? Colors.white : const Color(0xFF202124);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        shape: CircleBorder(
          side: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.12)
                : const Color(0xFFE0E0E0),
          ),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 20, color: fg),
          ),
        ),
      ),
    );
  }
}
