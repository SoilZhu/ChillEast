import 'package:flutter/material.dart';

/// 与 App 主题色（#09C489）一致的品牌开关。
class BrandSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  const BrandSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  static const Color _brand = Color(0xFF09C489);

  @override
  Widget build(BuildContext context) {
    final switchWidget = Switch(
      value: value,
      onChanged: onChanged,
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return _brand;
        return null;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return _brand.withValues(alpha: 0.5);
        }
        return null;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.transparent;
        return null;
      }),
    );

    if (semanticLabel != null) {
      return Semantics(
        label: semanticLabel,
        toggled: value,
        onTap: onChanged != null ? () => onChanged!(!value) : null,
        child: switchWidget,
      );
    }
    return switchWidget;
  }
}
