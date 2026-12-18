import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/campus_notice_models.dart';
import '../providers/campus_notice_provider.dart';
import 'campus_notice_detail_screen.dart';

/// 全校公告与学术活动列表页（单栏卡片式，风格对齐阳光服务）。
class CampusNoticeScreen extends ConsumerStatefulWidget {
  const CampusNoticeScreen({super.key});

  @override
  ConsumerState<CampusNoticeScreen> createState() => _CampusNoticeScreenState();
}

class _CampusNoticeScreenState extends ConsumerState<CampusNoticeScreen> {
  static const Color _accentColor = Color(0xFF09C489);

  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  bool _showSearch = false;

  @override
  void initState() {
    super.initState();
    final initialQuery = ref.read(campusNoticeProvider).searchQuery;
    _searchController.text = initialQuery;
    _showSearch = initialQuery.isNotEmpty;
    _scrollController.addListener(_onScroll);
    Future.microtask(() {
      if (!mounted) return;
      ref.read(campusNoticeProvider.notifier).initIfNeeded();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      ref.read(campusNoticeProvider.notifier).loadMore();
    }
  }

  void _toggleSearch() {
    setState(() {
      _showSearch = !_showSearch;
      if (!_showSearch) {
        _searchController.clear();
        ref.read(campusNoticeProvider.notifier).setSearchQuery('');
      }
    });
  }

  Future<void> _showSourcePicker(CampusNoticeState state) async {
    final sources = state.groupSources;
    if (sources.isEmpty) return;
    final picked = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _SourcePickerSheet(
        sources: sources,
        selectedSlug: state.selectedSlug,
      ),
    );
    if (!mounted || picked == null) return;
    final nextSlug = picked.isEmpty ? null : picked;
    await ref.read(campusNoticeProvider.notifier).setSelectedSlug(nextSlug);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final state = ref.watch(campusNoticeProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('公告与活动'),
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: theme.scaffoldBackgroundColor,
        foregroundColor: isDark ? Colors.white : Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: '搜索',
            onPressed: _toggleSearch,
            icon: Icon(_showSearch ? Icons.close : Icons.search),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_showSearch)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (v) =>
                    ref.read(campusNoticeProvider.notifier).setSearchQuery(v),
                decoration: InputDecoration(
                  hintText: '搜索公告标题或发布单位',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: state.searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            ref
                                .read(campusNoticeProvider.notifier)
                                .setSearchQuery('');
                          },
                        )
                      : null,
                  isDense: true,
                  filled: true,
                  fillColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: BorderSide(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : const Color(0xFFE0E0E0),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: BorderSide(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : const Color(0xFFE0E0E0),
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              color: _accentColor,
              onRefresh: () =>
                  ref.read(campusNoticeProvider.notifier).refresh(),
              child: ListView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, _showSearch ? 4 : 12, 16, 40),
                children: [
                  _buildTabBar(state.group, isDark),
                  const SizedBox(height: 12),
                  _buildSourceFilterRow(state, isDark),
                  const SizedBox(height: 12),
                  if (state.isLoading && state.items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 64),
                      child: Center(
                        child: CircularProgressIndicator(color: _accentColor),
                      ),
                    )
                  else if (state.errorMessage != null && state.items.isEmpty)
                    _buildErrorCard(state.errorMessage!, isDark)
                  else if (state.visibleItems.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: Text(
                          state.searchQuery.isNotEmpty ? '没有匹配的公告' : '暂无公告',
                          style: TextStyle(
                            fontSize: 14,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  else ...[
                    ...state.visibleItems.map(
                      (item) => _NoticeCard(
                        item: item,
                        isDark: isDark,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  CampusNoticeDetailScreen(item: item),
                            ),
                          );
                        },
                      ),
                    ),
                    if (state.isLoadingMore)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _accentColor,
                          ),
                        ),
                      )
                    else if (!state.hasMore)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Center(
                          child: Text(
                            '没有更多公告了',
                            style: TextStyle(
                              fontSize: 13,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(CampusNoticeGroup activeGroup, bool isDark) {
    return Row(
      children: CampusNoticeGroup.values.map((g) {
        final selected = g == activeGroup;
        final isFirst = g == CampusNoticeGroup.notify;
        return Padding(
          padding: EdgeInsets.only(right: isFirst ? 8 : 0),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => ref.read(campusNoticeProvider.notifier).setGroup(g),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: selected
                      ? _accentColor.withValues(alpha: 0.12)
                      : (isDark ? const Color(0xFF1E1E1E) : Colors.white),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: selected
                        ? _accentColor
                        : (isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : const Color(0xFFE0E0E0)),
                    width: 1,
                  ),
                ),
                child: Text(
                  g.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        selected ? FontWeight.w600 : FontWeight.normal,
                    color: selected
                        ? _accentColor
                        : (isDark ? Colors.white70 : Colors.black87),
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSourceFilterRow(CampusNoticeState state, bool isDark) {
    final selectedName = state.selectedSlug == null
        ? null
        : state.groupSources
            .where((s) => s.slug == state.selectedSlug)
            .map((s) => s.name)
            .firstOrNull;

    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => _showSourcePicker(state),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selectedName != null
                ? _accentColor.withValues(alpha: 0.12)
                : (isDark ? const Color(0xFF1E1E1E) : Colors.white),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: selectedName != null
                  ? _accentColor
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : const Color(0xFFE0E0E0)),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                selectedName ?? '全部学院/部门',
                style: TextStyle(
                  fontSize: 13,
                  color: selectedName != null
                      ? _accentColor
                      : (isDark ? Colors.white70 : Colors.black87),
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.arrow_drop_down,
                size: 18,
                color: selectedName != null
                    ? _accentColor
                    : (isDark ? Colors.white60 : Colors.black54),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorCard(String error, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
        children: [
          Text(error, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => ref.read(campusNoticeProvider.notifier).refresh(),
            child: const Text('重试'),
          ),
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  final CampusNoticeItem item;
  final bool isDark;
  final VoidCallback onTap;

  const _NoticeCard({
    required this.item,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF222222),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 13,
                      color: isDark ? Colors.white24 : Colors.grey[400],
                    ),
                  ],
                ),
                if (item.siteName.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    item.siteName,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    if (item.date.isNotEmpty)
                      Text(
                        item.date,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white38 : Colors.grey[600],
                        ),
                      ),
                    if (item.attachment)
                      const Text(
                        '附件',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF09C489),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SourcePickerSheet extends StatefulWidget {
  final List<CampusNoticeSource> sources;
  final String? selectedSlug;

  const _SourcePickerSheet({
    required this.sources,
    required this.selectedSlug,
  });

  @override
  State<_SourcePickerSheet> createState() => _SourcePickerSheetState();
}

class _SourcePickerSheetState extends State<_SourcePickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.sources.where((s) {
      if (_query.trim().isEmpty) return true;
      final q = _query.trim().toLowerCase();
      return s.name.toLowerCase().contains(q) ||
          s.slug.toLowerCase().contains(q);
    }).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      maxChildSize: 0.9,
      minChildSize: 0.45,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: '搜索学院或部门',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: scrollController,
                itemCount: filtered.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return ListTile(
                      title: const Text('全部'),
                      trailing: widget.selectedSlug == null
                          ? const Icon(Icons.check, color: Color(0xFF09C489))
                          : null,
                      onTap: () => Navigator.of(context).pop(''),
                    );
                  }
                  final source = filtered[index - 1];
                  final selected = source.slug == widget.selectedSlug;
                  return ListTile(
                    title: Text(source.name),
                    trailing: selected
                        ? const Icon(Icons.check, color: Color(0xFF09C489))
                        : null,
                    onTap: () => Navigator.of(context).pop(source.slug),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
