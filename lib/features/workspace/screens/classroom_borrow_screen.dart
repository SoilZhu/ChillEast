import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/l10n_extension.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../services/classroom_service.dart';

/// 借教室申请页。
class ClassroomBorrowScreen extends ConsumerStatefulWidget {
  const ClassroomBorrowScreen({
    super.key,
    required this.room,
    required this.date,
    required this.nodeId,
    required this.nodeLabel,
  });

  final ClassroomModel room;
  final String date;
  final String nodeId;
  final String nodeLabel;

  @override
  ConsumerState<ClassroomBorrowScreen> createState() =>
      _ClassroomBorrowScreenState();
}

class _ClassroomBorrowScreenState extends ConsumerState<ClassroomBorrowScreen> {
  static final RegExp _phoneRegExp = RegExp(
    r'^(1[3-9]\d{9}|0\d{2,3}-\d{7,8})$',
  );
  static const int _maxAttachmentBytes = 2 * 1024 * 1024;
  static const String _allReviewersKey = '__ALL__';

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _reasonController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  bool _loading = true;
  bool _submitting = false;
  bool _tipsExpanded = false;
  String? _loadError;

  ClassroomBorrowConfig _config = const ClassroomBorrowConfig();
  List<ClassroomReviewer> _reviewers = const [];
  String? _selectedReviewerValue;

