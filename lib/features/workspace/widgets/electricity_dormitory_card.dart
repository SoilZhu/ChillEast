import 'package:flutter/material.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';

/// 单个宿舍电费卡片的选中状态与余额数据
class ElectricitySlotState {
  ElectricityArea? selectedArea;
  ElectricityBuilding? selectedBuilding;
  ElectricityRoom? selectedRoom;
  List<ElectricityBuilding> buildings = [];
  List<ElectricityRoom> rooms = [];
  ElectricityBalanceInfo? balanceInfo;
  bool isLoadingBalance = false;
  String? balanceError;
}

/// 宿舍电费房间选择与余额展示卡片（支持折叠/展开）
class ElectricityDormitoryCard extends StatelessWidget {
  final int slot;
  final bool isExpanded;
  final ElectricitySlotState card;
  final List<ElectricityArea> areas;
  final Color themeColor;
  final Color amberColor;
  final VoidCallback onExpand;
  final VoidCallback onClear;
  final VoidCallback onRefreshBalance;
  final ValueChanged<String?> onAreaChanged;
  final ValueChanged<String?> onBuildingChanged;
  final ValueChanged<String?> onRoomChanged;

  const ElectricityDormitoryCard({
    super.key,
    required this.slot,
    required this.isExpanded,
    required this.card,
    required this.areas,
    required this.themeColor,
    required this.amberColor,
    required this.onExpand,
    required this.onClear,
    required this.onRefreshBalance,
    required this.onAreaChanged,
    required this.onBuildingChanged,
    required this.onRoomChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final String roomDesc;
    final String? balanceVal;
    if (card.selectedRoom != null) {
      roomDesc =
          '${card.selectedArea?.name} - ${card.selectedBuilding?.name} - ${card.selectedRoom?.name}';
      balanceVal = card.balanceInfo != null
          ? '${card.balanceInfo!.balance}元'
          : (card.isLoadingBalance ? '...元' : '--元');
    } else {
      roomDesc = '宿舍 ${slot + 1} (${context.l10n.noRoomSelectedYet})';
      balanceVal = null;
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOutCubic,
      width: double.infinity,
      decoration: BoxDecoration(
        color: isExpanded
            ? (isDark
                ? themeColor.withValues(alpha: 0.1)
                : amberColor.withValues(alpha: 0.05))
            : context.appColors.surfaceElevated,
        borderRadius: AppRadius.card,
        border: Border.all(
          color: isExpanded
              ? (isDark
                  ? themeColor.withValues(alpha: 0.2)
                  : amberColor.withValues(alpha: 0.2))
              : context.appColors.borderSubtle,
        ),
      ),
      child: ClipRRect(
        borderRadius: AppRadius.card,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          switchInCurve: Curves.easeInOutCubic,
          switchOutCurve: Curves.easeInOutCubic,
          layoutBuilder: (currentChild, previousChildren) {
            return Stack(
              alignment: Alignment.topCenter,
              children: <Widget>[
                ...previousChildren,
                if (currentChild != null) currentChild,
              ],
            );
          },
          transitionBuilder: (child, animation) {
            return FadeTransition(
              opacity: animation,
              child: SizeTransition(
                sizeFactor: animation,
                alignment: Alignment.topCenter,
                child: child,
              ),
            );
          },
          child: isExpanded
              ? _buildExpandedContent(context, isDark)
              : _buildCollapsedContent(context, isDark, roomDesc, balanceVal),
        ),
      ),
    );
  }

  Widget _buildCollapsedContent(
    BuildContext context,
    bool isDark,
    String roomDesc,
    String? balanceVal,
  ) {
    final textColor = Theme.of(context).colorScheme.onSurface;
    final mutedColor = context.appColors.textMuted;

    return InkWell(
      key: ValueKey('collapsed_inkwell_$slot'),
      onTap: onExpand,
      borderRadius: AppRadius.card,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    roomDesc,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (balanceVal != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Icon(
                          Icons.bolt_outlined,
                          size: 18,
                          color: mutedColor,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          balanceVal,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: textColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(
              Icons.keyboard_arrow_down,
              size: 18,
              color: mutedColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExpandedContent(BuildContext context, bool isDark) {
    return Container(
      key: ValueKey('expanded_content_$slot'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  card.selectedRoom != null
                      ? '${card.selectedArea?.name} - ${card.selectedBuilding?.name} - ${card.selectedRoom?.name}'
                      : context.l10n.noRoomSelectedYet,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: onClear,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.delete_outline,
                            size: 13,
                            color: isDark ? Colors.white54 : Colors.black54,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            context.l10n.clear,
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? Colors.white54 : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (card.selectedRoom != null) ...[
                    const SizedBox(width: 10),
                    InkWell(
                      onTap: card.isLoadingBalance ? null : onRefreshBalance,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (card.isLoadingBalance)
                              SizedBox(
                                width: 11,
                                height: 11,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.5,
                                  color:
                                      isDark ? Colors.white70 : Colors.black54,
                                ),
                              )
                            else
                              Icon(
                                Icons.refresh,
                                size: 13,
                                color: isDark ? Colors.white54 : Colors.black54,
                              ),
                            const SizedBox(width: 3),
                            Text(
                              card.isLoadingBalance
                                  ? context.l10n.refreshing
                                  : context.l10n.refreshBalance,
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark ? Colors.white54 : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Icon(
                Icons.bolt_outlined,
                size: 18,
                color: context.appColors.textMuted,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: card.balanceError != null && card.balanceInfo == null
                    ? InkWell(
                        onTap: onRefreshBalance,
                        child: Row(
                          children: [
                            Text(
                              context.l10n.fetchFailedClickRetry,
                              style: TextStyle(
                                fontSize: 13,
                                color: context.appColors.danger,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.refresh,
                                size: 13, color: context.appColors.danger),
                          ],
                        ),
                      )
                    : Text(
                        card.balanceInfo != null
                            ? context.l10n.amountYuan(card.balanceInfo!.balance)
                            : (card.isLoadingBalance
                                ? context.l10n.checkingPaymentStatus
                                : context.l10n.amountYuan('0.00')),
                        style: TextStyle(
                          fontSize: 15,
                          color: Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildRoomSelectionBox(
            context,
            isDark,
            context.l10n.campusArea,
            areas.map((e) => e.name).toList(),
            card.selectedArea?.name,
            onAreaChanged,
          ),
          const SizedBox(height: 12),
          _buildRoomSelectionBox(
            context,
            isDark,
            context.l10n.dormBuilding,
            card.buildings.map((e) => e.name).toList(),
            card.selectedBuilding?.name,
            onBuildingChanged,
          ),
          const SizedBox(height: 12),
          _buildRoomSelectionBox(
            context,
            isDark,
            context.l10n.dormRoom,
            card.rooms.map((e) => e.name).toList(),
            card.selectedRoom?.name,
            onRoomChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildRoomSelectionBox(
    BuildContext context,
    bool isDark,
    String label,
    List<String> items,
    String? current,
    ValueChanged<String?> onChanged,
  ) {
    return DropdownButtonFormField<String>(
      key: ValueKey('${slot}_${label}_$current'),
      initialValue: items.contains(current) ? current : null,
      decoration: InputDecoration(
        labelText: label,
        filled: isDark,
        fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : null,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.1)
                  : Colors.grey.withValues(alpha: 0.3)),
        ),
      ),
      items: items
          .map((e) => DropdownMenuItem(
              value: e, child: Text(e, style: const TextStyle(fontSize: 14))))
          .toList(),
      onChanged: onChanged,
      icon: const Icon(Icons.keyboard_arrow_down, size: 20),
    );
  }
}
