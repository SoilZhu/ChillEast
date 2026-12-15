import 'package:flutter/material.dart';
import '../../../core/utils/l10n_extension.dart';
import 'package:chilleast_core/chilleast_core.dart';

/// 报修表单通用输入装饰
InputDecoration repairFormInputDecoration({
  required BuildContext context,
  required String label,
  required bool isRequired,
  Widget? suffixIcon,
  bool alignLabelWithHint = false,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final borderColor = isDark ? Colors.white24 : const Color(0xFFDADCE0);
  const primaryGreen = Color(0xFF09C489);

  return InputDecoration(
    labelText: '$label${isRequired ? ' *' : ''}',
    labelStyle: TextStyle(
      fontSize: 14,
      color: isDark ? Colors.white60 : const Color(0xFF757575),
    ),
    floatingLabelStyle: const TextStyle(
      color: primaryGreen,
      fontWeight: FontWeight.w500,
    ),
    filled: false,
    fillColor: Colors.transparent,
    alignLabelWithHint: alignLabelWithHint,
    suffixIcon: suffixIcon,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: BorderSide(color: borderColor, width: 1),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: BorderSide(color: borderColor, width: 1),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: const BorderSide(color: primaryGreen, width: 1.5),
    ),
  );
}

/// 报修表单普通字段组件（日期、选择器、文本/多行文本）
class RepairFormField extends StatelessWidget {
  final RepairField field;
  final TextEditingController controller;
  final bool isRequired;
  final VoidCallback onPickDate;
  final VoidCallback onChoose;

  const RepairFormField({
    super.key,
    required this.field,
    required this.controller,
    required this.isRequired,
    required this.onPickDate,
    required this.onChoose,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (field.isDate || field.isChoice) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: InkWell(
          onTap: field.isDate ? onPickDate : onChoose,
          borderRadius: BorderRadius.circular(6),
          child: InputDecorator(
            decoration: repairFormInputDecoration(
              context: context,
              label: field.label,
              isRequired: isRequired,
              suffixIcon: Icon(
                field.isDate
                    ? Icons.calendar_today_outlined
                    : Icons.expand_more_rounded,
                size: field.isDate ? 20 : 22,
              ),
            ),
            child: Text(
              controller.text.isEmpty
                  ? context.l10n.repairsSelectValue
                  : controller.text,
              style: TextStyle(
                fontSize: 14,
                color: controller.text.isEmpty
                    ? theme.hintColor
                    : theme.textTheme.bodyMedium?.color,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        minLines: field.isMultiline ? 4 : 1,
        maxLines: field.isMultiline ? 7 : 1,
        textInputAction:
            field.isMultiline ? TextInputAction.newline : TextInputAction.next,
        cursorColor: const Color(0xFF09C489),
        style: TextStyle(
          fontSize: 14,
          color: theme.textTheme.bodyMedium?.color,
        ),
        decoration: repairFormInputDecoration(
          context: context,
          label: field.label,
          isRequired: isRequired,
          alignLabelWithHint: field.isMultiline,
        ),
      ),
    );
  }
}
