import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import 'ehall_form_pickers.dart';
import 'ehall_outline_card.dart';

/// Renders a single schema-driven [EhallFormComponent] field widget.
class EhallFormComponentField extends StatelessWidget {
  const EhallFormComponentField({
    super.key,
    required this.comp,
    required this.formState,
    required this.values,
    required this.displayLabels,
    required this.controllers,
    required this.uploadedFiles,
    required this.tableRows,
    required this.onFieldChanged,
    required this.onRawValueChanged,
    required this.onPickDate,
    required this.onPickTreeNode,
    required this.onPickUser,
    required this.onUploadFile,
    required this.onDeleteFile,
    required this.onAddFormTableRow,
    required this.onRemoveFormTableRow,
  });

  final EhallFormComponent comp;
  final EhallDynamicFormState formState;
  final Map<String, dynamic> values;
  final Map<String, String> displayLabels;
  final Map<String, TextEditingController> controllers;
  final Map<String, List<EhallUploadedFile>> uploadedFiles;
  final Map<String, List<Map<String, dynamic>>> tableRows;
  final ValueChanged<({String name, dynamic value})> onFieldChanged;
  final void Function(String name, dynamic value) onRawValueChanged;
  final void Function(EhallFormComponent comp, {required bool withTime})
      onPickDate;
  final ValueChanged<EhallFormComponent> onPickTreeNode;
  final ValueChanged<EhallFormComponent> onPickUser;
  final ValueChanged<EhallFormComponent> onUploadFile;
  final void Function(EhallFormComponent comp, EhallUploadedFile file)
      onDeleteFile;
  final ValueChanged<EhallFormComponent> onAddFormTableRow;
  final void Function(EhallFormComponent comp, int index) onRemoveFormTableRow;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final labelText = comp.required ? '${comp.label} *' : comp.label;

