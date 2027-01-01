import 'package:flutter/material.dart';

import '../../../core/ai/models/ai_attachment.dart';
import '../../../core/platform/local_file_image.dart';
import '../../../core/theme/app_tokens.dart';

class AiDraftAttachmentChip extends StatelessWidget {
  final AiAttachment attachment;
  final bool isDark;
  final VoidCallback onRemove;

  const AiDraftAttachmentChip({
    super.key,
    required this.attachment,
    required this.isDark,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final docIcon = attachment.kind == AiAttachmentKind.xlsx
        ? Icons.table_chart_outlined
        : Icons.description_outlined;
    final colors = context.appColors;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final docColor = attachment.kind == AiAttachmentKind.xlsx
        ? colors.success
        : colors.info;

    return Container(
      height: 40,
      constraints: const BoxConstraints(maxWidth: 190),
      padding: const EdgeInsets.only(left: 4, right: 6),
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: AppRadius.card,
        border: Border.all(
          color: colors.brandPrimary.withValues(alpha: 0.4),
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (attachment.isImage && localFileExistsSync(attachment.path))
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: buildLocalFileImage(
                attachment.path,
                width: 32,
                height: 32,
                fit: BoxFit.cover,
              ),
            )
          else
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: docColor.withValues(alpha: isDark ? 0.25 : 0.12),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(docIcon, size: 18, color: docColor),
            ),
          if (!attachment.isImage) ...[
            const SizedBox(width: 6),
            Flexible(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    attachment.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: onSurface,
                    ),
                  ),
                  if (attachment.formattedSize.isNotEmpty)
                    Text(
                      attachment.formattedSize,
                      style: TextStyle(
                        fontSize: 10,
                        color: colors.textMuted,
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onRemove,
            behavior: HitTestBehavior.opaque,
            child: Icon(
              Icons.close_rounded,
              size: 16,
              color: colors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
