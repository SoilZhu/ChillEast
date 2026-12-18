import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';

class QuickReserveMatchButton extends StatelessWidget {
  const QuickReserveMatchButton({
    super.key,
    required this.isMatching,
    required this.isDisabled,
    required this.onPressed,
  });

  final bool isMatching;
  final bool isDisabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    return Align(
      alignment: Alignment.centerRight,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: context.appColors.brandPrimary,
          foregroundColor: onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          minimumSize: const Size(80, 40),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.button),
        ),
        onPressed: isDisabled ? null : onPressed,
        child: isMatching
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: onPrimary,
                ),
              )
            : Text(
                context.l10n.reserve,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );
  }
}
