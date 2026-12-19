import 'package:chilleast_core/chilleast_core.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/ehall_provider.dart';
import '../widgets/ehall_outline_card.dart';

class EhallDynamicFormScreen extends ConsumerStatefulWidget {
  const EhallDynamicFormScreen({
    super.key,
    required this.serviceCatalogId,
    required this.title,
  });

  final String serviceCatalogId;
  final String title;

  @override
  ConsumerState<EhallDynamicFormScreen> createState() =>
      _EhallDynamicFormScreenState();
}

class _EhallDynamicFormScreenState
    extends ConsumerState<EhallDynamicFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, String> _displayLabels = {};
  final Map<String, List<EhallUploadedFile>> _uploadedFiles = {};
  final Map<String, List<Map<String, dynamic>>> _tableRows = {};

  EhallDynamicFormState? _formState;
  List<EhallFormComponent> _components = const [];
  Map<String, dynamic> _values = {};
  bool _loading = true;
  bool _submitting = false;
  bool _ruleRunning = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final state = await ref
          .read(ehallGatewayProvider)
          .loadDynamicForm(widget.serviceCatalogId);
      if (!mounted) return;
      _initControllers(state.components, state.values);
      _displayLabels
        ..clear()
        ..addAll(state.resolvedLabels);
      setState(() {
        _formState = state;
        _components = state.components;
        _values = Map<String, dynamic>.from(state.values);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _initControllers(
    List<EhallFormComponent> components,
    Map<String, dynamic> values,
  ) {
    for (final c in components) {
      if (c.editor == 'text' ||
          c.editor == 'textarea' ||
          c.editor == 'integer' ||
          c.editor == 'phonecode') {
        final ctrl = _controllers.putIfAbsent(
          c.name,
          () => TextEditingController(),
        );
        final v = values[c.name];
        ctrl.text = v == null ? '' : v.toString();
      }
    }
  }

  void _recomputeDayOffFields() {
    for (final comp in _components) {
      if (comp.editor != 'dayoff') continue;
      final opts = comp.raw['options'];
      if (opts is! Map) continue;
      final startField = opts['startTime']?.toString() ?? '';
      final endField = opts['endTime']?.toString() ?? '';
      final startRaw = _values[startField];
      final endRaw = _values[endField];
      if (startRaw is int && endRaw is int && startRaw > 0 && endRaw >= startRaw) {
        final s = DateTime.fromMillisecondsSinceEpoch(startRaw);
        final e = DateTime.fromMillisecondsSinceEpoch(endRaw);
        final sDay = DateTime(s.year, s.month, s.day);
        final eDay = DateTime(e.year, e.month, e.day);
        _values[comp.name] = eDay.difference(sDay).inDays + 1;
      }
    }
  }

  Future<void> _onFieldChanged(String fieldName, dynamic value) async {
    setState(() {
      _values[fieldName] = value;
      _recomputeDayOffFields();
    });
    final state = _formState;
    if (state == null || state.formId.isEmpty) return;
    final hasTrigger = state.triggers.any(
      (t) => t.type == 'fieldChange' && t.param?.toString() == fieldName,
    );
    if (!hasTrigger) return;

    setState(() => _ruleRunning = true);
    try {
      final patch = await ref.read(ehallGatewayProvider).executeFormRule(
            formId: state.formId,
            triggerType: 'fieldChange',
            triggerParam: fieldName,
            data: _values,
          );
      if (!mounted) return;
      final applied = state.applyRulePatch(patch, _components, _values);
      for (final entry in patch.values.entries) {
        final ctrl = _controllers[entry.key];
        if (ctrl != null && ctrl.text != (entry.value?.toString() ?? '')) {
          ctrl.text = entry.value?.toString() ?? '';
        }
      }
      setState(() {
        _components = applied.components;
        _values = applied.values;
      });
    } catch (_) {
      // Non-fatal; server will still validate on submit.
    } finally {
      if (mounted) setState(() => _ruleRunning = false);
    }
  }

  Future<void> _pickDate(
    EhallFormComponent comp, {
    bool withTime = false,
  }) async {
    final currentRaw = _values[comp.name];
    final initial = currentRaw is int && currentRaw > 0
        ? DateTime.fromMillisecondsSinceEpoch(currentRaw)
        : DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    DateTime finalDt = picked;
    if (withTime) {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(initial),
      );
      if (time == null || !mounted) return;
      finalDt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        time.hour,
        time.minute,
      );
    }
    final dateText =
        '${finalDt.year}-${finalDt.month.toString().padLeft(2, '0')}-${finalDt.day.toString().padLeft(2, '0')}';
    final text = withTime
        ? '$dateText ${finalDt.hour.toString().padLeft(2, '0')}:${finalDt.minute.toString().padLeft(2, '0')}'
        : dateText;
    _displayLabels[comp.name] = text;
    await _onFieldChanged(comp.name, finalDt.millisecondsSinceEpoch);
  }

  Future<void> _pickTreeNode(EhallFormComponent comp) async {
    final ciTypeId = comp.referenceType.isNotEmpty
        ? comp.referenceType
        : 'a93aae82-a21d-494c-91fe-e7e25de20122';
    final picked = await showModalBottomSheet<EhallTreeNode>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appColors.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
      builder: (_) => _TreePickerSheet(
        gateway: ref.read(ehallGatewayProvider),
        ciTypeId: ciTypeId,
        rootId: EhallGatewayImpl.rootDepartmentId,
        title: comp.label.isNotEmpty ? comp.label : '请选择',
      ),
    );
    if (picked == null) return;
    _displayLabels[comp.name] = picked.displayName;
    await _onFieldChanged(comp.name, picked.id);
  }

  Future<void> _pickUser(EhallFormComponent comp) async {
    final picked = await showModalBottomSheet<EhallUserCandidate>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appColors.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
      builder: (_) => _UserPickerSheet(
        gateway: ref.read(ehallGatewayProvider),
        workOrderData: _values,
        userScope: comp.userScope,
        title: comp.label.isNotEmpty ? comp.label : '选择人员',
      ),
    );
    if (picked == null) return;
    _displayLabels[comp.name] = picked.displayName;
    await _onFieldChanged(comp.name, picked.id);
  }

  Future<void> _uploadFile(EhallFormComponent comp) async {
    final state = _formState;
    if (state == null) return;
    final res = await FilePicker.platform.pickFiles(withData: true);
    if (res == null || res.files.isEmpty) return;
    final file = res.files.first;
    final bytes = file.bytes;
    if (bytes == null) return;
    final instance = '${state.recordId}-${comp.name}';
    try {
      final uploaded = await ref.read(ehallGatewayProvider).uploadAttachment(
            instance: instance,
            filename: file.name,
            bytes: bytes,
          );
      if (!mounted) return;
      final list = List<EhallUploadedFile>.from(
        _uploadedFiles[comp.name] ?? const [],
      )..add(uploaded);
      setState(() {
        _uploadedFiles[comp.name] = list;
        _values[comp.name] =
            list.map((f) => f.id).where((id) => id.isNotEmpty).join(',');
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('上传失败：$e')),
      );
    }
  }

  Future<void> _addFormTableRow(EhallFormComponent comp) async {
    final opts = comp.raw['options'] is Map
        ? Map<String, dynamic>.from(comp.raw['options'] as Map)
        : const <String, dynamic>{};
    final childCiTypeId =
        (opts['reference'] ?? comp.raw['reference'] ?? '').toString();
    if (childCiTypeId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('未找到子表配置，请使用网页版填写')),
      );
      return;
    }

    List<EhallFormComponent> schema;
    try {
      schema = await ref
          .read(ehallGatewayProvider)
          .fetchFormTableSchema(childCiTypeId);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('加载子表失败：$e')),
      );
      return;
    }
    if (!mounted) return;
    if (schema.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('子表暂无可填字段，请使用网页版填写')),
      );
      return;
    }

    final row = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appColors.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
      builder: (_) => _FormTableRowSheet(
        title: comp.label.isNotEmpty ? comp.label : '添加明细',
        components: schema,
      ),
    );
    if (row == null || !mounted) return;
    final rows = List<Map<String, dynamic>>.from(
      _tableRows[comp.name] ?? const [],
    )..add(row);
    setState(() {
      _tableRows[comp.name] = rows;
      _values[comp.name] = rows;
    });
  }

  Future<void> _deleteFile(EhallFormComponent comp, EhallUploadedFile file) async {
    try {
      final ok =
          await ref.read(ehallGatewayProvider).deleteAttachment(file.id);
      if (!mounted) return;
      if (ok) {
        final list = List<EhallUploadedFile>.from(
          _uploadedFiles[comp.name] ?? const [],
        )..removeWhere((f) => f.id == file.id);
        setState(() {
          _uploadedFiles[comp.name] = list;
          _values[comp.name] = list.isEmpty
              ? null
              : list.map((f) => f.id).where((id) => id.isNotEmpty).join(',');
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('删除失败：$e')),
      );
    }
  }

  Future<void> _submit() async {
    final state = _formState;
    if (state == null || _submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _submitting = true);
    try {
      final gw = ref.read(ehallGatewayProvider);
      final submitPayload = Map<String, dynamic>.from(_values);

      // Persist any `formtable` rows via `/v2/plugin/formtable/save` first,
      // matching the real ehall portal behavior captured in ehall14 HAR.
      final tablesToSave = <String, List<Map<String, dynamic>>>{};
      for (final comp in _components) {
        if (comp.editor != 'formtable') continue;
        final rows = _tableRows[comp.name];
        if (rows == null || rows.isEmpty) continue;
        final opts = comp.raw['options'] is Map
            ? Map<String, dynamic>.from(comp.raw['options'] as Map)
            : const <String, dynamic>{};
        final childCiTypeId =
            (opts['reference'] ?? comp.raw['reference'] ?? '').toString();
        tablesToSave[comp.name] = rows
            .map(
              (r) => <String, dynamic>{
                ...r,
                if (childCiTypeId.isNotEmpty) 'type': childCiTypeId,
                'id': r['id'],
              },
            )
            .toList(growable: false);
      }
      if (tablesToSave.isNotEmpty) {
        final savedIds = await gw.saveFormTableRows(
          recordType: state.recordType,
          recordId: state.recordId,
          tables: tablesToSave,
        );
        for (final entry in savedIds.entries) {
          submitPayload[entry.key] = entry.value;
        }
      }

      final result = await gw.submitDynamicForm(
        formState: state,
        payload: submitPayload,
      );
      if (!mounted) return;
      await _showResultBottomSheet(result);
      if (result.success && mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      await _showResultBottomSheet(
        EhallSubmitResult(success: false, message: '提交失败：$e'),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _showResultBottomSheet(EhallSubmitResult result) {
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final cs = theme.colorScheme;
    final textTheme = theme.textTheme;

    return PopScope(
      canPop: !_submitting,
      child: Theme(
        data: theme.copyWith(
          inputDecorationTheme: InputDecorationTheme(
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
          ),
        ),
        child: Scaffold(
          appBar: AppBar(
            title: Text(widget.title),
            actions: [
              if (_ruleRunning)
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
            ],
          ),
          body: _loading
              ? const AppLoadingState(label: '正在加载表单...')
              : _error != null
                  ? AppErrorState(
                      message: '加载表单失败\n$_error',
                      retryLabel: '重试',
                      onRetry: _load,
                    )
                  : _buildFormBody(colors, cs, textTheme),
        ),
      ),
    );
  }

  Widget _buildFormBody(
    AppSemanticColors colors,
    ColorScheme cs,
    TextTheme textTheme,
  ) {
    final state = _formState!;
    final unsupported = _components
        .where((c) => !c.hidden && !c.isNativelySupported)
        .toList(growable: false);
    final visible = _components.where((c) => !c.hidden).toList(growable: false);

    return Column(
      children: [
        if (unsupported.isNotEmpty)
          Padding(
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
                      '该表单含未适配控件：${unsupported.map((c) => c.label.isNotEmpty ? c.label : c.editor).join('、')}',
                      style: textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: Form(
            key: _formKey,
            child: AbsorbPointer(
              absorbing: _submitting,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  for (final comp in visible) ...[
                    _buildComponent(comp, state, colors, textTheme),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: state.hasPermission && !_submitting ? _submit : null,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor: colors.brandPrimary,
                  foregroundColor: cs.onPrimary,
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadius.button,
                  ),
                ),
                child: _submitting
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
        ),
      ],
    );
  }

  Widget _buildComponent(
    EhallFormComponent comp,
    EhallDynamicFormState state,
    AppSemanticColors colors,
    TextTheme textTheme,
  ) {
    final labelText = comp.required ? '${comp.label} *' : comp.label;

    switch (comp.editor) {
      case 'group':
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: AppSectionHeader(title: comp.label),
        );
      case 'label':
        final text = (_values[comp.name] ?? comp.label).toString();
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
        final ctrl = _controllers.putIfAbsent(
          comp.name,
          () => TextEditingController(text: _values[comp.name]?.toString() ?? ''),
        );
        return TextFormField(
          controller: ctrl,
          readOnly: comp.readonly,
          keyboardType:
              comp.editor == 'phonecode' ? TextInputType.phone : TextInputType.text,
          maxLines: comp.editor == 'textarea' ? 4 : 1,
          maxLength: comp.maxLength,
          decoration: InputDecoration(
            labelText: labelText,
            hintText: comp.placeholder.isNotEmpty ? comp.placeholder : null,
            helperText: comp.help.isNotEmpty ? comp.help : null,
            border: const OutlineInputBorder(borderRadius: AppRadius.button),
          ),
          onChanged: (v) => _values[comp.name] = v,
          validator: (v) {
            if (comp.required && (v == null || v.trim().isEmpty)) {
              return '请填写${comp.label}';
            }
            return null;
          },
        );
      case 'integer':
        final ctrl = _controllers.putIfAbsent(
          comp.name,
          () => TextEditingController(text: _values[comp.name]?.toString() ?? ''),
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
            _values[comp.name] = parsed ?? (v.trim().isEmpty ? null : v.trim());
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
        final options = state.lookups[comp.referenceType] ?? const [];
        final selectedRaw = (_values[comp.name] ?? '').toString();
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
                              _onFieldChanged(
                                comp.name,
                                next.isEmpty ? null : next.join(','),
                              );
                            },
                    ),
                ],
              ),
          ],
        );
      case 'lookup':
      case 'radiogroup':
        final options = state.lookups[comp.referenceType] ?? const [];
        final currentValue = _values[comp.name]?.toString();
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
                      selected: currentValue == opt.name || currentValue == opt.id,
                      onSelected: comp.readonly
                          ? null
                          : (_) => _onFieldChanged(comp.name, opt.name),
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
              : (v) => _onFieldChanged(comp.name, v),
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
        final display = _displayLabels[comp.name] ?? '';
        return _PickerField(
          label: labelText,
          value: display,
          hint: withTime ? '请选择日期和时间' : '请选择日期',
          icon: withTime
              ? Icons.event_available_rounded
              : Icons.calendar_today_rounded,
          onTap: comp.readonly
              ? null
              : () => _pickDate(comp, withTime: withTime),
        );
      case 'reference':
      case 'referencetree':
        final rawRef = _values[comp.name];
        final refDisplay = _displayLabels[comp.name] ??
            (rawRef is Map
                ? (rawRef['display_name'] ?? rawRef['name'] ?? '').toString()
                : rawRef?.toString() ?? '');
        return _PickerField(
          label: labelText,
          value: refDisplay,
          hint: '点击选择',
          icon: Icons.account_tree_outlined,
          onTap: comp.readonly ? null : () => _pickTreeNode(comp),
        );
      case 'userselector':
        return _PickerField(
          label: labelText,
          value: _displayLabels[comp.name] ?? '',
          hint: '点击选择人员',
          icon: Icons.person_search_outlined,
          onTap: comp.readonly ? null : () => _pickUser(comp),
        );
      case 'dayoff':
        final v = _values[comp.name];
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
        final files = _uploadedFiles[comp.name] ?? const [];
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
                    onPressed: comp.readonly ? null : () => _uploadFile(comp),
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
                          onPressed: () => _deleteFile(comp, f),
                        ),
                ),
            ],
          ),
        );
      case 'formtable':
        final rows = _tableRows[comp.name] ?? const [];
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
                    onPressed: comp.readonly ? null : () => _addFormTableRow(comp),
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
                          .where((e) => e.value != null && e.value.toString().isNotEmpty)
                          .map((e) => e.value.toString())
                          .join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: comp.readonly
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              final next = List<Map<String, dynamic>>.from(rows)
                                ..removeAt(i);
                              setState(() {
                                _tableRows[comp.name] = next;
                                _values[comp.name] = next;
                              });
                            },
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