  Uint8List? _attachmentBytes;
  String? _attachmentName;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final service = ref.read(classroomServiceProvider);
      final results = await Future.wait([
        service.fetchBorrowConfig(),
        service.fetchBorrowReviewers(classroomId: widget.room.classroomId),
      ]);
      if (!mounted) return;
      final config = results[0] as ClassroomBorrowConfig;
      final reviewers = results[1] as List<ClassroomReviewer>;
      setState(() {
        _config = config;
        _reviewers = reviewers;
        _selectedReviewerValue = reviewers.isNotEmpty ? _allReviewersKey : null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e.toString();
      });
    }
  }

  String _formatNodeNumber(String rawNodeId) {
    final cleaned = rawNodeId.replaceAll('-', '').replaceAll(',', '').trim();
    if (cleaned.length == 2) {
      return '$cleaned$cleaned';
    }
    return cleaned;
  }

  Future<void> _pickAttachment() async {
    final result = await FilePicker.platform.pickFiles(withData: true);
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.first;
    final bytes = picked.bytes;
    if (bytes == null) return;
    if (bytes.length > _maxAttachmentBytes) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.borrowAttachmentTooLarge)),
      );
      return;
    }
    setState(() {
      _attachmentBytes = bytes;
      _attachmentName = picked.name;
    });
  }

  String _resolveUserIds() {
    if (_config.skipReviewer || _reviewers.isEmpty) return '';
    if (_selectedReviewerValue == null ||
        _selectedReviewerValue == _allReviewersKey) {
      return _reviewers.map((r) => r.userId).join(',');
    }
    return _selectedReviewerValue!;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _submitting = true);
    try {
      final service = ref.read(classroomServiceProvider);
      if (_attachmentBytes != null && _attachmentName != null) {
        await service.uploadBorrowAttachment(
          bytes: _attachmentBytes!,
          filename: _attachmentName!,
        );
      }
      await service.submitBorrowApplication(
        ClassroomBorrowRequest(
          classroomId: widget.room.classroomId,
          borrowDate: widget.date,
          nodeNumber: _formatNodeNumber(widget.nodeId),
          applyReason: _reasonController.text.trim(),
          phone: _phoneController.text.trim(),
          userIds: _resolveUserIds(),
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.borrowSubmitSuccess)),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(l10n.borrowClassroom),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        surfaceTintColor: Theme.of(context).scaffoldBackgroundColor,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? _buildErrorState()
              : Form(
                  key: _formKey,
                  child: AbsorbPointer(
                    absorbing: _submitting,
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _buildSummaryCard(isDark),
                        if (_config.tips.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _buildTipsCard(isDark),
                        ],
                        const SizedBox(height: 16),
                        _buildReasonField(),
                        const SizedBox(height: 16),
                        _buildPhoneField(),
                        if (!_config.skipReviewer && _reviewers.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          _buildReviewerDropdown(),
                        ],
                        const SizedBox(height: 16),
                        _buildAttachmentSection(isDark),
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor:
                                    Theme.of(context).colorScheme.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                              onPressed: _submitting ? null : _submit,
                              child: _submitting
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(l10n.borrowSubmit),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _loadError ?? context.l10n.loadListFailedRetry,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _loadInitialData,
              child: Text(context.l10n.retry),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(bool isDark) {
    final l10n = context.l10n;
    final subtitleParts = <String>[
      if (widget.room.buildingName.isNotEmpty) widget.room.buildingName,
      l10n.capacityCount(widget.room.zws),
    ];
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0xFFE0E0E0),
          width: 1,
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.room.jsmc,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : const Color(0xFF222222),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitleParts.join(' · '),
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white60 : Colors.black54,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${l10n.borrowDate}：${widget.date} · ${l10n.borrowNode}：${widget.nodeLabel}',
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white60 : Colors.black54,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTipsCard(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0xFFE0E0E0),
          width: 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => setState(() => _tipsExpanded = !_tipsExpanded),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 16,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.l10n.borrowGuidelines,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white : const Color(0xFF222222),
                      ),
                    ),
                  ),
                  Icon(
                    _tipsExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 18,
                    color: isDark ? Colors.white54 : Colors.black54,
                  ),
                ],
              ),
              if (_tipsExpanded) ...[
                const SizedBox(height: 8),
                Text(
                  _config.tips,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.6,
                    color: isDark ? Colors.white60 : Colors.black54,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReasonField() {
    final l10n = context.l10n;
    return TextFormField(
      controller: _reasonController,
      minLines: 3,
      maxLines: 5,
      decoration: InputDecoration(
        labelText: l10n.borrowReason,
        alignLabelWithHint: true,
        hintText: _config.minReasonLength > 0
            ? l10n.borrowReasonMinLength(_config.minReasonLength)
            : l10n.borrowReasonHint,
      ),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (_config.minReasonLength > 0 &&
            text.length < _config.minReasonLength) {
          return l10n.borrowReasonMinLength(_config.minReasonLength);
        }
        if (text.isEmpty) {
          return l10n.borrowReasonHint;
        }
        return null;
      },
    );
  }

  Widget _buildPhoneField() {
    final l10n = context.l10n;
    return TextFormField(
      controller: _phoneController,
      keyboardType: TextInputType.phone,
      decoration: InputDecoration(
        labelText: l10n.borrowPhone,
        hintText: _config.phoneRequired
            ? l10n.borrowPhoneRequiredHint
            : l10n.borrowPhoneOptionalHint,
      ),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (_config.phoneRequired && text.isEmpty) {
          return l10n.borrowPhoneRequiredHint;
        }
        if (text.isNotEmpty && !_phoneRegExp.hasMatch(text)) {
          return l10n.borrowPhoneInvalid;
        }
        return null;
      },
    );
  }

  Widget _buildReviewerDropdown() {
    final l10n = context.l10n;
    return DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: _selectedReviewerValue,
      decoration: InputDecoration(
        labelText: l10n.borrowReviewer,
      ),
      items: [
        DropdownMenuItem<String>(
          value: _allReviewersKey,
          child: Text(
            l10n.borrowSelectAllReviewers,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        ..._reviewers.map(
          (reviewer) => DropdownMenuItem<String>(
            value: reviewer.userId,
            child: Text(
              reviewer.userRealName,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
      validator: (value) =>
          (value == null || value.isEmpty) ? l10n.borrowReviewerRequired : null,
      onChanged: (value) => setState(() => _selectedReviewerValue = value),
    );
  }

  Widget _buildAttachmentSection(bool isDark) {
    final l10n = context.l10n;
    return Row(
      children: [
        Expanded(
          child: Text(
            _attachmentName ?? l10n.borrowAttachment,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              color: _attachmentName != null
                  ? (isDark ? Colors.white : const Color(0xFF222222))
                  : (isDark ? Colors.white60 : Colors.black54),
            ),
          ),
        ),
        if (_attachmentName != null)
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            onPressed: () => setState(() {
              _attachmentBytes = null;
              _attachmentName = null;
            }),
          ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 36),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          onPressed: _pickAttachment,
          icon: const Icon(Icons.attach_file, size: 16),
          label: Text(l10n.borrowSelectAttachment),
        ),
      ],
    );
  }
}
