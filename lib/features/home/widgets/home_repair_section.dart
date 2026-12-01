import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/router/app_navigator.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../repairs/models/repair_models.dart';
import '../../repairs/providers/repair_cache_provider.dart';
import '../../repairs/screens/repair_detail_screen.dart';
import '../../repairs/screens/repair_screen.dart';
import '../controllers/home_split_navigation.dart';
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
    final list = ref.watch(repairCacheProvider).valueOrNull ?? [];
    return list.isNotEmpty;
  }

  String _repairDateLabel(RepairOrder order) {
    final createdAt = order.createdAt;
    if (createdAt == null) return '';
    final m = createdAt.month.toString().padLeft(2, '0');
    final d = createdAt.day.toString().padLeft(2, '0');
    return '${createdAt.year}/$m/$d';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cachedAsync = ref.watch(repairCacheProvider);
    final ongoing = cachedAsync.valueOrNull ?? [];
    if (ongoing.isEmpty) return const SizedBox.shrink();

    final display = ongoing.take(3).toList();

    return HomeMergedSection(
      title: context.l10n.repairWorkOrders,
      onMore: () {
        onNavigate(const RepairScreen(), id: 'repairs');
      },
      items: display
          .map((order) => HomeSectionItem(
                onTap: () => _openRepairDetail(context, ref, order),
                child: HomeSectionRow(
                  icon: Icons.handyman_outlined,
                  iconColor: Colors.blueGrey,
                  title: order.title.isEmpty
                      ? context.l10n.repairsUnnamedOrder
                      : order.title,
                  time: _repairDateLabel(order),
                  status: order.status,
                ),
              ))
          .toList(),
    );
  }

  Future<void> _openRepairDetail(
    BuildContext context,
    WidgetRef ref,
    RepairOrder order,
  ) async {
    if (canHomeSplitScreen(context)) {
      onNavigate(
        RepairDetailScreen(order: order),
        id: 'repair_${order.id}',
      );
      return;
    }
    await AppNavigator.push(
      context,
      '/repair_detail',
      extra: order,
      fallbackBuilder: (_) => RepairDetailScreen(order: order),
    );
    if (context.mounted) {
      ref.read(repairCacheProvider.notifier).refresh();
    }
  }
}
