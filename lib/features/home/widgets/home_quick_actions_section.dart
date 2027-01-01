import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';
import '../controllers/home_split_navigation.dart';
import '../models/home_feed_models.dart';
import '../providers/home_hooks.dart';
import 'quick_action_router.dart';

/// Paginated quick-actions grid displayed at the top of the home feed.
class HomeQuickActionsSection extends ConsumerStatefulWidget {
  final String? selectedActionId;
  final HomeNavigateCallback onNavigate;
  final void Function(int index) onNavigateToTab;

  const HomeQuickActionsSection({
    super.key,
    required this.selectedActionId,
    required this.onNavigate,
    required this.onNavigateToTab,
  });

  @override
  ConsumerState<HomeQuickActionsSection> createState() =>
      _HomeQuickActionsSectionState();
}

class _HomeQuickActionsSectionState
    extends ConsumerState<HomeQuickActionsSection> {
  final PageController _quickPageController = PageController();
  int _quickPageIndex = 0;

  @override
  void dispose() {
    _quickPageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final isLoggedIn = authState.status == AuthStatus.authenticated;
    final appearance = ref.watch(homeAppearanceConfigProvider);
    const webHiddenIds = <String>{
      'recharge',
      'ehall',
      'xgxt',
      'teaching_eval',
      'gym',
      'campus_card',
      'physical_test',
      'info_portal',
    };
    final visibleItems = appearance.homeItems
        .where((item) =>
            item.isVisible && (!kIsWeb || !webHiddenIds.contains(item.id)))
        .toList();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // 单页可放 6 格；第一页固定为 5 个功能 + 更多
    if (visibleItems.length <= 5) {
      return _buildQuickGrid(
        context,
        items: visibleItems,
        showMore: true,
        isDark: isDark,
        isLoggedIn: isLoggedIn,
      );
    }

    // 多页：第一页 5 功能 + 更多，其余页每页最多 6 个功能
    final firstPageItems = visibleItems.take(5).toList();
    final remaining = visibleItems.skip(5).toList();
    const perPage = 6;
    final pageCount = 1 + (remaining.length / perPage).ceil();
    // 3 行固定高度，避免末页高度跳变：3*54 + 2*4
    const gridHeight = 3 * 54.0 + 2 * 4.0;

    // visibleItems 变化（如设置页增删）时，修正越界的页码
    if (_quickPageIndex >= pageCount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _quickPageIndex = pageCount - 1);
      });
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 页间隙 10px（与格内 crossAxisSpacing 一致），同时保证静止时
        // 卡片外沿与单页布局对齐：PageView 本体比父宽 10px（两侧各外溢 5px），
        // 每页内对称 Padding 5px 抵消。用 OverflowBox 实现外溢，避免负边距。
        LayoutBuilder(
          builder: (context, constraints) {
            const pageGap = 10.0;
            const halfGap = pageGap / 2;
            final viewWidth = constraints.maxWidth + pageGap;
            return SizedBox(
              height: gridHeight,
              child: OverflowBox(
                maxWidth: viewWidth,
                alignment: Alignment.center,
                child: SizedBox(
                  width: viewWidth,
                  height: gridHeight,
                  child: PageView.builder(
                    controller: _quickPageController,
                    itemCount: pageCount,
                    onPageChanged: (i) => setState(() => _quickPageIndex = i),
                    itemBuilder: (context, page) {
                      final Widget grid;
                      if (page == 0) {
                        grid = _buildQuickGrid(
                          context,
                          items: firstPageItems,
                          showMore: true,
                          colorOffset: 0,
                          isDark: isDark,
                          isLoggedIn: isLoggedIn,
                        );
                      } else {
                        final start = (page - 1) * perPage;
                        final end =
                            (start + perPage).clamp(0, remaining.length);
                        grid = _buildQuickGrid(
                          context,
                          items: remaining.sublist(start, end),
                          showMore: false,
                          colorOffset: firstPageItems.length + start,
                          isDark: isDark,
                          isLoggedIn: isLoggedIn,
                        );
                      }
                      return Padding(
                        padding:
                            const EdgeInsets.symmetric(horizontal: halfGap),
                        child: grid,
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        if (canHomeSplitScreen(context))
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildPageArrowButton(
                    context,
                    icon: Icons.chevron_left_rounded,
                    label:
                        MaterialLocalizations.of(context).previousPageTooltip,
                    enabled: _quickPageIndex > 0,
                    onTap: () => _animateToQuickPage(_quickPageIndex - 1),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _buildPageArrowButton(
                    context,
                    icon: Icons.chevron_right_rounded,
                    label: MaterialLocalizations.of(context).nextPageTooltip,
                    enabled: _quickPageIndex < pageCount - 1,
                    onTap: () => _animateToQuickPage(_quickPageIndex + 1),
                  ),
                ],
              ),
              _buildPageIndicators(pageCount, isDark),
            ],
          )
        else
          _buildPageIndicators(pageCount, isDark, centered: true),
      ],
    );
  }

  void _animateToQuickPage(int page) {
    if (page == _quickPageIndex) return;
    _quickPageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
    );
  }

  Widget _buildPageArrowButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    final colors = context.appColors;
    final colorScheme = Theme.of(context).colorScheme;
    final iconColor = enabled
        ? colorScheme.onSurface
        : colors.textMuted.withValues(alpha: 0.45);

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: AppRadius.button,
            onTap: enabled ? onTap : null,
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(
                icon,
                size: 22,
                color: iconColor,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPageIndicators(
    int pageCount,
    bool isDark, {
    bool centered = false,
  }) {
    return Row(
      mainAxisSize: centered ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment:
          centered ? MainAxisAlignment.center : MainAxisAlignment.end,
      children: List.generate(pageCount, (i) {
        final active = i == _quickPageIndex;
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _animateToQuickPage(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 16 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: active
                      ? context.appColors.brandPrimary
                      : context.appColors.borderSubtle,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildQuickGrid(
    BuildContext context, {
    required List<HomeQuickActionItem> items,
    required bool showMore,
    int colorOffset = 0,
    required bool isDark,
    required bool isLoggedIn,
  }) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: AppSpacing.xs,
        crossAxisSpacing: AppSpacing.sm,
        mainAxisExtent: 54,
      ),
      itemCount: items.length + (showMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index < items.length) {
          final item = items[index];
          final isSelected = widget.selectedActionId == item.id;
          final paletteColor = AppPalette.coursePalette[
              (colorOffset + index) % AppPalette.coursePalette.length];
          return HomeQuickActionCard(
            icon: item.icon,
            svgAsset: item.svgAsset,
            label: item.getLocalizedTitle(context),
            iconColor: paletteColor,
            isSelected: isSelected,
            isDark: isDark,
            onTap: () => openFunctionById(
              context,
              ref,
              item.id,
              onNavigate: widget.onNavigate,
            ),
          );
        }
        // 更多 (第一页末尾固定占位)
        return HomeQuickActionCard(
          icon: Icons.grid_view_outlined,
          label: context.l10n.more,
          iconColor: context.appColors.textMuted,
          isDark: isDark,
          onTap: () => widget.onNavigateToTab(4),
        );
      },
    );
  }
}

/// Individual quick-action tile with accessibility semantics and active state.
class HomeQuickActionCard extends StatelessWidget {
  final IconData icon;
  final String? svgAsset;
  final String label;
  final Color iconColor;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const HomeQuickActionCard({
    super.key,
    required this.icon,
    this.svgAsset,
    required this.label,
    required this.iconColor,
    this.isSelected = false,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = context.appColors.brandPrimary;

    return Semantics(
      button: true,
      label: label,
      selected: isSelected,
      child: Material(
        color: isSelected
            ? activeColor.withValues(alpha: isDark ? 0.16 : 0.08)
            : Colors.transparent,
        borderRadius: AppRadius.card,
        child: InkWell(
          borderRadius: AppRadius.card,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: isDark ? 0.2 : 0.12),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: svgAsset != null
                        ? SvgPicture.asset(
                            svgAsset!,
                            width: 20,
                            height: 20,
                            colorFilter:
                                ColorFilter.mode(iconColor, BlendMode.srcIn),
                          )
                        : Icon(
                            icon,
                            color: iconColor,
                            size: 20,
                          ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: ExcludeSemantics(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                        color: isSelected
                            ? activeColor
                            : Theme.of(context).colorScheme.onSurface,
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
  }
}
