import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';

/// Shows a bottom sheet summarizing an ehall form submission result.
Future<void> showEhallSubmitResultSheet(
  BuildContext context,
  EhallSubmitResult result,
) {
  final colors = context.appColors;
  final cs = Theme.of(context).colorScheme;
  final textTheme = Theme.of(context).textTheme;
  final accent = result.success ? colors.success : colors.danger;
  final icon = result.success
      ? Icons.check_circle_outline_rounded
      : Icons.error_outline_rounded;
  final title = result.success ? '申请已提交' : '提交未通过';

  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: colors.surfaceElevated,
    shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.md,
          AppSpacing.xl,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colors.borderSubtle,
                borderRadius: AppRadius.button,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: accent, size: 28),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              title,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              result.message,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textMuted,
                height: 1.5,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(sheetContext).pop(),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor: colors.brandPrimary,
                  foregroundColor: cs.onPrimary,
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadius.button,
                  ),
                ),
                child: const Text('知道了'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
