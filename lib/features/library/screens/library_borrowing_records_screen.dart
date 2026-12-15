import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/l10n_extension.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../providers/library_provider.dart';

/// 原生图书馆借阅记录页面（数据由 `chilleast_core` 的 [LibraryBookGateway] 拉取解析）。
class LibraryBorrowingRecordsScreen extends ConsumerStatefulWidget {
  const LibraryBorrowingRecordsScreen({super.key});

  @override
  ConsumerState<LibraryBorrowingRecordsScreen> createState() =>
      _LibraryBorrowingRecordsScreenState();
}

class _LibraryBorrowingRecordsScreenState
    extends ConsumerState<LibraryBorrowingRecordsScreen> {
  static const Color _accentColor = Color(0xFF09C489);

  CancelToken? _cancelToken;
  LibraryBorrowStatus? _status;
  bool _isLoading = true;
  String? _error;
  final Set<int> _renewingIndices = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _cancelToken?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    _cancelToken?.cancel();
    final cancelToken = CancelToken();
    _cancelToken = cancelToken;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final result = await ref
          .read(libraryBookServiceProvider)
          .getBorrowingRecords(cancelToken: cancelToken);
      if (!mounted || cancelToken.isCancelled) return;
      setState(() {
        _status = result;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || cancelToken.isCancelled) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _renew(int index, LibraryBorrowRecord record) async {
    final status = _status;
    if (status == null || !record.canRenew || _renewingIndices.contains(index)) {
      return;
    }

    setState(() => _renewingIndices.add(index));
    try {
      final result = await ref.read(libraryBookServiceProvider).renewBook(
            sn: status.sn,
            token: status.token,
            renewParam: record.renewParam,
          );
      if (!mounted) return;
      final updated = List<LibraryBorrowRecord>.of(status.records);
      updated[index] = record.copyWith(
        dueDate: result.dueDate,
        renewDate: result.renewDate,
        renewCount: result.renewTimes,
        renewMsg: result.message,
      );
      setState(() {
        _status = LibraryBorrowStatus(
          totalCount: status.totalCount,
          statusTitle: status.statusTitle,
          sn: status.sn,
          token: status.token,
          records: updated,
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _renewingIndices.remove(index));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.funcBorrowingRecords),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isLoading ? null : _load,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _buildBody(isDark, colorScheme, textTheme),
      ),
    );
  }

  Widget _buildBody(
    bool isDark,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    if (_isLoading && _status == null) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('正在获取借阅记录...'),
          ],
        ),
      );
    }

    if (_error != null && _status == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 80),
          Icon(Icons.error_outline, size: 48, color: colorScheme.error),
          const SizedBox(height: 12),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: colorScheme.error),
          ),
          const SizedBox(height: 16),
          Center(
            child: FilledButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('重试'),
            ),
          ),
        ],
      );
    }

    final status = _status ?? LibraryBorrowStatus.empty;
    final headerText = status.statusTitle.isNotEmpty
        ? status.statusTitle
        : '目前借书${status.totalCount}本';

    if (status.records.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 100),
          Icon(
            Icons.menu_book_outlined,
            size: 56,
            color: colorScheme.outline,
          ),
          const SizedBox(height: 12),
          Text(
            headerText,
            textAlign: TextAlign.center,
            style: textTheme.titleMedium,
          ),
        ],
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: status.records.length + 1,
      itemBuilder: (context, idx) {
        if (idx == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              headerText,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white54 : Colors.grey[700],
              ),
            ),
          );
        }

        final recordIndex = idx - 1;
        return _buildRecordCard(
          recordIndex,
          status.records[recordIndex],
          isDark,
          colorScheme,
        );
      },
    );
  }

  Widget _buildRecordCard(
    int recordIndex,
    LibraryBorrowRecord record,
    bool isDark,
    ColorScheme colorScheme,
  ) {
    final isRenewing = _renewingIndices.contains(recordIndex);
    final subtitleParts = [
      if (record.author.isNotEmpty) record.author,
      if (record.location.isNotEmpty) record.location,
    ];
    final tagBg = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFF2F3F5);
    final tagTextColor = isDark ? Colors.white70 : Colors.grey[700];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0xFFE8E8E8),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 题名
            Text(
              record.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),

            if (subtitleParts.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                subtitleParts.join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white70 : Colors.grey[700],
                ),
              ),
            ],

            const SizedBox(height: 8),

            // 索书号 / 条码 / 续借次数标签（与查书页样式一致）
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (record.callNumber.isNotEmpty)
                  _buildTag(
                    '${context.l10n.callNumber}: ${record.callNumber}',
                    bgColor: _accentColor.withValues(alpha: 0.12),
                    textColor: _accentColor,
                    bold: true,
                  ),
                if (record.barcode.isNotEmpty)
                  _buildTag(
                    '条码: ${record.barcode}',
                    bgColor: tagBg,
                    textColor: tagTextColor,
                  ),
                if (record.renewCount.isNotEmpty)
                  _buildTag(
                    '续借 ${record.renewCount} 次',
                    bgColor: tagBg,
                    textColor: tagTextColor,
                  ),
              ],
            ),

            const SizedBox(height: 10),

            // 底部：左侧借还日期/提示，右下角续借按钮
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (record.borrowDate.isNotEmpty ||
                          record.dueDate.isNotEmpty)
                        Text(
                          [
                            if (record.borrowDate.isNotEmpty)
                              '借阅: ${record.borrowDate}',
                            if (record.dueDate.isNotEmpty)
                              '应还: ${record.dueDate}',
                          ].join('   '),
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white54 : Colors.grey[600],
                          ),
                        ),
                      if (record.renewDate.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          '续借日期: ${record.renewDate}',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white54 : Colors.grey[600],
                          ),
                        ),
                      ],
                      if (record.renewMsg.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          record.renewMsg,
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.error,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (record.canRenew) ...[
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed:
                        isRenewing ? null : () => _renew(recordIndex, record),
                    style: FilledButton.styleFrom(
                      backgroundColor: _accentColor,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: isRenewing
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('续借'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTag(
    String text, {
    required Color bgColor,
    required Color? textColor,
    bool bold = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          color: textColor,
        ),
      ),
    );
  }
}
