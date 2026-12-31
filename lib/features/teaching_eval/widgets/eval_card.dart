import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';

/// Flat bordered card matching the Sunshine Service visual style.
class EvalCard extends StatelessWidget {
  const EvalCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final content = Padding(
      padding: padding ?? const EdgeInsets.all(AppSpacing.md),
      child: child,
    );

    return Material(
      color: colors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.card,
        side: BorderSide(color: colors.borderSubtle, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? content
          : InkWell(
              borderRadius: AppRadius.card,
              onTap: onTap,
              child: content,
            ),
    );
  }
}
