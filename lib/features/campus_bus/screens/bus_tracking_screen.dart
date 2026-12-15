import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/campus_bus_provider.dart';
import '../widgets/campus_bus_panel.dart';
import '../widgets/campus_bus_tile_map.dart';

class BusTrackingScreen extends ConsumerStatefulWidget {
  const BusTrackingScreen({super.key});

  @override
  ConsumerState<BusTrackingScreen> createState() => _BusTrackingScreenState();
}

class _BusTrackingScreenState extends ConsumerState<BusTrackingScreen> {
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  double _sheetExtent = 0.37;

  @override
  void dispose() {
    _sheetController.dispose();
    super.dispose();
  }

  void _showStationPicker(
    CampusBusState busState,
    CampusBusTracker tracker,
    CampusBusController controller,
  ) {
    final stops = tracker.routes[busState.routeIndex].stops;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('选择候车站'),
        content: SizedBox(
          width: 360,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: stops.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, index) {
              final stop = stops[index];
              final isSelected = stop.point == busState.selectedStop.point;
              final isNearest = stop.point == busState.nearestStop.point;
              return ListTile(
                dense: true,
                title: Text(
                  '${stop.name}${isNearest ? ' · 最近' : ''}',
                  style: TextStyle(
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? (busState.viewMode == CampusBusViewMode.outer
                            ? kOuterColor
                            : kInnerColor)
                        : null,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  controller.selectStop(stop, focus: true);
                },
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : const Color(0xFFE0E0E0);
    final busState = ref.watch(campusBusControllerProvider);
    final controller = ref.read(campusBusControllerProvider.notifier);
    final tracker = controller.tracker;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 760;
          final mapBottom = constraints.maxHeight * 0.37;
          final sheetOverlap =
              (_sheetExtent - 0.37) * constraints.maxHeight;
          final bottomOverlayPadding =
              (sheetOverlap + 24.0).clamp(24.0, constraints.maxHeight * 0.65);

          final mapWidget = CampusBusTileMap(
            busState: busState,
            tracker: tracker,
            isCompact: isCompact,
            bottomOverlayPadding: bottomOverlayPadding,
            onSelectStop: (stop) => controller.selectStop(stop, focus: true),
            onSelectNearest: controller.selectNearestStop,
            onSwitchViewMode: controller.setViewMode,
            onSelectLayer: controller.setLayer,
            onRefresh: controller.refresh,
            onBack: () => Navigator.maybePop(context),
          );

          if (!isCompact) {
            return Row(
              children: [
                SizedBox(
                  width: 378,
                  child: _DesktopSidebar(
                    busState: busState,
                    tracker: tracker,
                    controller: controller,
                    onPickStation: () =>
                        _showStationPicker(busState, tracker, controller),
                  ),
                ),
                Expanded(child: mapWidget),
              ],
            );
          }

          return NotificationListener<DraggableScrollableNotification>(
            onNotification: (notification) {
              if ((notification.extent - _sheetExtent).abs() > 0.002) {
                setState(() => _sheetExtent = notification.extent);
              }
              return false;
            },
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  bottom: mapBottom - 12,
                  child: mapWidget,
                ),
              DraggableScrollableSheet(
                controller: _sheetController,
                initialChildSize: 0.37,
                minChildSize: 0.37,
                maxChildSize: 0.90,
                snap: true,
                snapSizes: const [0.37, 0.65, 0.90],
                builder: (context, scrollController) {
                  return Container(
                    decoration: BoxDecoration(
                      color: theme.scaffoldBackgroundColor,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(12),
                      ),
                      border: Border(top: BorderSide(color: borderColor)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListView(
                      controller: scrollController,
                      padding: EdgeInsets.fromLTRB(
                        16,
                        0,
                        16,
                        MediaQuery.paddingOf(context).bottom + 16,
                      ),
                      children: [
                        Center(
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 8),
                            width: 36,
                            height: 4,
                            decoration: BoxDecoration(
                              color: theme.dividerColor,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        CampusBusModeTabs(
                          current: busState.viewMode,
                          onChanged: controller.setViewMode,
                        ),
                        const SizedBox(height: 10),
                        CampusBusStationHeader(
                          busState: busState,
                          isCompact: true,
                          onPickStation: () => _showStationPicker(
                            busState,
                            tracker,
                            controller,
                          ),
                          onToggleFavorite: controller.toggleFavorite,
                        ),
                        const SizedBox(height: 10),
                        CampusBusArrivalsSection(
                          busState: busState,
                          tracker: tracker,
                          onRetry: controller.refresh,
                        ),
                        const SizedBox(height: 14),
                        CampusBusRouteDiagram(
                          busState: busState,
                          tracker: tracker,
                          onSelectStop: (stop) =>
                              controller.selectStop(stop, focus: true),
                          onTapVehicle: (bus) {
                            if (busState.viewMode != CampusBusViewMode.both &&
                                bus.line >= 0) {
                              controller.setViewMode(
                                bus.line == 0
                                    ? CampusBusViewMode.inner
                                    : CampusBusViewMode.outer,
                              );
                            }
                            controller.focusOnPoint(bus.point);
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
            ),
          );
        },
      ),
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.busState,
    required this.tracker,
    required this.controller,
    required this.onPickStation,
  });

  final CampusBusState busState;
  final CampusBusTracker tracker;
  final CampusBusController controller;
  final VoidCallback onPickStation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        border: Border(right: BorderSide(color: theme.dividerColor)),
      ),
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        children: [
          CampusBusModeTabs(
            current: busState.viewMode,
            onChanged: controller.setViewMode,
          ),
          const SizedBox(height: 12),
          CampusBusStationHeader(
            busState: busState,
            isCompact: false,
            onPickStation: onPickStation,
            onToggleFavorite: controller.toggleFavorite,
          ),
          const SizedBox(height: 12),
          CampusBusArrivalsSection(
            busState: busState,
            tracker: tracker,
            onRetry: controller.refresh,
          ),
          const SizedBox(height: 14),
          CampusBusRouteDiagram(
            busState: busState,
            tracker: tracker,
            onSelectStop: (stop) => controller.selectStop(stop, focus: true),
            onTapVehicle: (bus) {
              if (busState.viewMode != CampusBusViewMode.both && bus.line >= 0) {
                controller.setViewMode(
                  bus.line == 0
                      ? CampusBusViewMode.inner
                      : CampusBusViewMode.outer,
                );
              }
              controller.focusOnPoint(bus.point);
            },
          ),
        ],
      ),
    );
  }
}
