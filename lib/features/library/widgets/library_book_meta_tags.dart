import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';

class LibraryBookMetaTags extends StatelessWidget {
  const LibraryBookMetaTags({
    super.key,
    required this.book,
    required this.isDark,
  });

  final LibraryBook book;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final neutralBg = colors.surfaceSubtle;
    final neutralText = colors.textMuted;

    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: 6,
      children: [
        if (book.callNumber.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: colors.brandPrimary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Text(
              '${context.l10n.callNumber}: ${book.callNumber}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: colors.brandPrimary,
              ),
            ),
          ),
        if (book.isbn.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: neutralBg,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Text(
              'ISBN: ${book.isbn}',
              style: TextStyle(fontSize: 11, color: neutralText),
            ),
          ),
        if (book.publishYear.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: neutralBg,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Text(
              book.publishYear,
              style: TextStyle(fontSize: 11, color: neutralText),
            ),
          ),
      ],
    );
  }
}
