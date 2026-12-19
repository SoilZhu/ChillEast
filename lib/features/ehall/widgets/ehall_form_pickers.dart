import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';

/// Opens a date (and optional time) picker and returns the chosen value + label.
Future<({DateTime dateTime, String label})?> pickEhallDateTime(
  BuildContext context, {
  required DateTime initial,
  required bool withTime,
}) async {
  final picked = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );
  if (picked == null || !context.mounted) return null;
  DateTime finalDt = picked;
  if (withTime) {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !context.mounted) return null;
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
  final label = withTime
      ? '$dateText ${finalDt.hour.toString().padLeft(2, '0')}:${finalDt.minute.toString().padLeft(2, '0')}'
      : dateText;
  return (dateTime: finalDt, label: label);
}

/// Read-only decorated field that opens a picker dialog or bottom sheet on tap.
class EhallPickerField extends StatelessWidget {
  const EhallPickerField({
    super.key,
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

/// Bottom sheet for navigating and selecting a node from an ehall tree lookup.
class EhallTreePickerSheet extends StatefulWidget {
  const EhallTreePickerSheet({
    super.key,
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
  State<EhallTreePickerSheet> createState() => _EhallTreePickerSheetState();
}

class _EhallTreePickerSheetState extends State<EhallTreePickerSheet> {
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

/// Bottom sheet for searching and selecting a user candidate.
class EhallUserPickerSheet extends StatefulWidget {
  const EhallUserPickerSheet({
    super.key,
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
  State<EhallUserPickerSheet> createState() => _EhallUserPickerSheetState();
}

class _EhallUserPickerSheetState extends State<EhallUserPickerSheet> {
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

/// Bottom sheet for adding one detail row to a `formtable` component.
class EhallFormTableRowSheet extends StatefulWidget {
  const EhallFormTableRowSheet({
    super.key,
    required this.title,
    required this.components,
  });

  final String title;
  final List<EhallFormComponent> components;

  @override
  State<EhallFormTableRowSheet> createState() => _EhallFormTableRowSheetState();
}

class _EhallFormTableRowSheetState extends State<EhallFormTableRowSheet> {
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

  Future<void> _pickRowDate(EhallFormComponent comp,
      {bool withTime = false}) async {
    final result = await pickEhallDateTime(
      context,
      initial: DateTime.now(),
      withTime: withTime,
    );
    if (result == null || !mounted) return;
    setState(() {
      _row[comp.name] = result.label;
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
                          EhallPickerField(
                            label:
                                comp.required ? '${comp.label} *' : comp.label,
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
                              labelText: comp.required
                                  ? '${comp.label} *'
                                  : comp.label,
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