    switch (comp.editor) {
      case 'group':
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: AppSectionHeader(title: comp.label),
        );
      case 'label':
        final text = (values[comp.name] ?? comp.label).toString();
        return Text(
          text,
          style: textTheme.bodySmall?.copyWith(
            color: colors.textMuted,
            height: 1.5,
          ),
        );
      case 'applyuser':
        return const SizedBox.shrink();
      case 'text':
      case 'textarea':
      case 'phonecode':
        final ctrl = controllers.putIfAbsent(
          comp.name,
          () => TextEditingController(text: values[comp.name]?.toString() ?? ''),
        );
        return TextFormField(
          controller: ctrl,
          readOnly: comp.readonly,
          keyboardType: comp.editor == 'phonecode'
              ? TextInputType.phone
              : TextInputType.text,
          maxLines: comp.editor == 'textarea' ? 4 : 1,
          maxLength: comp.maxLength,
          decoration: InputDecoration(
            labelText: labelText,
            hintText: comp.placeholder.isNotEmpty ? comp.placeholder : null,
            helperText: comp.help.isNotEmpty ? comp.help : null,
            border: const OutlineInputBorder(borderRadius: AppRadius.button),
          ),
          onChanged: (v) => onRawValueChanged(comp.name, v),
          validator: (v) {
            if (comp.required && (v == null || v.trim().isEmpty)) {
              return '请填写${comp.label}';
            }
            return null;
          },
        );
      case 'integer':
        final ctrl = controllers.putIfAbsent(
          comp.name,
          () => TextEditingController(text: values[comp.name]?.toString() ?? ''),
        );
        return TextFormField(
          controller: ctrl,
          readOnly: comp.readonly,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: labelText,
            hintText: comp.placeholder.isNotEmpty ? comp.placeholder : null,
            helperText: comp.help.isNotEmpty ? comp.help : null,
            border: const OutlineInputBorder(borderRadius: AppRadius.button),
          ),
          onChanged: (v) {
            final parsed = int.tryParse(v.trim());
            onRawValueChanged(
              comp.name,
              parsed ?? (v.trim().isEmpty ? null : v.trim()),
            );
          },
          validator: (v) {
            final raw = v?.trim() ?? '';
            if (comp.required && raw.isEmpty) {
              return '请填写${comp.label}';
            }
            if (raw.isNotEmpty && int.tryParse(raw) == null) {
              return '请输入整数';
            }
            return null;
          },
        );
      case 'checkbox':
        final options = formState.lookups[comp.referenceType] ?? const [];
        final selectedRaw = (values[comp.name] ?? '').toString();
        final selectedSet = selectedRaw
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toSet();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(labelText, style: textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.xs),
            if (options.isEmpty)
              Text(
                '暂无可选项',
                style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
              )
            else
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final opt in options)
                    FilterChip(
                      label: Text(opt.displayName),
                      selected: selectedSet.contains(opt.name) ||
                          selectedSet.contains(opt.id),
                      onSelected: comp.readonly
                          ? null
                          : (checked) {
                              final next = Set<String>.from(selectedSet);
                              if (checked) {
                                next.add(opt.name);
                              } else {
                                next.remove(opt.name);
                                next.remove(opt.id);
                              }
                              onFieldChanged((
                                name: comp.name,
                                value: next.isEmpty ? null : next.join(','),
                              ));
                            },
                    ),
                ],
              ),
          ],
        );
      case 'lookup':
      case 'radiogroup':
        final options = formState.lookups[comp.referenceType] ?? const [];
        final currentValue = values[comp.name]?.toString();
        if (comp.editor == 'radiogroup') {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(labelText, style: textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final opt in options)
                    ChoiceChip(
                      label: Text(opt.displayName),
                      selected:
                          currentValue == opt.name || currentValue == opt.id,
                      onSelected: comp.readonly
                          ? null
                          : (_) => onFieldChanged(
                              (name: comp.name, value: opt.name)),
                    ),
                ],
              ),
            ],
          );
        }
        return DropdownButtonFormField<String>(
          initialValue: options.any((o) => o.name == currentValue)
              ? currentValue
              : null,
          decoration: InputDecoration(
            labelText: labelText,
            border: const OutlineInputBorder(borderRadius: AppRadius.button),
          ),
          items: [
            for (final opt in options)
              DropdownMenuItem(value: opt.name, child: Text(opt.displayName)),
          ],
          onChanged: comp.readonly
              ? null
              : (v) => onFieldChanged((name: comp.name, value: v)),
          validator: (v) {
            if (comp.required && (v == null || v.isEmpty)) {
              return '请选择${comp.label}';
            }
            return null;
          },
        );
      case 'datepicker':
      case 'datetimepicker':
        final withTime = comp.editor == 'datetimepicker';
        final display = displayLabels[comp.name] ?? '';
        return EhallPickerField(
          label: labelText,
          value: display,
          hint: withTime ? '请选择日期和时间' : '请选择日期',
          icon: withTime
              ? Icons.event_available_rounded
              : Icons.calendar_today_rounded,
          onTap: comp.readonly ? null : () => onPickDate(comp, withTime: withTime),
        );
      case 'reference':
      case 'referencetree':
        final rawRef = values[comp.name];
        final refDisplay = displayLabels[comp.name] ??
            (rawRef is Map
                ? (rawRef['display_name'] ?? rawRef['name'] ?? '').toString()
                : rawRef?.toString() ?? '');
        return EhallPickerField(
          label: labelText,
          value: refDisplay,
          hint: '点击选择',
          icon: Icons.account_tree_outlined,
          onTap: comp.readonly ? null : () => onPickTreeNode(comp),
        );
      case 'userselector':
        return EhallPickerField(
          label: labelText,
          value: displayLabels[comp.name] ?? '',
          hint: '点击选择人员',
          icon: Icons.person_search_outlined,
          onTap: comp.readonly ? null : () => onPickUser(comp),
        );
      case 'dayoff':
        final v = values[comp.name];
        return InputDecorator(
          decoration: InputDecoration(
            labelText: labelText,
            helperText: comp.help.isNotEmpty ? comp.help : null,
            border: const OutlineInputBorder(borderRadius: AppRadius.button),
          ),
          child: Text(
            v == null || v.toString().isEmpty ? '根据起止时间自动计算' : '$v 天',
            style: TextStyle(
              color: v == null || v.toString().isEmpty ? colors.textMuted : null,
            ),
          ),
        );
      case 'upload':
      case 'photo':
        final files = uploadedFiles[comp.name] ?? const [];
        final isPhoto = comp.editor == 'photo';
        return EhallOutlineCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      labelText,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: comp.readonly ? null : () => onUploadFile(comp),
                    icon: Icon(
                      isPhoto
                          ? Icons.add_a_photo_outlined
                          : Icons.upload_file_rounded,
                      size: 18,
                    ),
                    label: Text(isPhoto ? '选择照片' : '上传'),
                  ),
                ],
              ),
              for (final f in files)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    isPhoto ? Icons.image_outlined : Icons.attach_file_rounded,
                    size: 18,
                  ),
                  title: Text(f.displayName, overflow: TextOverflow.ellipsis),
                  trailing: comp.readonly
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () => onDeleteFile(comp, f),
                        ),
                ),
            ],
          ),
        );
      case 'formtable':
        final rows = tableRows[comp.name] ?? const [];
        return EhallOutlineCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      labelText,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed:
                        comp.readonly ? null : () => onAddFormTableRow(comp),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('添加'),
                  ),
                ],
              ),
              if (rows.isEmpty)
                Text(
                  '暂无明细记录',
                  style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
                )
              else
                for (var i = 0; i < rows.length; i++)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      rows[i]
                          .entries
                          .where((e) =>
                              e.value != null && e.value.toString().isNotEmpty)
                          .map((e) => e.value.toString())
                          .join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: comp.readonly
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () => onRemoveFormTableRow(comp, i),
                          ),
                  ),
            ],
          ),
        );
      default:
        return EhallOutlineCard(
          child: Text(
            '${comp.label}（暂不支持控件：${comp.editor}）',
            style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
          ),
        );
    }
  }
}
