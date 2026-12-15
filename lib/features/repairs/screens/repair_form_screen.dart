import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/utils/l10n_extension.dart';
import '../models/repair_models.dart';
import '../services/repair_area_query.dart';
import '../services/repair_service.dart';
import '../widgets/repair_form_field.dart';
import '../widgets/repair_upload_field.dart';

class RepairFormScreen extends ConsumerStatefulWidget {
  final RepairCatalog catalog;
  final RepairOrder? draftOrder;
  const RepairFormScreen({
    super.key,
    required this.catalog,
    this.draftOrder,
  });
  @override
  ConsumerState<RepairFormScreen> createState() => _RepairFormScreenState();
}

class _RepairFormScreenState extends ConsumerState<RepairFormScreen> {
  RepairFormSession? _session;
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, RepairChoice> _choices = {};
  final Map<String, List<RepairAttachedImage>> _attachments = {};
  final Map<String, bool> _uploading = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _formatDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y/$m/$d';
  }

  Future<void> _load() async {
    try {
      final service = ref.read(repairServiceProvider);
      final session = widget.draftOrder != null
          ? await service.loadDraftForm(widget.draftOrder!)
          : await service.loadForm(widget.catalog);
      if (!mounted) return;
      for (final field in session.fields) {
        final rawVal = session.initialValues[field.name];
        String initialText = '';
        if (rawVal is Map) {
          final id = '${rawVal['id'] ?? rawVal['name'] ?? ''}';
          final label = '${rawVal['display_name'] ?? rawVal['name'] ?? id}';
          if (field.isChoice && id.isNotEmpty) {
            _choices[field.name] = RepairChoice(id, label);
          }
          initialText = label;
        } else if (rawVal != null) {
          initialText = '$rawVal'.trim();
          if (field.isChoice && initialText.isNotEmpty) {
            String label = initialText;
            if (field.editor == 'priority') {
              if (initialText == '1') label = '低';
              if (initialText == '2') label = '中';
              if (initialText == '3') label = '高';
            }
            _choices[field.name] = RepairChoice(initialText, label);
            initialText = label;
          }
        }

        if (field.isDate) {
          if (initialText.isNotEmpty) {
            final ts = int.tryParse(initialText);
            if (ts != null) {
              initialText = _formatDate(DateTime.fromMillisecondsSinceEpoch(ts));
            } else {
              final parsed =
                  DateTime.tryParse(initialText.replaceAll('/', '-'));
              if (parsed != null) {
                initialText = _formatDate(parsed);
              }
            }
          } else {
            initialText = _formatDate(DateTime.now());
          }
        }
        _controllers[field.name] = TextEditingController(text: initialText);
      }

      for (final field in session.fields) {
        if (field.isUpload) {
          try {
            final draftFiles = await service.fetchDraftAttachments(
              session.instanceId,
              field.name,
            );
            if (draftFiles.isNotEmpty) {
              _attachments[field.name] = draftFiles
                  .map((a) => RepairAttachedImage(attachment: a))
                  .toList();
            }
          } catch (_) {}
        }
      }

      setState(() {
        _session = session;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e is RepairException
              ? e.message
              : context.l10n.loadFailedCheckNetwork;
        });
      }
    }
  }

  Future<void> _pickDate(RepairField field) async {
    final controller = _controllers[field.name]!;
    final now = DateTime.now();
    DateTime initial = now;
    if (controller.text.isNotEmpty) {
      final sanitized = controller.text.replaceAll('/', '-');
      final parsed = DateTime.tryParse(sanitized);
      if (parsed != null) initial = parsed;
    }

    final isYyrq = field.name == 'yyrq' || field.label.contains('预约日期');
    final firstDate =
        isYyrq ? DateTime(now.year, now.month, now.day) : DateTime(2020);
    final lastDate = isYyrq
        ? DateTime(now.year, now.month, now.day).add(const Duration(days: 7))
        : DateTime(2035);

    if (initial.isBefore(firstDate)) initial = firstDate;
    if (initial.isAfter(lastDate)) initial = lastDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
    );

    if (picked != null) {
      final formatted = _formatDate(picked);
      setState(() {
        controller.text = formatted;
        if (isYyrq && _choices['yywxsj'] != null) {
          final isToday = picked.year == now.year &&
              picked.month == now.month &&
              picked.day == now.day;
          const amTimes = ['8_9', '9_10', '10_11', '11_12'];
          if (isToday &&
              now.hour >= 12 &&
              amTimes.contains(_choices['yywxsj']?.id)) {
            _choices.remove('yywxsj');
            _controllers['yywxsj']?.text = '';
          }
        }
      });
    }
  }

  RepairField? _findAreaField() {
    for (final field in _session?.fields ?? const <RepairField>[]) {
      if (RepairAreaQuery.isAreaField(field)) return field;
    }
    return null;
  }

  bool _isBuildingField(RepairField field) =>
      RepairAreaQuery.isBuildingField(field);

  Future<void> _choose(RepairField field) async {
    var choices = <RepairChoice>[];
    final areaField = _findAreaField();
    final areaChoice =
        areaField == null ? null : _choices[areaField.name];
    final isBuilding = _isBuildingField(field);

    // 楼栋字段依赖“报修区域”；未选区域时不要请求，否则平台会返回
    // 默认的教学楼列表，用户会选出一个与区域不匹配的楼栋。
    if (isBuilding && areaField != null && areaChoice == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.repairsRequiredField(areaField.label)),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    final areaCode = isBuilding ? areaChoice?.id : null;
    final areaLabel = isBuilding ? areaChoice?.label : null;

    try {
      if (field.editor == 'priority') {
        choices = await ref.read(repairServiceProvider).lookup(
            field.referenceType ?? '51ba96d7-9f0c-4077-ac91-921e30fcde3c');
      } else if (field.referenceType != null) {
        List<String>? notInNames;
        if (field.name == 'yywxsj' ||
            field.referenceType == '3965f192-b6ed-11eb-8b80-af0eafc5dd38' ||
            field.label.contains('维修时间')) {
          final now = DateTime.now();
          final todayStr = _formatDate(now);
          final selectedDate = _controllers['yyrq']?.text.trim() ?? todayStr;

          if (selectedDate == todayStr && now.hour >= 12) {
            notInNames = const ['8_9', '9_10', '10_11', '11_12'];
          }
        }
        choices = await ref.read(repairServiceProvider).lookup(
              field.referenceType!,
              notInNames: notInNames,
              areaCode: areaCode,
              areaLabel: areaLabel,
            );
      } else if (field.reference != null) {
        choices = await ref.read(repairServiceProvider).references(
              field.reference!,
              areaCode: areaCode,
              areaLabel: areaLabel,
            );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e is RepairException ? e.message : e.toString()),
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
    if (!mounted) return;
    if (choices.isEmpty) {
      await _editRaw(field);
      return;
    }
    final selected = await showModalBottomSheet<RepairChoice>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 20),
          children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(field.label,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.bold))),
            ...choices.map((choice) => ListTile(
                  title: Text(choice.label),
                  trailing: _choices[field.name]?.id == choice.id
                      ? const Icon(Icons.check, color: Color(0xFF09C489))
                      : null,
                  onTap: () => Navigator.pop(context, choice),
                )),
          ],
        ),
      ),
    );
    if (selected != null) {
      setState(() {
        _choices[field.name] = selected;
        _controllers[field.name]!.text = selected.label;

        // 区域变化后，旧的楼栋选择不再有效，必须清空并重新获取。
        if (RepairAreaQuery.isAreaField(field)) {
          for (final dependent in _session?.fields ?? const <RepairField>[]) {
            if (RepairAreaQuery.isBuildingField(dependent)) {
              _choices.remove(dependent.name);
              _controllers[dependent.name]?.text = '';
            }
          }
        }
      });
    }
  }

  Future<void> _editRaw(RepairField field) async {
    final controller = _controllers[field.name]!;
    final value = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(field.label),
        content: TextField(
            controller: controller,
            autofocus: true,
            decoration:
                InputDecoration(hintText: context.l10n.repairsEnterValue)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: Text(context.l10n.confirm)),
        ],
      ),
    );
    if (value != null) setState(() {});
  }

  Future<void> _pickAndUploadImage(
    RepairField field,
    ImageSource source,
  ) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1920,
        imageQuality: 85,
      );
      if (picked == null) return;

      setState(() => _uploading[field.name] = true);
      final service = ref.read(repairServiceProvider);
      final bytes = await picked.readAsBytes();
      final attachment = await service.uploadAttachment(
        _session!,
        field,
        bytes: bytes,
        fileName: picked.name,
      );
      if (!mounted) return;
      setState(() {
        _attachments.putIfAbsent(field.name, () => []).add(
              RepairAttachedImage(
                attachment: attachment,
                localFilePath: picked.path,
              ),
            );
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e is RepairException
                ? e.message
                : context.l10n.repairsUploadFailed),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading[field.name] = false);
    }
  }

  Future<void> _showImageSourcePicker(RepairField field) async {
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: Text(context.l10n.takePhoto),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndUploadImage(field, ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: Text(context.l10n.chooseFromGallery),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndUploadImage(field, ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteAttachment(
    RepairField field,
    RepairAttachedImage image,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.l10n.repairsDeleteImage),
        content: Text(context.l10n.repairsDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.l10n.confirm),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await ref.read(repairServiceProvider).deleteAttachment(image.attachment.id);
      if (!mounted) return;
      setState(() {
        _attachments[field.name]
            ?.removeWhere((a) => a.attachment.id == image.attachment.id);
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e is RepairException ? e.message : '$e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  bool get _isLogistics =>
      widget.catalog.title.contains('后勤') ||
      widget.catalog.id == '5bbbaf0a-b7b7-11eb-b305-4bcc6b2984af' ||
      widget.catalog.department.contains('后勤');

  bool _isFieldRequired(RepairField field) =>
      _isLogistics ? true : field.required;

  Future<void> _submit({bool isDraft = false}) async {
    final session = _session!;
    final values = <String, dynamic>{};
    for (final field in session.fields) {
      if (field.hidden) continue;
      if (field.isUpload) {
        final count = _attachments[field.name]?.length ?? 0;
        if (!isDraft &&
            !field.readonly &&
            _isFieldRequired(field) &&
            count == 0) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(context.l10n.repairsRequiredField(field.label)),
              behavior: SnackBarBehavior.floating));
          return;
        }
        values[field.name] = count;
        continue;
      }
      final text = _controllers[field.name]?.text.trim() ?? '';
      if (!isDraft &&
          !field.readonly &&
          _isFieldRequired(field) &&
          text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(context.l10n.repairsRequiredField(field.label)),
            behavior: SnackBarBehavior.floating));
        return;
      }
      if (text.isNotEmpty) {
        if (field.isDate) {
          values[field.name] = RepairService.parseDateToTimestamp(text) ?? text;
        } else {
          values[field.name] = _choices[field.name]?.id ?? text;
        }
      }
    }
    setState(() => _submitting = true);
    try {
      await ref
          .read(repairServiceProvider)
          .submit(session, values, isDraft: isDraft);
      if (!mounted) return;
      if (isDraft) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(context.l10n.repairsSaveDraftSuccess),
            behavior: SnackBarBehavior.floating));
        Navigator.pop(context);
      } else {
        await showDialog(
            context: context,
            builder: (_) => AlertDialog(
                    title: Text(context.l10n.repairsSubmitSuccess),
                    content: Text(context.l10n.repairsSubmitSuccessMessage),
                    actions: [
                      FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(context.l10n.gotIt))
                    ]));
        if (mounted) Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e is RepairException
                ? e.message
                : context.l10n.loadFailedCheckNetwork),
            behavior: SnackBarBehavior.floating));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _buildBottomBar(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.12)
                : const Color(0xFFE0E0E0),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            SizedBox(
              height: 38,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF09C489),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                ),
                onPressed: _submitting ? null : () => _submit(isDraft: false),
                child: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        context.l10n.submit,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? theme.scaffoldBackgroundColor : Colors.white;

    Widget body;
    if (_loading) {
      body = const Center(
          child: CircularProgressIndicator(color: Color(0xFF09C489)));
    } else if (_error != null) {
      body = Center(
          child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 14),
                FilledButton(
                    onPressed: () {
                      setState(() {
                        _loading = true;
                        _error = null;
                      });
                      _load();
                    },
                    child: Text(context.l10n.retry))
              ])));
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          ..._session!.fields
              .where((field) => !field.hidden && !field.readonly)
              .map((field) {
            if (field.isUpload) {
              return RepairUploadField(
                field: field,
                images: _attachments[field.name] ?? [],
                isUploading: _uploading[field.name] == true,
                isRequired: _isFieldRequired(field),
                onAddTap: () => _showImageSourcePicker(field),
                onDeleteTap: (img) => _deleteAttachment(field, img),
              );
            }
            return RepairFormField(
              field: field,
              controller: _controllers[field.name]!,
              isRequired: _isFieldRequired(field),
              onPickDate: () => _pickDate(field),
              onChoose: () => _choose(field),
            );
          }),
        ],
      );
    }
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        surfaceTintColor: bgColor,
        foregroundColor: isDark ? Colors.white : Colors.black87,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(widget.draftOrder != null
            ? '${widget.catalog.title} · ${context.l10n.repairsDrafts}'
            : widget.catalog.title),
      ),
      body: body,
      bottomNavigationBar:
          _loading || _error != null ? null : _buildBottomBar(isDark),
    );
  }
}
