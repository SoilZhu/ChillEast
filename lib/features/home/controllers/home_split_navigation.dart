import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/router/app_navigator.dart';
import '../../../core/widgets/embedded_detail_pane.dart';
import '../../leave/providers/leave_cache_provider.dart';
import '../../questionnaire/providers/questionnaire_cache_provider.dart';
import '../../repairs/providers/repair_cache_provider.dart';
import '../../workspace/providers/campus_card_cache_provider.dart';
import '../../workspace/providers/electricity_cache_provider.dart';

/// Signature for navigating to a secondary screen from the home feed, optionally
/// highlighting the triggering item via [id] in split-screen mode.
typedef HomeNavigateCallback = void Function(Widget screen, {String? id});

/// Returns whether the current viewport has enough width to display the
/// split-screen detail pane alongside the home feed.
bool canHomeSplitScreen(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  final orientation = MediaQuery.orientationOf(context);
  final isTabletOrLandscape = size.width >= 600 ||
      (orientation == Orientation.landscape && size.width >= 500);
  final pageWidth = isTabletOrLandscape ? (size.width - 76.0) : size.width;
  return pageWidth >= 600;
}

/// Adaptive layout for the home feed supporting single-column mobile,
/// two-column tablet, and split-screen master-detail modes.
class HomeResponsiveFeedLayout extends ConsumerWidget {
  final List<Widget> feedWidgets;
  final Widget? embeddedScreen;
  final String? selectedActionId;
  final bool isTransitioningToRoute;
  final VoidCallback onStartTransitionToRoute;
  final VoidCallback onCompleteTransitionToRoute;
  final VoidCallback onClearEmbedded;

  const HomeResponsiveFeedLayout({
    super.key,
    required this.feedWidgets,
    required this.embeddedScreen,
    required this.selectedActionId,
    required this.isTransitioningToRoute,
    required this.onStartTransitionToRoute,
    required this.onCompleteTransitionToRoute,
    required this.onClearEmbedded,
  });

  void _refreshDetailCaches(WidgetRef ref) {
    ref.read(campusCardCacheProvider.notifier).refresh();
    ref.read(electricityCacheProvider.notifier).refresh();
    ref.read(leaveCacheProvider.notifier).refresh();
    ref.read(repairCacheProvider.notifier).refresh();
    ref.read(questionnaireCacheProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMultiColumn = constraints.maxWidth >= 600;

        if (!isMultiColumn &&
            embeddedScreen != null &&
            !isTransitioningToRoute) {
          onStartTransitionToRoute();
          final screenToOpen = embeddedScreen!;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!context.mounted) return;
            onCompleteTransitionToRoute();
            AppNavigator.push(
              context,
              '/_screen',
              extra: screenToOpen,
              fallbackBuilder: (_) => screenToOpen,
            );
          });
        }

        if (isMultiColumn) {
          if (embeddedScreen != null) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            return PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, result) {
                if (didPop) return;
                onClearEmbedded();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 8),
                            for (final w in feedWidgets) ...[
                              w,
                              const SizedBox(height: 16),
                            ],
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),
                    VerticalDivider(
                      width: 16,
                      thickness: 0.5,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : const Color(0x1A000000),
                    ),
                    Expanded(
                      child: EmbeddedDetailPane(
                        key: ValueKey(
                          selectedActionId ?? embeddedScreen.runtimeType,
                        ),
                        onClose: () {
                          onClearEmbedded();
                          _refreshDetailCaches(ref);
                        },
                        child: embeddedScreen!,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final leftItems = <Widget>[];
          final rightItems = <Widget>[];
          for (int i = 0; i < feedWidgets.length; i++) {
            if (i.isEven) {
              leftItems.add(feedWidgets[i]);
            } else {
              rightItems.add(feedWidgets[i]);
            }
          }

          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final w in leftItems) ...[
                              w,
                              const SizedBox(height: 16),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final w in rightItems) ...[
                              w,
                              const SizedBox(height: 16),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          );
        }

        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    for (final w in feedWidgets) ...[
                      w,
                      const SizedBox(height: 16),
                    ],
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
