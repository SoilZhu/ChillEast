import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/theme/app_tokens.dart';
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

/// Displays dormitory electricity balance cards as an independent feed section.
class HomeElectricitySection extends ConsumerWidget {
  final String? selectedActionId;
  final HomeNavigateCallback onNavigate;

  const HomeElectricitySection({
    super.key,
    required this.selectedActionId,
    required this.onNavigate,
  });

  static bool hasContent(WidgetRef ref) {
    return ref.watch(homeBalanceProvider).electricitySlots.isNotEmpty;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(homeBalanceProvider);
    if (balance.electricitySlots.isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        _buildBalanceSectionHeader(
          icon: Icons.bolt_outlined,
          iconColor: context.appColors.textMuted,
          title: context.l10n.dormitoryElectricity,
        ),
        const SizedBox(height: 12),
        for (int i = 0; i < balance.electricitySlots.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          () {
            final room = balance.electricitySlots[i];
            final data = _ElectricityRoomDisplayData.fromSlot(
              context: context,
              room: room,
              isElectricityLoading: balance.isElectricityLoading,
              isDark: isDark,
            );
            return _buildBalanceCardItem(
              context: context,
              title: data.title,
              subtitle: data.subtitle,
              balanceText: data.balanceText,
              balanceColor: data.balanceColor,
              onTap: () =>
                  _openElectricity(context, ref, onNavigate, initialSlot: room.slot),
              isDark: isDark,
              isSelected: selectedActionId == 'ele_recharge_${room.slot}',
            );
          }(),
        ],
      ],
    );
  }
}

/// Displays the campus card balance card as an independent feed section.
class HomeCampusCardSection extends ConsumerWidget {
  final String? selectedActionId;
  final HomeNavigateCallback onNavigate;

  const HomeCampusCardSection({
    super.key,
    required this.selectedActionId,
    required this.onNavigate,
  });

  static bool hasContent(WidgetRef ref) {
    final balance = ref.watch(homeBalanceProvider);
    final isAuthenticated =
        ref.watch(authStateProvider).status == AuthStatus.authenticated;
    return balance.hasCardInfo || isAuthenticated;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(homeBalanceProvider);
    final isAuthenticated =
        ref.watch(authStateProvider).status == AuthStatus.authenticated;
    if (!balance.hasCardInfo && !isAuthenticated) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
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
      cardSubtitle = kIsWeb
          ? context.l10n.funcPaymentCode
          : context.l10n.campusCardRecharge;
      balanceText = balance.isCardLoading ? '...' : '¥--';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        _buildBalanceSectionHeader(
          icon: Icons.credit_card_outlined,
          iconColor: context.appColors.textMuted,
          title: context.l10n.funcCampusCard,
        ),
        const SizedBox(height: 12),
        _buildBalanceCardItem(
          context: context,
          title: context.l10n.funcCampusCard,
          subtitle: cardSubtitle,
          balanceText: balanceText,
          balanceColor: isDark ? Colors.white : const Color(0xFF202124),
          onTap: () => _openCampusCard(context, ref, onNavigate),
          isDark: isDark,
          isSelected: selectedActionId == 'campus_card',
        ),
      ],
    );
  }
}

/// Displays dormitory electricity and campus card balances in one merged card.
class HomeBalanceSection extends ConsumerWidget {
  final String? selectedActionId;
  final HomeNavigateCallback onNavigate;

  const HomeBalanceSection({
    super.key,
    required this.selectedActionId,
    required this.onNavigate,
  });

  static bool hasContent(WidgetRef ref) {
    return HomeElectricitySection.hasContent(ref) ||
        HomeCampusCardSection.hasContent(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(homeBalanceProvider);
    final isAuthenticated =
        ref.watch(authStateProvider).status == AuthStatus.authenticated;
    final hasElectricity = balance.electricitySlots.isNotEmpty;
    final hasCampusCard = balance.hasCardInfo || isAuthenticated;
    if (!hasElectricity && !hasCampusCard) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = context.appColors.surfaceElevated;
    final borderColor = context.appColors.borderSubtle;
    final rows = <Widget>[];

    if (hasCampusCard) {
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
        cardSubtitle = kIsWeb
            ? context.l10n.funcPaymentCode
            : context.l10n.campusCardRecharge;
        balanceText = balance.isCardLoading ? '...' : '¥--';
      }
      rows.add(
        _buildMergedBalanceRow(
          context: context,
          icon: Icons.credit_card_outlined,
          title: context.l10n.funcCampusCard,
          subtitle: cardSubtitle,
          balanceText: balanceText,
          balanceColor: Theme.of(context).colorScheme.onSurface,
          onTap: () => _openCampusCard(context, ref, onNavigate),
          isDark: isDark,
          isSelected: selectedActionId == 'campus_card',
        ),
      );
    }

    for (final room in balance.electricitySlots) {
      final data = _ElectricityRoomDisplayData.fromSlot(
        context: context,
        room: room,
        isElectricityLoading: balance.isElectricityLoading,
        isDark: isDark,
      );
      rows.add(
        _buildMergedBalanceRow(
          context: context,
          icon: Icons.bolt_outlined,
          title: data.title,
          subtitle: data.subtitle,
          balanceText: data.balanceText,
          balanceColor: data.balanceColor,
          onTap: () =>
              _openElectricity(context, ref, onNavigate, initialSlot: room.slot),
          isDark: isDark,
          isSelected: selectedActionId == 'ele_recharge_${room.slot}',
        ),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppRadius.card,
        border: Border.all(
          color: borderColor,
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.card,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                child: _buildBalanceSectionHeader(
                  icon: Icons.account_balance_wallet_outlined,
                  iconColor: context.appColors.textMuted,
                  title: context.l10n.feedBalance,
                ),
              ),
              ...rows,
            ],
          ),
        ),
      ),
    );
  }
}

Widget _buildMergedBalanceRow({
  required BuildContext context,
  required IconData icon,
  required String title,
  required String subtitle,
  required String balanceText,
  required Color balanceColor,
  required VoidCallback onTap,
  required bool isDark,
  bool isSelected = false,
}) {
  final theme = Theme.of(context);
  return InkWell(
    onTap: onTap,
    child: ColoredBox(
      color: isSelected
          ? theme.colorScheme.primary.withValues(alpha: isDark ? 0.2 : 0.08)
          : Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      icon,
                      size: 16,
                      color: context.appColors.textMuted,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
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
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: context.appColors.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Text(
              balanceText,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: balanceColor,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _buildBalanceSectionHeader({
  required IconData icon,
  required Color iconColor,
  required String title,
}) {
  return Row(
    children: [
      Icon(icon, size: 16, color: iconColor),
      const SizedBox(width: AppSpacing.sm),
      Flexible(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: iconColor,
          ),
        ),
      ),
    ],
  );
}

Widget _buildBalanceCardItem({
  required BuildContext context,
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
          : context.appColors.surfaceElevated,
      borderRadius: AppRadius.card,
      border: Border.all(
        color: isSelected
            ? theme.colorScheme.primary
            : context.appColors.borderSubtle,
        width: isSelected ? 1.5 : 1,
      ),
    ),
    child: Material(
      color: Colors.transparent,
      borderRadius: AppRadius.card,
      child: InkWell(
        borderRadius: AppRadius.card,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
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
                        color: theme.colorScheme.onSurface,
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
                          color: context.appColors.textMuted,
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

Future<void> _openCampusCard(
  BuildContext context,
  WidgetRef ref,
  HomeNavigateCallback onNavigate,
) async {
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
  WidgetRef ref,
  HomeNavigateCallback onNavigate, {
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
