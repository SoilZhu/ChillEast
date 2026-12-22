import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import '../../../core/utils/l10n_extension.dart';

/// 快速预约匹配成功结果卡片
class QuickReserveMatchedCard extends StatelessWidget {
  final LibraryMatchedSeatModel seat;
  final String selectedDay;
  final int cooldownRemaining;
  final bool isSubmitting;
  final VoidCallback onReMatch;
  final VoidCallback onConfirm;

  const QuickReserveMatchedCard({
    super.key,
    required this.seat,
    required this.selectedDay,
    required this.cooldownRemaining,
    required this.isSubmitting,
    required this.onReMatch,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cooldownActive = cooldownRemaining > 0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: const Color(0xFF09C489),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF09C489).withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.seatNumberLabel(seat.seatNum),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : const Color(0xFF222222),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                Icons.room_rounded,
                size: 16,
                color: isDark ? Colors.white38 : Colors.grey[600],
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  seat.fullRoomName,
                  style: TextStyle(
                    fontSize: 14,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                Icons.schedule_rounded,
                size: 16,
                color: isDark ? Colors.white38 : Colors.grey[600],
              ),
              const SizedBox(width: 6),
              Text(
                '$selectedDay  ${seat.formattedTimeRange} (${seat.duration}h)',
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white38 : Colors.grey[600],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: isDark ? Colors.white54 : Colors.grey[600],
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: cooldownActive || isSubmitting ? null : onReMatch,
                child: Text(
                  cooldownActive
                      ? context.l10n
                          .changeAnotherSeatWithCooldown(cooldownRemaining)
                      : context.l10n.changeAnotherSeat,
                  style: TextStyle(
                    fontSize: 14,
                    color: cooldownActive
                        ? (isDark ? Colors.white24 : Colors.grey[400])
                        : (isDark ? Colors.white54 : Colors.grey[600]),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF09C489),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                  minimumSize: const Size(80, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                onPressed: isSubmitting ? null : onConfirm,
                child: isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        context.l10n.confirmQuickReserve,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 快速预约未匹配到座位时的提示卡片
class QuickReserveErrorCard extends StatelessWidget {
  final String? errorMessage;
  final VoidCallback onRetry;

  const QuickReserveErrorCard({
    super.key,
    required this.errorMessage,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: Colors.orange.withValues(alpha: 0.5),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: Colors.orange,
            size: 32,
          ),
          const SizedBox(height: 10),
          Text(
            errorMessage ?? context.l10n.noMatchedSeatFound,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: isDark ? Colors.white70 : Colors.black87,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: onRetry,
            child: Text(
              context.l10n.retry,
              style: const TextStyle(
                color: Color(0xFF09C489),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
