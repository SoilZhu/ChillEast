import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';

class ClassroomBorrowAttachmentRow extends StatelessWidget {
  const ClassroomBorrowAttachmentRow({
    super.key,
    required this.isDark,
    required this.attachmentName,
    required this.onClear,
    required this.onPick,
  });

  final bool isDark;
  final String? attachmentName;
  final VoidCallback onClear;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            attachmentName ?? l10n.borrowAttachment,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              color:
                  attachmentName != null ? cs.onSurface : cs.onSurfaceVariant,
            ),
          ),
        ),
        if (attachmentName != null)
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            onPressed: onClear,
          ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 36),
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.button,
            ),
          ),
          onPressed: onPick,
          icon: const Icon(Icons.attach_file, size: 16),
          label: Text(l10n.borrowSelectAttachment),
        ),
      ],
    );
  }
}
