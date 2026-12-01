import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/router/app_navigator.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../workspace/providers/campus_card_cache_provider.dart';
import '../../workspace/providers/electricity_cache_provider.dart';
import '../../workspace/screens/campus_card_recharge_screen.dart';
import '../../workspace/screens/electricity_recharge_screen.dart';
import '../controllers/home_split_navigation.dart';

class _ElectricityRoomDisplayData {
  final String title;
  final String subtitle;
  final String balanceText;
  final Color balanceColor;

  const _ElectricityRoomDisplayData({
    required this.title,
    required this.subtitle,
    required this.balanceText,
    required this.balanceColor,
  });

  factory _ElectricityRoomDisplayData.fromSlot({
    required BuildContext context,
    required DormitoryElectricityState eleState,
    required int slot,
    required bool isDark,
  }) {
    final room = eleState.rooms[slot]!;
    final roomDisplayName =
        room.roomName.isNotEmpty ? room.roomName : room.roomId;
    final eleTitle = room.areaName.isNotEmpty
        ? room.areaName
        : context.l10n.dormitoryElectricity;
    final String eleSubtitle;
    if (room.buildingName.isNotEmpty) {
      eleSubtitle = room.buildingName.endsWith(roomDisplayName)
          ? room.buildingName
          : '${room.buildingName} $roomDisplayName';
    } else {
      eleSubtitle = roomDisplayName;
    }

    final balanceInfo =
        (slot < eleState.balances.length) ? eleState.balances[slot] : null;
    final balanceText = balanceInfo != null
        ? '¥${_formatElectricityBalance(balanceInfo.balance)}'
        : (eleState.isLoading ? '...' : '¥--');

    final double? eleBal =
        balanceInfo != null ? double.tryParse(balanceInfo.balance) : null;
    final bool isLowBalance = eleBal != null && eleBal <= 10.0;
    final Color eleBalanceColor = isLowBalance
        ? const Color(0xFFE53935)
        : (isDark ? Colors.white : const Color(0xFF202124));

    return _ElectricityRoomDisplayData(
      title: eleTitle,
      subtitle: eleSubtitle,
      balanceText: balanceText,
      balanceColor: eleBalanceColor,
    );
  }

  static String _formatElectricityBalance(String rawBalance) {
    final val = double.tryParse(rawBalance);
    if (val != null) {
      return val.toStringAsFixed(2);
    }
    return rawBalance;
  }
}

/// Displays dormitory electricity and campus card balance cards on the home feed.
class HomeBalanceSection extends ConsumerWidget {
  final String? selectedActionId;
  final HomeNavigateCallback onNavigate;

  const HomeBalanceSection({
    super.key,
    required this.selectedActionId,
    required this.onNavigate,
  });

  /// Returns true when electricity or campus card balance should render.
  static bool hasContent(WidgetRef ref) {
    final cardInfo = ref.watch(campusCardCacheProvider).valueOrNull;
    final eleState = ref.watch(electricityCacheProvider);
    final hasAnyRoom = eleState.rooms.any((r) => r != null);
    final isAuthenticated =
        ref.watch(authStateProvider).status == AuthStatus.authenticated;
    return cardInfo != null || hasAnyRoom || isAuthenticated;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cachedCardAsync = ref.watch(campusCardCacheProvider);
    final cardInfo = cachedCardAsync.valueOrNull;

    final eleState = ref.watch(electricityCacheProvider);
    final hasAnyRoom = eleState.rooms.any((r) => r != null);

    final authState = ref.watch(authStateProvider);
    final isAuthenticated = authState.status == AuthStatus.authenticated;

    if (cardInfo == null && !hasAnyRoom && !isAuthenticated) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final List<Widget> cards = [];

    // 1. 宿舍电费卡片（若保存了两个宿舍，合并为一个卡片，且只有一个电的 icon）
    final validRoomSlots = <int>[];
    for (int i = 0; i < eleState.rooms.length; i++) {
      if (eleState.rooms[i] != null) {
        validRoomSlots.add(i);
      }
    }

    if (validRoomSlots.length > 1) {
      final isEleSelected = validRoomSlots.any(
        (slot) => selectedActionId == 'ele_recharge_$slot',
      );
      cards.add(
        _buildMergedElectricityCard(
          context: context,
          ref: ref,
          roomSlots: validRoomSlots,
          eleState: eleState,
          isDark: isDark,
          isSelected: isEleSelected,
        ),
      );
    } else if (validRoomSlots.length == 1) {
      final i = validRoomSlots.first;
      final data = _ElectricityRoomDisplayData.fromSlot(
        context: context,
        eleState: eleState,
        slot: i,
        isDark: isDark,
      );

      cards.add(
        _buildBalanceCardItem(
          context: context,
          icon: Icons.bolt_outlined,
          iconColor: const Color(0xFFFF9800),
          title: data.title,
          subtitle: data.subtitle,
          balanceText: data.balanceText,
          balanceColor: data.balanceColor,
          onTap: () => _openElectricity(context, ref, initialSlot: i),
          isDark: isDark,
          isSelected: selectedActionId == 'ele_recharge_$i',
        ),
      );
    }

    // 2. 校园卡卡片
    if (cardInfo != null || isAuthenticated) {
      final String cardSubtitle;
      final String balanceText;
      if (cardInfo != null) {
        if (cardInfo.name.isNotEmpty && cardInfo.idserial.isNotEmpty) {
          cardSubtitle = '${cardInfo.name} · ${cardInfo.idserial}';
        } else if (cardInfo.idserial.isNotEmpty) {
          cardSubtitle = cardInfo.idserial;
        } else {
          cardSubtitle = context.l10n.funcCampusCard;
        }
        balanceText = '¥${cardInfo.balance}';
      } else {
        cardSubtitle = context.l10n.campusCardRecharge;
        balanceText = cachedCardAsync.isLoading ? '...' : '¥--';
      }

      cards.add(
        _buildBalanceCardItem(
          context: context,
          icon: Icons.credit_card_outlined,
          iconColor: const Color(0xFF1677FF),
          title: context.l10n.funcCampusCard,
          subtitle: cardSubtitle,
          balanceText: balanceText,
          balanceColor: isDark ? Colors.white : const Color(0xFF202124),
          onTap: () => _openCampusCard(context, ref),
          isDark: isDark,
          isSelected: selectedActionId == 'campus_card',
        ),
      );
    }

    if (cards.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(
          context.l10n.feedBalance,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        for (int i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          cards[i],
        ],
      ],
    );
  }

