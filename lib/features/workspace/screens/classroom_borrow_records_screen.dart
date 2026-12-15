import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/l10n_extension.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../services/classroom_service.dart';

/// 借教室申请记录页。
class ClassroomBorrowRecordsScreen extends ConsumerStatefulWidget {
  const ClassroomBorrowRecordsScreen({super.key});

  @override
  ConsumerState<ClassroomBorrowRecordsScreen> createState() =>
      _ClassroomBorrowRecordsScreenState();
}

class _ClassroomBorrowRecordsScreenState
    extends ConsumerState<ClassroomBorrowRecordsScreen> {
  bool _loading = true;
  String? _error;
  List<ClassroomBorrowRecord> _records = const [];

  @override
  void initState() {
    super.initState();
    _loadRecords();
  }

  Future<void> _loadRecords() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final records =
          await ref.read(classroomServiceProvider).fetchBorrowRecords();
      if (!mounted) return;
      setState(() {
        _records = records;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Color _stateColor(String state) {
    switch (state) {
      case '审核通过':
        return Colors.teal;
      case '申请失败':
        return Colors.redAccent;
      case '待审核':
        return Colors.indigo;
      case '待送审':
        return Colors.blueGrey;
      default:
        return Colors.grey;
    }
  }

  Future<void> _confirmRevoke(ClassroomBorrowRecord record) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.borrowRevoke),
        content: Text(l10n.borrowRevokeConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(classroomServiceProvider).revokeBorrowApplication(
            shid: record.ywInstanceId,
            jyid: record.jsjyId,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.borrowRevokeSuccess)),
      );
      await _loadRecords();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  void _showDetailSheet(ClassroomBorrowRecord record) {
    final l10n = context.l10n;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        record.classroomName.isNotEmpty
                            ? record.classroomName
                            : record.courseName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      record.state,
                      style: TextStyle(
                        color: _stateColor(record.state),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _detailRow(l10n.borrowStatus, record.state),
                if (record.campus.isNotEmpty)
                  _detailRow(l10n.campus, record.campus),
                if (record.building.isNotEmpty)
                  _detailRow(l10n.building, record.building),
                if (record.weekly.isNotEmpty || record.dayOfWeek.isNotEmpty)
                  _detailRow(
                    l10n.borrowDate,
                    '第${record.weekly}周 ${record.dayOfWeek}'.trim(),
                  ),
                if (record.node.isNotEmpty)
                  _detailRow(l10n.borrowNode, record.node),
                if (record.classroomCapacity.isNotEmpty)
                  _detailRow(
                    l10n.classroom,
                    l10n.capacityCount(record.classroomCapacity),
                  ),
                if (record.phone.isNotEmpty)
                  _detailRow(l10n.borrowPhone, record.phone),
                if (record.remarks.isNotEmpty)
                  _detailRow(l10n.borrowReason, record.remarks),
                if (record.canRevoke) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                      ),
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        _confirmRevoke(record);
                      },
                      child: Text(l10n.borrowRevoke),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: Colors.grey[600]),
            ),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(l10n.borrowClassroomRecords),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        surfaceTintColor: Theme.of(context).scaffoldBackgroundColor,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton(
                          onPressed: _loadRecords,
                          child: Text(l10n.retry),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadRecords,
                  child: _records.isEmpty
                      ? ListView(
                          children: [
                            SizedBox(
                              height: MediaQuery.of(context).size.height * 0.6,
                              child: Center(
                                child: Text(
                                  l10n.borrowNoRecords,
                                  style: TextStyle(color: Colors.grey[500]),
                                ),
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _records.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final record = _records[index];
                            final title = record.classroomName.isNotEmpty
                                ? record.classroomName
                                : record.courseName;
                            final meta = <String>[
                              if (record.building.isNotEmpty) record.building,
                              if (record.node.isNotEmpty) record.node,
                              if (record.weekly.isNotEmpty)
                                '第${record.weekly}周 ${record.dayOfWeek}'.trim(),
                            ];
                            return Card(
                              elevation: 0,
                              color: Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerHighest
                                  .withValues(alpha: 0.4),
                              child: ListTile(
                                title: Text(
                                  title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: meta.isNotEmpty
                                    ? Text(meta.join(' · '))
                                    : null,
                                trailing: Text(
                                  record.state,
                                  style: TextStyle(
                                    color: _stateColor(record.state),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                onTap: () => _showDetailSheet(record),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
