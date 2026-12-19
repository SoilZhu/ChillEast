import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import 'ehall_outline_card.dart';

/// Outlined [InputDecorationTheme] shared by native ehall dynamic forms.
InputDecorationTheme buildEhallFormInputTheme(AppSemanticColors colors) {
  return InputDecorationTheme(
    filled: false,
    floatingLabelBehavior: FloatingLabelBehavior.auto,
    contentPadding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.md,
    ),
    border: OutlineInputBorder(
      borderRadius: AppRadius.button,
      borderSide: BorderSide(color: colors.borderSubtle, width: 1),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: AppRadius.button,
      borderSide: BorderSide(color: colors.borderSubtle, width: 1),
    ),
    disabledBorder: OutlineInputBorder(
      borderRadius: AppRadius.button,
      borderSide: BorderSide(color: colors.borderSubtle, width: 0.7),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: AppRadius.button,
      borderSide: BorderSide(color: colors.brandPrimary, width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: AppRadius.button,
      borderSide: BorderSide(color: colors.danger, width: 1),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: AppRadius.button,
      borderSide: BorderSide(color: colors.danger, width: 1.5),
    ),
  );
}

/// Banner warning users when a form includes unsupported native components.
class EhallUnsupportedFieldsBanner extends StatelessWidget {
  const EhallUnsupportedFieldsBanner({super.key, required this.components});

  final List<EhallFormComponent> components;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        0,
      ),
      child: EhallOutlineCard(
        child: Row(
          children: [
            Icon(Icons.info_outline_rounded, color: colors.warning),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                '该表单含未适配控件：${components.map((c) => c.label.isNotEmpty ? c.label : c.editor).join('、')}',
                style: textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sticky bottom submit action bar for native ehall dynamic forms.
class EhallFormSubmitBar extends StatelessWidget {
  const EhallFormSubmitBar({
    super.key,
    required this.enabled,
    required this.submitting,
    required this.onSubmit,
  });

  final bool enabled;
  final bool submitting;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: enabled && !submitting ? onSubmit : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              backgroundColor: colors.brandPrimary,
              foregroundColor: cs.onPrimary,
              shape: const RoundedRectangleBorder(
                borderRadius: AppRadius.button,
              ),
            ),
            child: submitting
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: cs.onPrimary,
                    ),
                  )
                : const Text('提交申请'),
          ),
        ),
      ),
    );
  }
}