  Widget _buildBalanceCardItem({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String balanceText,
    required Color balanceColor,
    required VoidCallback onTap,
    required bool isDark,
    bool isSelected = false,
  }) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isSelected
            ? theme.colorScheme.primary.withValues(alpha: isDark ? 0.2 : 0.08)
            : (isDark ? const Color(0xFF1E1E1E) : Colors.white),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isSelected
              ? theme.colorScheme.primary
              : (isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : const Color(0xFFE0E0E0)),
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(icon, size: 22, color: iconColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color:
                              isDark ? Colors.white : const Color(0xFF222222),
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  balanceText,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: balanceColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMergedElectricityCard({
    required BuildContext context,
    required WidgetRef ref,
    required List<int> roomSlots,
    required DormitoryElectricityState eleState,
    required bool isDark,
    bool isSelected = false,
  }) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isSelected
            ? theme.colorScheme.primary.withValues(alpha: isDark ? 0.2 : 0.08)
            : (isDark ? const Color(0xFF1E1E1E) : Colors.white),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isSelected
              ? theme.colorScheme.primary
              : (isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : const Color(0xFFE0E0E0)),
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int idx = 0; idx < roomSlots.length; idx++) ...[
                if (idx > 0) const SizedBox(height: 12),
                () {
                  final slot = roomSlots[idx];
                  final data = _ElectricityRoomDisplayData.fromSlot(
                    context: context,
                    eleState: eleState,
                    slot: slot,
                    isDark: isDark,
                  );

                  return InkWell(
                    borderRadius: BorderRadius.circular(4),
                    onTap: () => _openElectricity(
                      context,
                      ref,
                      initialSlot: slot,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          if (idx == 0)
                            const Icon(
                              Icons.bolt_outlined,
                              size: 22,
                              color: Color(0xFFFF9800),
                            )
                          else
                            const SizedBox(width: 22),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  data.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? Colors.white
                                        : const Color(0xFF222222),
                                  ),
                                ),
                                if (data.subtitle.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    data.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: isDark
                                          ? Colors.white60
                                          : Colors.black54,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            data.balanceText,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: data.balanceColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openCampusCard(BuildContext context, WidgetRef ref) async {
    if (canHomeSplitScreen(context)) {
      onNavigate(const CampusCardRechargeScreen(), id: 'campus_card');
      return;
    }
    await AppNavigator.push(
      context,
      '/recharge',
      fallbackBuilder: (_) => const CampusCardRechargeScreen(),
    );
    if (context.mounted) {
      ref.read(campusCardCacheProvider.notifier).refresh();
    }
  }

  Future<void> _openElectricity(
    BuildContext context,
    WidgetRef ref, {
    int initialSlot = 0,
  }) async {
    if (canHomeSplitScreen(context)) {
      onNavigate(
        ElectricityRechargeScreen(initialSlot: initialSlot),
        id: 'ele_recharge_$initialSlot',
      );
      return;
    }
    await AppNavigator.push(
      context,
      '/electricity_recharge',
      extra: {'initialSlot': initialSlot},
      fallbackBuilder: (_) =>
          ElectricityRechargeScreen(initialSlot: initialSlot),
    );
    if (context.mounted) {
      ref.read(electricityCacheProvider.notifier).refresh();
    }
  }
}
