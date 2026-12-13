import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/utils/l10n_extension.dart';
import '../models/library_models.dart';
import '../providers/library_home_action_provider.dart';
import '../providers/library_provider.dart';
import '../widgets/library_home_cards.dart';
import '../widgets/library_quick_reserve_sheet.dart';

class LibraryHomeScreen extends ConsumerWidget {
  const LibraryHomeScreen({super.key});

  String _errorMessage(BuildContext context, Object error) {
    final raw = error.toString();
    if (raw.contains('统一认证已过期') ||
        raw.contains('登录会话已过期') ||
        raw.contains('登录已失效')) {
      return context.l10n.ssoExpiredRelogin;
    }
    if (raw.contains('NO_VALID_RESERVATION') ||
        raw.contains('服务器未返回') ||
        raw.contains('未返回有效')) {
      return context.l10n.reservationFailed;
    }
    return raw
        .replaceAll(RegExp(r'^.*?: '), '')
        .replaceAll(RegExp(r'\s*\(code:.*\)$'), '')
        .trim();
  }

  Future<void> _handleSignIn(
    BuildContext context,
    WidgetRef ref,
    LibraryReserveModel reserve,
  ) async {
    try {
      final success =
          await ref.read(libraryHomeActionProvider.notifier).signIn(reserve);
      if (context.mounted && success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                Text(context.l10n.checkInSuccessEnjoy),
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
              content: Text(context.l10n
                  .checkInFailedWithReason(_errorMessage(context, e)))),
        );
      }
    }
  }

  Future<void> _handleSignBack(
    BuildContext context,
    WidgetRef ref,
    LibraryReserveModel reserve,
  ) async {
    final confirm = await showLibraryConfirmDialog(
      context,
      title: context.l10n.confirmCheckOutTitle,
      message: context.l10n
          .confirmCheckOutMessage(reserve.thirdLevelName, reserve.seatNum),
      confirmLabel: context.l10n.confirmCheckOut,
    );
    if (!confirm || !context.mounted) return;

    try {
      final success =
          await ref.read(libraryHomeActionProvider.notifier).signBack(reserve);
      if (context.mounted && success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.checkOutSuccess)),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(context.l10n
                  .checkOutFailedWithReason(_errorMessage(context, e)))),
        );
      }
    }
  }

  Future<void> _handleCancelReservation(
    BuildContext context,
    WidgetRef ref,
    LibraryReserveModel reserve,
  ) async {
    final confirm = await showLibraryConfirmDialog(
      context,
      title: context.l10n.confirmCancelReservationTitle,
      message: context.l10n.confirmCancelReservationMessage(
          reserve.thirdLevelName, reserve.seatNum),
      confirmLabel: context.l10n.confirmCancel,
    );
    if (!confirm || !context.mounted) return;

    try {
      final success = await ref
          .read(libraryHomeActionProvider.notifier)
          .cancelReservation(reserve.id);
      if (context.mounted && success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.reservationCancelledSuccess)),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.cancelReservationFailedWithReason(
                e.toString().replaceAll('Exception:', '').trim())),
          ),
        );
      }
    }
  }

  Future<void> _handleQuickReserve(
    BuildContext context,
    WidgetRef ref,
    LibraryReserveModel item,
  ) async {
    final selection = await showLibraryQuickReserveSheet(
      context: context,
      item: item,
    );
    if (selection == null || !context.mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          content: Row(
            children: [
              const CircularProgressIndicator(color: Color(0xFF09C489)),
              const SizedBox(width: 16),
              Text(context.l10n.submittingReservation),
            ],
          ),
        ),
      ),
    );

    try {
      final result = await ref
          .read(libraryHomeActionProvider.notifier)
          .submitQuickReservation(
            roomId: item.roomId,
            seatNum: item.seatNum,
            day: selection.day,
            startTime: selection.startTime,
            endTime: selection.endTime,
          );

      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        _showReserveSuccessDialog(context, item, result, selection);
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        _showReserveFailureDialog(context, _errorMessage(context, e));
      }
    }
  }

  void _showReserveSuccessDialog(
    BuildContext context,
    LibraryReserveModel item,
    LibraryReserveModel result,
    LibraryQuickReserveResult selection,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        title: Row(
          children: [
            const Icon(Icons.check_circle, color: Color(0xFF09C489)),
            const SizedBox(width: 8),
            Text(context.l10n.reservationSuccess,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.l10n.readingRoomLabel(item.fullRoomName)),
            const SizedBox(height: 4),
            Text(context.l10n.seatNumberLabel(
                result.seatNum.isNotEmpty ? result.seatNum : item.seatNum)),
            const SizedBox(height: 4),
            Text(context.l10n.dateLabel(selection.day)),
            const SizedBox(height: 4),
            Text(context.l10n
                .timeValueLabel('${selection.startTime} ~ ${selection.endTime}')),
            const SizedBox(height: 12),
            Text(
              context.l10n.reservationNotice,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF09C489),
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size(0, 36),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.l10n.done,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showReserveFailureDialog(BuildContext context, String errorMsg) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        title: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.red),
            const SizedBox(width: 8),
            Text(context.l10n.reservationFailed,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          errorMsg.isNotEmpty ? errorMsg : context.l10n.reservationFailed,
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF09C489),
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size(0, 36),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.l10n.iUnderstand,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final indexDataAsync = ref.watch(libraryIndexProvider);
    final isProcessing = ref.watch(libraryHomeActionProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(context.l10n.library),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        surfaceTintColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: isDark ? Colors.white : Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: context.l10n.seatReserveHistory,
            onPressed: () => context.push('/library_reserve_history'),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: context.l10n.refresh,
            onPressed: () => ref.read(libraryIndexProvider.notifier).refresh(),
          ),
        ],
      ),
      body: indexDataAsync.when(
        data: (data) => _buildContent(context, ref, data, isProcessing, isDark),
        loading: () => const Center(
          child: CircularProgressIndicator(color: Color(0xFF09C489)),
        ),
        error: (err, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline,
                  size: 48, color: Colors.redAccent),
              const SizedBox(height: 12),
              Text(err.toString().replaceAll('Exception:', '').trim()),
              const SizedBox(height: 12),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF09C489),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6)),
                ),
                onPressed: () =>
                    ref.read(libraryIndexProvider.notifier).refresh(),
                child: Text(context.l10n.retry),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    LibraryIndexData data,
    bool isProcessing,
    bool isDark,
  ) {
    final activeList = data.curReserves;

    return RefreshIndicator(
      color: const Color(0xFF09C489),
      onRefresh: () => ref.read(libraryIndexProvider.notifier).refresh(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (activeList.isNotEmpty)
            for (final reserve in activeList) ...[
              LibraryActiveReservationCard(
                reserve: reserve,
                isProcessing: isProcessing,
                onCancel: () =>
                    _handleCancelReservation(context, ref, reserve),
                onSignIn: () => _handleSignIn(context, ref, reserve),
                onSignBack: () => _handleSignBack(context, ref, reserve),
              ),
              const SizedBox(height: 12),
            ],
          _buildActionGrid(context, isDark),
          const SizedBox(height: 24),
          Row(
            children: [
              Text(
                context.l10n.recentReservations,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              const Spacer(),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF09C489),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => context.push('/library_reserve_history'),
                child: Text(context.l10n.viewAll),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (data.nearReserves.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  context.l10n.noReservationRecords,
                  style: TextStyle(
                      fontSize: 14, color: isDark ? Colors.white38 : Colors.grey),
                ),
              ),
            )
          else
            ...data.nearReserves.map(
              (item) => LibraryHistoryReservationItem(
                item: item,
                showReserveButton: activeList.isEmpty,
                isProcessing: isProcessing,
                onQuickReserve: () => _handleQuickReserve(context, ref, item),
              ),
            ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildActionGrid(BuildContext context, bool isDark) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildActionCard(
                icon: Icons.bolt_rounded,
                title: context.l10n.quickReserve,
                isDark: isDark,
                onTap: () => context.push('/library_quick_reserve'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildActionCard(
                icon: Icons.event_seat_rounded,
                title: context.l10n.reserveSeat,
                isDark: isDark,
                onTap: () => context.push('/library_room'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildActionCard(
                icon: Icons.menu_book_rounded,
                title: context.l10n.bookSearch,
                isDark: isDark,
                onTap: () => context.push('/library_search'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildActionCard(
                icon: Icons.library_books_outlined,
                title: context.l10n.funcBorrowingRecords,
                isDark: isDark,
                onTap: () => context.push('/borrowing_records'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required bool isDark,
    required VoidCallback onTap,
  }) {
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
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: const Color(0xFF09C489),
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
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
