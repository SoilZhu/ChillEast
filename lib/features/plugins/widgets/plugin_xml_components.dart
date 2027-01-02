import 'package:flutter/material.dart';
import 'package:xml/xml.dart';

import '../../../core/theme/app_tokens.dart';

Widget buildPluginXmlTabChip(
  BuildContext context, {
  required String label,
  required bool selected,
  required VoidCallback onTap,
}) {
  final appColors = context.appColors;
  final onSurface = Theme.of(context).colorScheme.onSurface;
  return Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: AppRadius.button,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? appColors.brandPrimary.withValues(alpha: 0.12)
              : appColors.surfaceElevated,
          borderRadius: AppRadius.button,
          border: Border.all(
            color: selected ? appColors.brandPrimary : appColors.borderSubtle,
            width: 1,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: selected ? appColors.brandPrimary : onSurface,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                ),
          ),
        ),
      ),
    ),
  );
}

Widget buildPluginXmlSelectItem(
  BuildContext context, {
  required XmlElement item,
  required bool selected,
  required VoidCallback onTap,
}) {
  final appColors = context.appColors;
  final title = item.getAttribute('title') ?? '';
  final subtitle = item.getAttribute('subtitle');
  final trailing = item.getAttribute('trailing');
  return Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: AppRadius.card,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: selected
              ? appColors.brandPrimary.withValues(alpha: 0.12)
              : appColors.surfaceSubtle,
          borderRadius: AppRadius.card,
          border: Border.all(
            color: selected ? appColors.brandPrimary : appColors.borderSubtle,
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: appColors.textMuted),
                    ),
                ],
              ),
            ),
            if (trailing != null && trailing.isNotEmpty)
              Text(
                trailing,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: appColors.brandPrimary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
          ],
        ),
      ),
    ),
  );
}
