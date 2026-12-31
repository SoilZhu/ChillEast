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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.local_library_outlined,
              size: 20,
              color: context.appColors.textMuted,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                context.l10n.libraryReservation,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (int i = 0; i < todayReserves.length; i++) ...[
          _LibrarySeatItemCard(
            reserve: todayReserves[i],
            isDark: isDark,
            onTap: () => onNavigate('/library', id: 'library'),
            onCancel: () =>
                _handleCancelLibraryReserve(context, ref, todayReserves[i]),
            onSignIn: () =>
                _handleSignInLibraryReserve(context, ref, todayReserves[i]),
            onSignBack: () =>
                _handleSignBackLibraryReserve(context, ref, todayReserves[i]),
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 4),
      ],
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

class _LibrarySeatItemCard extends StatelessWidget {
  final HomeLibraryReserveItem reserve;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onCancel;
  final VoidCallback onSignIn;
  final VoidCallback onSignBack;

  const _LibrarySeatItemCard({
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

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0xFFE0E0E0),
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                      // 1. 座位与阅览室名称
                      Text(
                        '${reserve.seatNum}@${reserve.fullRoomName}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color:
                              isDark ? Colors.white : const Color(0xFF222222),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),

                      // 2. 时间与右下角操作按钮
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              timeRange,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark ? Colors.white54 : Colors.black54,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (!canSignBack)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextButton(
                                  style: TextButton.styleFrom(
                                    foregroundColor: isDark
                                        ? Colors.white60
                                        : Colors.black54,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: onCancel,
                                  child: Text(
                                    context.l10n.cancel,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF09C489),
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 8),
                                    minimumSize: const Size(0, 36),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(6),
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
                                      const SizedBox(width: 4),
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
                                backgroundColor: const Color(0xFFFF4D4F),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                minimumSize: const Size(0, 36),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                              onPressed: onSignBack,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.logout_rounded, size: 16),
                                  const SizedBox(width: 4),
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
        ),
      ),
    );
  }
}
