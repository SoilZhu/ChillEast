import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/state/auth_state.dart';
import '../../../core/utils/l10n_extension.dart';
import '../providers/home_hooks.dart';
import '../providers/home_semester_report_banner_provider.dart';

/// Displays a dismissible home banner below quick actions from academic week 14
/// onward until the user opens or dismisses the semester report for the current
/// semester.
class HomeSemesterReportBanner extends ConsumerWidget {
  final HomeNavigateCallback onNavigate;

  const HomeSemesterReportBanner({
    super.key,
    required this.onNavigate,
  });

  static const int unlockWeek = 14;

  /// Returns true when the banner should be shown for the current user and
  /// semester.
  static bool hasContent(WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    if (authState.status != AuthStatus.authenticated) return false;

    final status = ref.watch(homeSemesterStatusProvider).valueOrNull;
    final currentWeek = status?.currentWeek;
    final semesterKey = status?.semesterKey;
    if (currentWeek == null ||
        currentWeek < unlockWeek ||
        semesterKey == null) {
      return false;
    }

    final viewedAsync = ref.watch(homeSemesterReportViewedProvider);
    return viewedAsync.maybeWhen(
      data: (viewedKey) => viewedKey != semesterKey,
      orElse: () => false,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!hasContent(ref)) return const SizedBox.shrink();

    final semesterKey =
        ref.watch(homeSemesterStatusProvider).valueOrNull?.semesterKey;
    if (semesterKey == null) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    const accentColor = Color(0xFF303F9F);
    final bgColor = isDark
        ? accentColor.withValues(alpha: 0.22)
        : const Color(0xFFEEF1FF);
    final borderColor = isDark
        ? const Color(0xFF7986CB).withValues(alpha: 0.45)
        : const Color(0xFFC5CAE9);
    final titleColor = isDark ? Colors.white : const Color(0xFF1A237E);
    final subtitleColor =
        isDark ? Colors.white70 : const Color(0xFF3949AB);

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () {
            ref
                .read(homeSemesterReportViewedProvider.notifier)
                .markViewed(semesterKey);
            onNavigate('/semester_report', id: 'semester_report');
          },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.history_rounded,
                  size: 22,
                  color: isDark ? const Color(0xFF9FA8DA) : accentColor,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.semesterReportBannerTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: titleColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.l10n.semesterReportBannerSubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: subtitleColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'close') {
                      ref
                          .read(homeSemesterReportViewedProvider.notifier)
                          .markViewed(semesterKey);
                    }
                  },
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  iconSize: 20,
                  icon: Icon(
                    Icons.more_horiz_rounded,
                    color: subtitleColor,
                  ),
                  itemBuilder: (context) => [
                    PopupMenuItem<String>(
                      value: 'close',
                      child: Text(context.l10n.close),
                    ),
                  ],
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: subtitleColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
