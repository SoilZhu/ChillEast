import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';
import '../controllers/home_split_navigation.dart';
import '../models/home_feed_models.dart';
import '../providers/home_hooks.dart';
import 'home_section_card.dart';

/// Displays up to 3 ongoing repair work orders on the home feed.
class HomeRepairSection extends ConsumerWidget {
  final HomeNavigateCallback onNavigate;

  const HomeRepairSection({
    super.key,
    required this.onNavigate,
  });

  /// Returns true when there is at least one ongoing repair work order.
  static bool hasContent(WidgetRef ref) {
    final list = ref.watch(homeRepairsProvider).valueOrNull ?? [];
    return list.isNotEmpty;
  }

  String _repairDateLabel(HomeRepairItem order) {
    final createdAt = order.createdAt;
    if (createdAt == null) return order.submitTime;
    final m = createdAt.month.toString().padLeft(2, '0');
    final d = createdAt.day.toString().padLeft(2, '0');
    return '${createdAt.year}/$m/$d';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cachedAsync = ref.watch(homeRepairsProvider);
    final ongoing = cachedAsync.valueOrNull ?? [];
    if (ongoing.isEmpty) return const SizedBox.shrink();

    final display = ongoing.take(3).toList();

    return HomeMergedSection(
      title: context.l10n.repairWorkOrders,
      icon: Icons.handyman_outlined,
      iconColor: context.appColors.textMuted,
      onMore: () {
        onNavigate('/repairs', id: 'repairs');
      },
      items: display
          .map((order) => HomeSectionItem(
                onTap: () => _openRepairDetail(context, ref, order),
                child: HomeSectionRow(
                  title: order.title.isEmpty
                      ? context.l10n.repairsUnnamedOrder
                      : order.title,
                  time: _repairDateLabel(order),
                  status: order.statusName,
                ),
              ))
          .toList(),
    );
  }

  Future<void> _openRepairDetail(
    BuildContext context,
    WidgetRef ref,
    HomeRepairItem order,
  ) async {
    if (canHomeSplitScreen(context)) {
      onNavigate(
        '/repair_detail',
        extra: order.rawPayload,
        id: 'repair_${order.id}',
      );
      return;
    }
    await context.push('/repair_detail', extra: order.rawPayload);
    if (context.mounted) {
      ref.read(homeRefreshDetailCachesProvider)?.call();
    }
  }
}