class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.value,
    required this.hint,
    required this.icon,
    this.onTap,
  });

  final String label;
  final String value;
  final String hint;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.button,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: Icon(icon, size: 18),
          border: const OutlineInputBorder(borderRadius: AppRadius.button),
        ),
        child: Text(
          value.isNotEmpty ? value : hint,
          style: TextStyle(color: value.isNotEmpty ? null : colors.textMuted),
        ),
      ),
    );
  }
}

class _TreePickerSheet extends StatefulWidget {
  const _TreePickerSheet({
    required this.gateway,
    required this.ciTypeId,
    required this.rootId,
    required this.title,
  });

  final EhallGateway gateway;
  final String ciTypeId;
  final String rootId;
  final String title;

  @override
  State<_TreePickerSheet> createState() => _TreePickerSheetState();
}

class _TreePickerSheetState extends State<_TreePickerSheet> {
  final List<({String id, String label})> _stack = [];
  List<EhallTreeNode> _nodes = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadChildren(widget.rootId, '根级');
  }

  Future<void> _loadChildren(String parentId, String label) async {
    setState(() => _loading = true);
    try {
      final list = await widget.gateway.fetchTreeChildren(
        ciTypeId: widget.ciTypeId,
        parentId: parentId,
      );
      if (!mounted) return;
      setState(() {
        _nodes = list;
        if (_stack.isEmpty || _stack.last.id != parentId) {
          _stack.add((id: parentId, label: label));
        }
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.65,
        child: Column(
          children: [
            AppBar(
              title: Text(widget.title),
              automaticallyImplyLeading: false,
              leading: _stack.length > 1
                  ? IconButton(
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: () {
                        _stack.removeLast();
                        final prev = _stack.removeLast();
                        _loadChildren(prev.id, prev.label);
                      },
                    )
                  : null,
              actions: [
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Expanded(
              child: _loading
                  ? const AppLoadingState()
                  : ListView.builder(
                      itemCount: _nodes.length,
                      itemBuilder: (_, i) {
                        final node = _nodes[i];
                        return ListTile(
                          title: Text(node.displayName),
                          trailing: node.isLeaf
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.chevron_right_rounded),
                                  onPressed: () => _loadChildren(
                                    node.id,
                                    node.displayName,
                                  ),
                                ),
                          onTap: () => Navigator.of(context).pop(node),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UserPickerSheet extends StatefulWidget {
  const _UserPickerSheet({
    required this.gateway,
    required this.workOrderData,
    required this.userScope,
    required this.title,
  });

  final EhallGateway gateway;
  final Map<String, dynamic> workOrderData;
  final Map<String, dynamic> userScope;
  final String title;

  @override
  State<_UserPickerSheet> createState() => _UserPickerSheetState();
}

class _UserPickerSheetState extends State<_UserPickerSheet> {
  final _searchCtrl = TextEditingController();
  List<EhallUserCandidate> _users = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    setState(() => _loading = true);
    try {
      final page = await widget.gateway.fetchUserCandidates(
        workOrderData: widget.workOrderData,
        userScope: widget.userScope,
        query: query,
      );
      if (!mounted) return;
      setState(() {
        _users = page.data;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Column(
          children: [
            AppBar(
              title: Text(widget.title),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: '搜索姓名或工号...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  isDense: true,
                  border: const OutlineInputBorder(
                    borderRadius: AppRadius.button,
                  ),
                ),
                onSubmitted: _search,
              ),
            ),
            Expanded(
              child: _loading
                  ? const AppLoadingState()
                  : _users.isEmpty
                      ? const AppEmptyState(
                          icon: Icons.person_off_outlined,
                          title: '未找到可选人员',
                        )
                      : ListView.builder(
                          itemCount: _users.length,
                          itemBuilder: (_, i) {
                            final u = _users[i];
                            return ListTile(
                              title: Text(u.displayName),
                              subtitle: Text(
                                [u.account, u.departmentName]
                                    .where((e) => e.isNotEmpty)
                                    .join(' · '),
                              ),
                              onTap: () => Navigator.of(context).pop(u),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormTableRowSheet extends StatefulWidget {
  const _FormTableRowSheet({
    required this.title,
    required this.components,
  });

  final String title;
  final List<EhallFormComponent> components;

  @override
  State<_FormTableRowSheet> createState() => _FormTableRowSheetState();
}

class _FormTableRowSheetState extends State<_FormTableRowSheet> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, dynamic> _row = {};

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickRowDate(EhallFormComponent comp, {bool withTime = false}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    DateTime finalDt = picked;
    if (withTime) {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
      );
      if (time == null || !mounted) return;
      finalDt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        time.hour,
        time.minute,
      );
    }
    final dateText =
        '${finalDt.year}-${finalDt.month.toString().padLeft(2, '0')}-${finalDt.day.toString().padLeft(2, '0')}';
    final text = withTime
        ? '$dateText ${finalDt.hour.toString().padLeft(2, '0')}:${finalDt.minute.toString().padLeft(2, '0')}'
        : dateText;
    setState(() {
      _row[comp.name] = text;
    });
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.components
        .where((c) => !c.hidden && c.editor != 'group' && c.editor != 'label')
        .toList(growable: false);
    final colors = context.appColors;
    final cs = Theme.of(context).colorScheme;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.65,
          child: Column(
            children: [
              AppBar(
                title: Text(widget.title),
                automaticallyImplyLeading: false,
                actions: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Expanded(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      for (final comp in visible) ...[
                        if (comp.editor == 'datepicker' ||
                            comp.editor == 'datetimepicker')
                          _PickerField(
                            label: comp.required ? '${comp.label} *' : comp.label,
                            value: _row[comp.name]?.toString() ?? '',
                            hint: comp.editor == 'datetimepicker'
                                ? '请选择日期和时间'
                                : '请选择日期',
                            icon: Icons.calendar_today_rounded,
                            onTap: () => _pickRowDate(
                              comp,
                              withTime: comp.editor == 'datetimepicker',
                            ),
                          )
                        else
                          TextFormField(
                            controller: _controllers.putIfAbsent(
                              comp.name,
                              () => TextEditingController(),
                            ),
                            keyboardType: comp.editor == 'integer'
                                ? TextInputType.number
                                : TextInputType.text,
                            maxLines: comp.editor == 'textarea' ? 3 : 1,
                            decoration: InputDecoration(
                              labelText:
                                  comp.required ? '${comp.label} *' : comp.label,
                              border: const OutlineInputBorder(
                                borderRadius: AppRadius.button,
                              ),
                            ),
                            onChanged: (v) => _row[comp.name] = v.trim(),
                            validator: (v) {
                              if (comp.required &&
                                  (v == null || v.trim().isEmpty)) {
                                return '请填写${comp.label}';
                              }
                              return null;
                            },
                          ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      if (!(_formKey.currentState?.validate() ?? false)) return;
                      Navigator.of(context).pop(_row);
                    },
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      backgroundColor: colors.brandPrimary,
                      foregroundColor: cs.onPrimary,
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppRadius.button,
                      ),
                    ),
                    child: const Text('确定添加'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
