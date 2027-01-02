import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';
import '../models/home_feed_models.dart';
import '../providers/home_hooks.dart';

/// Displays today's library seat reservations with sign-in, sign-back, and
/// cancel actions on the home feed.
class HomeLibrarySeatSection extends ConsumerWidget {
  final HomeNavigateCallback onNavigate;

  const HomeLibrarySeatSection({
    super.key,
    required this.onNavigate,
  });

  /// Returns true when at least one library reservation exists for today.
  static bool hasContent(WidgetRef ref) {
    final reserves = ref.watch(homeLibraryReservesProvider).valueOrNull ?? [];
    if (reserves.isEmpty) return false;
    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    return reserves.any((reserve) =>
        reserve.today == todayStr ||
        (reserve.startTime.year == now.year &&
            reserve.startTime.month == now.month &&
            reserve.startTime.day == now.day));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cachedReservesAsync = ref.watch(homeLibraryReservesProvider);
    final reserves = cachedReservesAsync.valueOrNull ?? [];
    if (reserves.isEmpty) {
      return const SizedBox.shrink();
    }

    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final todayReserves = reserves.where((reserve) {
      return reserve.today == todayStr ||
          (reserve.startTime.year == now.year &&
              reserve.startTime.month == now.month &&
              reserve.startTime.day == now.day);
    }).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    if (todayReserves.isEmpty) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = context.appColors.surfaceElevated;
    final borderColor = context.appColors.borderSubtle;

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
              InkWell(
                onTap: () => onNavigate('/library', id: 'library'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.sm,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Icon(
                              Icons.local_library_outlined,
                              size: 16,
                              color: context.appColors.textMuted,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Flexible(
                              child: Text(
                                context.l10n.libraryReservation,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: context.appColors.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: context.appColors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
              for (final reserve in todayReserves)
                _LibrarySeatItemRow(
                  reserve: reserve,
                  isDark: isDark,
                  onTap: () => onNavigate('/library', id: 'library'),
                  onCancel: () =>
                      _handleCancelLibraryReserve(context, ref, reserve),
                  onSignIn: () =>
                      _handleSignInLibraryReserve(context, ref, reserve),
                  onSignBack: () =>
                      _handleSignBackLibraryReserve(context, ref, reserve),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleSignInLibraryReserve(
    BuildContext context,
    WidgetRef ref,
    HomeLibraryReserveItem reserve,
  ) async {
    final l10n = context.l10n;
    try {
      final signIn = ref.read(homeLibrarySignInProvider);
      final success = signIn != null ? await signIn(reserve) : false;

      if (context.mounted && success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                Text(l10n.signInSuccess),
              ],
            ),
            backgroundColor: const Color(0xFF09C489),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.signInFailed(_libraryErrorMessage(e))),
          ),
        );
      }
    }
  }

  Future<void> _handleSignBackLibraryReserve(
    BuildContext context,
    WidgetRef ref,
    HomeLibraryReserveItem reserve,
  ) async {
    final l10n = context.l10n;
    final confirm = await _showConfirmDialog(
      context,
      title: l10n.signBackConfirmTitle,
      content: l10n.signBackConfirmContent(
        reserve.thirdLevelName,
        reserve.seatNum,
      ),
      cancelLabel: l10n.thinkAgain,
      confirmLabel: l10n.confirmSignBack,
    );

    if (confirm != true || !context.mounted) return;

    try {
      final signBack = ref.read(homeLibrarySignBackProvider);
      final success = signBack != null ? await signBack(reserve) : false;
      if (context.mounted && success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.signBackSuccess)),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.signBackFailed(_libraryErrorMessage(e)))),
        );
      }
    }
  }

  Future<void> _handleCancelLibraryReserve(
    BuildContext context,
    WidgetRef ref,
    HomeLibraryReserveItem reserve,
  ) async {
    final l10n = context.l10n;
    final confirm = await _showConfirmDialog(
      context,
      title: l10n.cancelReserveConfirmTitle,
      content: l10n.cancelReserveConfirmContent(
        reserve.thirdLevelName,
        reserve.seatNum,
      ),
      cancelLabel: l10n.thinkAgain,
      confirmLabel: l10n.confirmCancel,
    );

    if (confirm == true && context.mounted) {
      try {
        final cancel = ref.read(homeLibraryCancelProvider);
        final success = cancel != null ? await cancel(reserve.id) : false;
        if (context.mounted && success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.reserveCancelledSuccess)),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                l10n.cancelFailed(
                    e.toString().replaceAll('Exception:', '').trim()),
              ),
            ),
          );
        }
      }
    }
  }

  Future<bool?> _showConfirmDialog(
    BuildContext context, {
    required String title,
    required String content,
    required String cancelLabel,
    required String confirmLabel,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        title: Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        content: Text(content),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: isDark ? Colors.white60 : Colors.black54,
              elevation: 0,
              shadowColor: Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(cancelLabel, style: const TextStyle(fontSize: 14)),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF4D4F),
              foregroundColor: Colors.white,
              elevation: 0,
              shadowColor: Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              minimumSize: const Size(0, 36),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              confirmLabel,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  String _libraryErrorMessage(Object error) {
    return error
        .toString()
        .replaceAll(RegExp(r'^.*?: '), '')
        .replaceAll(RegExp(r'\s*\(code:.*\)$'), '')
        .trim();
  }
}

class _LibrarySeatItemRow extends StatelessWidget {
  final HomeLibraryReserveItem reserve;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onCancel;
  final VoidCallback onSignIn;
  final VoidCallback onSignBack;

  const _LibrarySeatItemRow({
    required this.reserve,
    required this.isDark,
    required this.onTap,
    required this.onCancel,
    required this.onSignIn,
    required this.onSignBack,
  });

  @override
  Widget build(BuildContext context) {
    final timeFormat = DateFormat('HH:mm');
    final timeRange =
        '${timeFormat.format(reserve.startTime)}-${timeFormat.format(reserve.endTime)}';
    final canSignBack = reserve.canSignBack;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. 座位与阅览室名称
            Text(
              '${reserve.seatNum}@${reserve.fullRoomName}',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.sm),

            // 2. 时间与右下角操作按钮
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        Icons.schedule_outlined,
                        size: 14,
                        color: context.appColors.textMuted,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Flexible(
                        child: Text(
                          timeRange,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: context.appColors.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                if (!canSignBack)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: isDark
                              ? context.appColors.textMuted
                              : context.appColors.textMuted,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: onCancel,
                        child: Text(
                          context.l10n.cancel,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.appColors.brandPrimary,
                          foregroundColor:
                              Theme.of(context).colorScheme.onPrimary,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: AppSpacing.sm,
                          ),
                          minimumSize: const Size(0, 36),
                          shape: const RoundedRectangleBorder(
                            borderRadius: AppRadius.button,
                          ),
                        ),
                        onPressed: onSignIn,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.check_circle_outline_rounded,
                              size: 16,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              context.l10n.signIn,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                else
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.appColors.danger,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.sm,
                      ),
                      minimumSize: const Size(0, 36),
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppRadius.button,
                      ),
                    ),
                    onPressed: onSignBack,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.logout_rounded, size: 16),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          context.l10n.signBack,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
