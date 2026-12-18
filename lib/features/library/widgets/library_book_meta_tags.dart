import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';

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
    final neutralBg = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFF2F3F5);
    final neutralText = isDark ? Colors.white54 : Colors.grey[600];

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        if (book.callNumber.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF09C489).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '${context.l10n.callNumber}: ${book.callNumber}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFF09C489),
              ),
            ),
          ),
        if (book.isbn.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: neutralBg,
              borderRadius: BorderRadius.circular(4),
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
              borderRadius: BorderRadius.circular(4),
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
