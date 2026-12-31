part of 'library_home_screen.dart';

extension _LibraryHomeActionGrid on LibraryHomeScreen {
  Widget _buildActionGrid(BuildContext context, bool isDark) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildActionCard(
                context: context,
                icon: Icons.bolt_rounded,
                title: context.l10n.quickReserve,
                isDark: isDark,
                onTap: () => context.push('/library_quick_reserve'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildActionCard(
                context: context,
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
                context: context,
                icon: Icons.menu_book_rounded,
                title: context.l10n.bookSearch,
                isDark: isDark,
                onTap: () => context.push('/library_search'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildActionCard(
                context: context,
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
    required BuildContext context,
    required IconData icon,
    required String title,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final colors = context.appColors;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: AppRadius.card,
        border: Border.all(
          color: colors.borderSubtle,
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadius.card,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: colors.brandPrimary,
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
                      color: onSurface,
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
