import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/l10n_extension.dart';
import '../providers/library_provider.dart';
import '../widgets/library_home_cards.dart';

/// 图书馆座位预约历史分页列表页。
class LibraryReserveHistoryScreen extends ConsumerStatefulWidget {
  const LibraryReserveHistoryScreen({super.key});

  @override
  ConsumerState<LibraryReserveHistoryScreen> createState() =>
      _LibraryReserveHistoryScreenState();
}

class _LibraryReserveHistoryScreenState
    extends ConsumerState<LibraryReserveHistoryScreen> {
  static const int _pageSize = 20;

  final List<LibraryReserveModel> _records = [];
  int? _nextIndexId;
  bool _hasNextPage = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  String _formatError(Object err) {
    final raw = err.toString();
    if (raw.contains('统一认证已过期') ||
        raw.contains('登录会话已过期') ||
        raw.contains('登录已失效')) {
      return context.l10n.ssoExpiredRelogin;
    }
    return raw
        .replaceAll('Exception:', '')
        .replaceAll(RegExp(r'\s*\(code:.*\)$'), '')
        .trim();
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
      });
    } else {
      if (_loadingMore || !_hasNextPage || _nextIndexId == null) return;
      setState(() {
        _loadingMore = true;
        _error = null;
      });
    }

    final indexId = reset ? 0 : (_nextIndexId ?? 0);
    try {
      final service = ref.read(libraryServiceProvider);
      final page = await service.fetchReserveHistoryPage(
        indexId: indexId,
        pageSize: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        if (reset) {
          _records
            ..clear()
            ..addAll(page.records);
        } else {
          final existingIds = _records.map((e) => e.id).toSet();
          for (final item in page.records) {
            if (existingIds.add(item.id)) {
              _records.add(item);
            }
          }
        }
        _hasNextPage = page.hasNextPage;
        _nextIndexId = page.nextIndexId;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = _formatError(e));
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(context.l10n.seatReserveHistory),
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: theme.scaffoldBackgroundColor,
        foregroundColor: isDark ? Colors.white : Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: context.l10n.refresh,
            onPressed: _loading ? null : () => _load(reset: true),
          ),
        ],
      ),
      body: _loading && _records.isEmpty
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF09C489)),
            )
          : RefreshIndicator(
              color: const Color(0xFF09C489),
              onRefresh: () => _load(reset: true),
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (_hasNextPage &&
                      !_loadingMore &&
                      !_loading &&
                      notification.metrics.pixels >=
                          notification.metrics.maxScrollExtent - 200) {
                    _load(reset: false);
                  }
                  return false;
                },
                child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  if (_loading) const LinearProgressIndicator(),
                  if (_error != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : const Color(0xFFE0E0E0),
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(_error!),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => _load(reset: true),
                            child: Text(context.l10n.retry),
                          ),
                        ],
                      ),
                    ),
                  if (_records.isEmpty && _error == null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: Text(
                          context.l10n.noReservationRecords,
                          style: TextStyle(
                            fontSize: 14,
                            color: isDark ? Colors.white38 : Colors.grey,
                          ),
                        ),
                      ),
                    ),
                  ..._records.map(
                    (item) => LibraryHistoryReservationItem(
                      item: item,
                      showReserveButton: false,
                      isProcessing: false,
                      onQuickReserve: () {},
                    ),
                  ),
                  if (_records.isNotEmpty) _buildFooter(isDark),
                ],
              ),
              ),
            ),
    );
  }

  Widget _buildFooter(bool isDark) {
    if (_loadingMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFF09C489),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                context.l10n.loadingMore,
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white54 : Colors.black54,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (!_hasNextPage) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: Text(
            context.l10n.noMoreData,
            style: TextStyle(
              fontSize: 12,
              color: isDark ? Colors.white38 : Colors.grey,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF09C489),
          side: const BorderSide(color: Color(0xFF09C489)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
        onPressed: () => _load(reset: false),
        child: Text(context.l10n.loadMore),
      ),
    );
  }
}
