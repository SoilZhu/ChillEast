import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/campus_notice_models.dart';
import '../services/campus_notice_service.dart';

class CampusNoticeState {
  final CampusNoticeGroup group;
  final String? selectedSlug;
  final String searchQuery;
  final List<CampusNoticeItem> items;
  final List<CampusNoticeSource> sources;
  final int page;
  final int totalPages;
  final int total;
  final String? updatedAt;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;

  const CampusNoticeState({
    this.group = CampusNoticeGroup.notify,
    this.selectedSlug,
    this.searchQuery = '',
    this.items = const [],
    this.sources = const [],
    this.page = 1,
    this.totalPages = 1,
    this.total = 0,
    this.updatedAt,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
  });

  bool get hasMore => page < totalPages;

  List<CampusNoticeSource> get groupSources =>
      sources.where((s) => s.group == group).toList();

  List<CampusNoticeItem> get visibleItems {
    final q = searchQuery.trim().toLowerCase();
    if (q.isEmpty) return items;
    return items.where((item) {
      return item.title.toLowerCase().contains(q) ||
          item.siteName.toLowerCase().contains(q);
    }).toList();
  }

  CampusNoticeState copyWith({
    CampusNoticeGroup? group,
    String? Function()? selectedSlug,
    String? searchQuery,
    List<CampusNoticeItem>? items,
    List<CampusNoticeSource>? sources,
    int? page,
    int? totalPages,
    int? total,
    String? Function()? updatedAt,
    bool? isLoading,
    bool? isLoadingMore,
    String? Function()? errorMessage,
  }) {
    return CampusNoticeState(
      group: group ?? this.group,
      selectedSlug: selectedSlug != null ? selectedSlug() : this.selectedSlug,
      searchQuery: searchQuery ?? this.searchQuery,
      items: items ?? this.items,
      sources: sources ?? this.sources,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      total: total ?? this.total,
      updatedAt: updatedAt != null ? updatedAt() : this.updatedAt,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
    );
  }
}

final campusNoticeProvider =
    StateNotifierProvider<CampusNoticeNotifier, CampusNoticeState>((ref) {
  return CampusNoticeNotifier(ref.watch(campusNoticeServiceProvider));
});

class CampusNoticeNotifier extends StateNotifier<CampusNoticeState> {
  final CampusNoticeService _service;

  CampusNoticeNotifier(this._service) : super(const CampusNoticeState());

  Future<void> initIfNeeded() async {
    if (state.items.isNotEmpty || state.isLoading) return;
    await refresh();
  }

  Future<void> refresh() async {
    state = state.copyWith(
      isLoading: true,
      errorMessage: () => null,
    );
    try {
      final sourcesFuture = state.sources.isEmpty
          ? _service.fetchSources().catchError((_) => <CampusNoticeSource>[])
          : Future.value(state.sources);
      final feedFuture = _service.fetchFeed(
        group: state.group,
        slug: state.selectedSlug,
        page: 1,
      );
      final sources = await sourcesFuture;
      final feed = await feedFuture;
      if (!mounted) return;
      state = state.copyWith(
        sources: sources,
        items: feed.items,
        page: feed.page,
        totalPages: feed.totalPages,
        total: feed.total,
        updatedAt: () => feed.updatedAt,
        isLoading: false,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: () => e.toString(),
      );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    final nextPage = state.page + 1;
    state = state.copyWith(isLoadingMore: true);
    try {
      final feed = await _service.fetchFeed(
        group: state.group,
        slug: state.selectedSlug,
        page: nextPage,
      );
      if (!mounted) return;
      final seen = state.items.map((e) => e.id).toSet();
      final merged = [
        ...state.items,
        ...feed.items.where((e) => !seen.contains(e.id)),
      ];
      state = state.copyWith(
        items: merged,
        page: feed.page,
        totalPages: feed.totalPages,
        total: feed.total,
        isLoadingMore: false,
      );
    } catch (_) {
      if (!mounted) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<void> setGroup(CampusNoticeGroup group) async {
    if (state.group == group) return;
    state = state.copyWith(
      group: group,
      selectedSlug: () => null,
      items: const [],
      page: 1,
      totalPages: 1,
    );
    await refresh();
  }

  Future<void> setSelectedSlug(String? slug) async {
    if (state.selectedSlug == slug) return;
    state = state.copyWith(
      selectedSlug: () => slug,
      items: const [],
      page: 1,
      totalPages: 1,
    );
    await refresh();
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }
}
