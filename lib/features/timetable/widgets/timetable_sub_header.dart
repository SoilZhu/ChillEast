import 'package:flutter/material.dart';
import '../../../core/utils/l10n_extension.dart';

/// 自定义次顶栏指示器：上圆下方
class MD2Indicator extends Decoration {
  final double indicatorHeight;
  final Color color;
  final double radius;

  const MD2Indicator({
    this.indicatorHeight = 4,
    required this.color,
    this.radius = 4,
  });

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) {
    return _MD2Painter(this, onChanged);
  }
}

class _MD2Painter extends BoxPainter {
  final MD2Indicator decoration;

  _MD2Painter(this.decoration, VoidCallback? onChanged) : super(onChanged);

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    assert(configuration.size != null);

    final rect = Offset(
          offset.dx + 4,
          offset.dy + configuration.size!.height - decoration.indicatorHeight,
        ) &
        Size(configuration.size!.width - 8, decoration.indicatorHeight);

    final paint = Paint()
      ..color = decoration.color
      ..style = PaintingStyle.fill;

    // 上圆下方
    final rrect = RRect.fromLTRBAndCorners(
      rect.left,
      rect.top,
      rect.right,
      rect.bottom,
      topLeft: Radius.circular(decoration.radius),
      topRight: Radius.circular(decoration.radius),
    );

    canvas.drawRRect(rrect, paint);
  }
}

/// Timetable secondary header bar with Agenda/Week tabs and action buttons.
class TimetableSubHeader extends StatelessWidget {
  final TabController tabController;
  final bool hasLocalTimetable;
  final bool isLoading;
  final bool isThreeDayView;
  final VoidCallback? onToggleDayView;
  final VoidCallback onModifyRules;
  final VoidCallback onToday;
  final VoidCallback onManualRefresh;
  final VoidCallback onShare;

  const TimetableSubHeader({
    super.key,
    required this.tabController,
    required this.hasLocalTimetable,
    required this.isLoading,
    this.isThreeDayView = false,
    this.onToggleDayView,
    required this.onModifyRules,
    required this.onToday,
    required this.onManualRefresh,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconColor = isDark ? Colors.white70 : const Color(0xFF5F6368);

    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
      ),
      child: Row(
        children: [
          Expanded(
            child: TabBar(
              controller: tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              padding: EdgeInsets.zero,
              labelPadding: const EdgeInsets.symmetric(horizontal: 20),
              labelColor: Theme.of(context).primaryColor,
              unselectedLabelColor: isDark ? Colors.white60 : Colors.grey[600],
              labelStyle:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              unselectedLabelStyle:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.normal),
              indicatorSize: TabBarIndicatorSize.label,
              dividerColor: Colors.transparent,
              indicator: MD2Indicator(
                color: Theme.of(context).primaryColor,
                indicatorHeight: 4,
                radius: 4,
              ),
              tabs: [
                Tab(text: context.l10n.tabAgenda),
                Tab(text: context.l10n.tabWeek),
              ],
            ),
          ),
          // 右侧操作按钮（调整/刷新常驻：无本地课表时也能加课或手动同步）
          if (hasLocalTimetable && onToggleDayView != null)
            ListenableBuilder(
              listenable: tabController,
              builder: (context, _) {
                if (tabController.index != 1) {
                  return const SizedBox.shrink();
                }
                return IconButton(
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.8, end: 1.0)
                              .animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: Icon(
                      isThreeDayView
                          ? Icons.view_week_outlined
                          : Icons.calendar_view_week_outlined,
                      key: ValueKey(isThreeDayView),
                      size: 22,
                      color: iconColor,
                    ),
                  ),
                  onPressed: onToggleDayView,
                  tooltip: isThreeDayView
                      ? context.l10n.switchToSevenDayView
                      : context.l10n.switchToThreeDayView,
                );
              },
            ),
          if (hasLocalTimetable)
            IconButton(
              icon: Icon(Icons.today_rounded, size: 22, color: iconColor),
              onPressed: onToday,
              tooltip: context.l10n.backToToday,
            ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, size: 22, color: iconColor),
            tooltip: context.l10n.more,
            onSelected: (value) {
              switch (value) {
                case 'adjust':
                  onModifyRules();
                case 'refresh':
                  if (!isLoading) onManualRefresh();
                case 'share':
                  onShare();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'adjust',
                child: Row(
                  children: [
                    Icon(Icons.tune_rounded, size: 20, color: iconColor),
                    const SizedBox(width: 12),
                    Text(context.l10n.adjustTimetable),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'refresh',
                enabled: !isLoading,
                child: Row(
                  children: [
                    Icon(
                      Icons.download_rounded,
                      size: 20,
                      color: isLoading ? iconColor.withValues(alpha: 0.4) : iconColor,
                    ),
                    const SizedBox(width: 12),
                    Text(context.l10n.refreshTimetable),
                  ],
                ),
              ),
              if (hasLocalTimetable)
                PopupMenuItem<String>(
                  value: 'share',
                  child: Row(
                    children: [
                      Icon(Icons.share_rounded, size: 20, color: iconColor),
                      const SizedBox(width: 12),
                      Text(context.l10n.shareTimetable),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}
