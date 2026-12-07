import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/utils/l10n_extension.dart';
import '../controllers/home_split_navigation.dart';
import '../models/home_feed_models.dart';
import '../providers/home_hooks.dart';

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
    required HomeElectricitySlot room,
    required bool isElectricityLoading,
    required bool isDark,
  }) {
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

    final rawBal = room.rawBalance;
    final balanceText = rawBal != null
        ? '¥${_formatElectricityBalance(rawBal)}'
        : (isElectricityLoading ? '...' : '¥--');

    final double? eleBal = rawBal != null ? double.tryParse(rawBal) : null;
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
    final balance = ref.watch(homeBalanceProvider);
    final isAuthenticated =
        ref.watch(authStateProvider).status == AuthStatus.authenticated;
    return balance.hasCardInfo ||
        balance.electricitySlots.isNotEmpty ||
        isAuthenticated;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(homeBalanceProvider);
    final hasAnyRoom = balance.electricitySlots.isNotEmpty;

    final authState = ref.watch(authStateProvider);
    final isAuthenticated = authState.status == AuthStatus.authenticated;

    if (!balance.hasCardInfo && !hasAnyRoom && !isAuthenticated) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final List<Widget> cards = [];

    if (balance.electricitySlots.length > 1) {
      final isEleSelected = balance.electricitySlots.any(
        (s) => selectedActionId == 'ele_recharge_${s.slot}',
      );
      cards.add(
        _buildMergedElectricityCard(
          context: context,
          ref: ref,
          slots: balance.electricitySlots,
          isElectricityLoading: balance.isElectricityLoading,
          isDark: isDark,
          isSelected: isEleSelected,
        ),
      );
    } else if (balance.electricitySlots.length == 1) {
      final room = balance.electricitySlots.first;
      final data = _ElectricityRoomDisplayData.fromSlot(
        context: context,
        room: room,
        isElectricityLoading: balance.isElectricityLoading,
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
          onTap: () => _openElectricity(context, ref, initialSlot: room.slot),
          isDark: isDark,
          isSelected: selectedActionId == 'ele_recharge_${room.slot}',
        ),
      );
    }

    // 2. 校园卡卡片
    if (balance.hasCardInfo || isAuthenticated) {
      final String cardSubtitle;
      final String balanceText;
      if (balance.hasCardInfo) {
        final name = balance.cardName ?? '';
        final idserial = balance.cardIdSerial ?? '';
        if (name.isNotEmpty && idserial.isNotEmpty) {
          cardSubtitle = '$name · $idserial';
        } else if (idserial.isNotEmpty) {
          cardSubtitle = idserial;
        } else {
          cardSubtitle = context.l10n.funcCampusCard;
        }
        balanceText = '¥${balance.cardBalanceText ?? '--'}';
      } else {
        cardSubtitle =
            kIsWeb ? context.l10n.funcPaymentCode : context.l10n.campusCardRecharge;
        balanceText = balance.isCardLoading ? '...' : '¥--';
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
    required List<HomeElectricitySlot> slots,
    required bool isElectricityLoading,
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
              for (int idx = 0; idx < slots.length; idx++) ...[
                if (idx > 0) const SizedBox(height: 12),
                () {
                  final room = slots[idx];
                  final data = _ElectricityRoomDisplayData.fromSlot(
                    context: context,
                    room: room,
                    isElectricityLoading: isElectricityLoading,
                    isDark: isDark,
                  );

                  return InkWell(
                    borderRadius: BorderRadius.circular(4),
                    onTap: () => _openElectricity(
                      context,
                      ref,
                      initialSlot: room.slot,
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
      onNavigate('/recharge', id: 'campus_card');
      return;
    }
    await context.push('/recharge');
    if (context.mounted) {
      ref.read(homeRefreshDetailCachesProvider)?.call();
    }
  }

  Future<void> _openElectricity(
    BuildContext context,
    WidgetRef ref, {
    int initialSlot = 0,
  }) async {
    if (canHomeSplitScreen(context)) {
      onNavigate(
        '/electricity_recharge',
        extra: {'initialSlot': initialSlot},
        id: 'ele_recharge_$initialSlot',
      );
      return;
    }
    await context.push(
      '/electricity_recharge',
      extra: {'initialSlot': initialSlot},
    );
    if (context.mounted) {
      ref.read(homeRefreshDetailCachesProvider)?.call();
    }
  }
}
