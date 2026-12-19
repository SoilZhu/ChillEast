import 'package:chilleast_core/chilleast_core.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/ehall_provider.dart';
import '../widgets/ehall_form_component_field.dart';
import '../widgets/ehall_form_pickers.dart';
import '../widgets/ehall_form_theme.dart';
import '../widgets/ehall_submit_result_sheet.dart';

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
    final result = await pickEhallDateTime(
      context,
      initial: initial,
      withTime: withTime,
    );
    if (result == null || !mounted) return;
    _displayLabels[comp.name] = result.label;
    await _onFieldChanged(comp.name, result.dateTime.millisecondsSinceEpoch);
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
      builder: (_) => EhallTreePickerSheet(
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
      builder: (_) => EhallUserPickerSheet(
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
      _toast('未找到子表配置，请使用网页版填写');
      return;
    }

    List<EhallFormComponent> schema;
    try {
      schema = await ref
          .read(ehallGatewayProvider)
          .fetchFormTableSchema(childCiTypeId);
    } catch (e) {
      if (mounted) _toast('加载子表失败：$e');
      return;
    }
    if (!mounted) return;
    if (schema.isEmpty) {
      _toast('子表暂无可填字段，请使用网页版填写');
      return;
    }

    final row = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appColors.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
      builder: (_) => EhallFormTableRowSheet(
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

  void _toast(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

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
      await showEhallSubmitResultSheet(context, result);
      if (result.success && mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      await showEhallSubmitResultSheet(
        context,
        EhallSubmitResult(success: false, message: '提交失败：$e'),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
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
          inputDecorationTheme: buildEhallFormInputTheme(colors),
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
          EhallUnsupportedFieldsBanner(components: unsupported),
        Expanded(
          child: Form(
            key: _formKey,
            child: AbsorbPointer(
              absorbing: _submitting,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  for (final comp in visible) ...[
                    EhallFormComponentField(
                      comp: comp,
                      formState: state,
                      values: _values,
                      displayLabels: _displayLabels,
                      controllers: _controllers,
                      uploadedFiles: _uploadedFiles,
                      tableRows: _tableRows,
                      onFieldChanged: (e) => _onFieldChanged(e.name, e.value),
                      onRawValueChanged: (name, value) => _values[name] = value,
                      onPickDate: _pickDate,
                      onPickTreeNode: _pickTreeNode,
                      onPickUser: _pickUser,
                      onUploadFile: _uploadFile,
                      onDeleteFile: _deleteFile,
                      onAddFormTableRow: _addFormTableRow,
                      onRemoveFormTableRow: (c, i) {
                        final rows = _tableRows[c.name] ?? const [];
                        final next = List<Map<String, dynamic>>.from(rows)
                          ..removeAt(i);
                        setState(() {
                          _tableRows[c.name] = next;
                          _values[c.name] = next;
                        });
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ],
              ),
            ),
          ),
        ),
        EhallFormSubmitBar(
          enabled: state.hasPermission,
          submitting: _submitting,
          onSubmit: _submit,
        ),
      ],
    );
  }

}
