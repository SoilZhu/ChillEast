import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';
import '../controllers/home_split_navigation.dart';
import '../models/home_feed_models.dart';
import '../providers/home_hooks.dart';
import 'home_section_card.dart';

/// Displays up to 3 ongoing ehall service orders on the home feed.
class HomeEhallOrderSection extends ConsumerWidget {
  final HomeNavigateCallback onNavigate;

  const HomeEhallOrderSection({
    super.key,
    required this.onNavigate,
  });

  /// Returns true when there is at least one ongoing ehall service order.
  static bool hasContent(WidgetRef ref) {
    final list = ref.watch(homeEhallOrdersProvider).valueOrNull ?? [];
    return list.isNotEmpty;
  }

  String _orderDateLabel(HomeEhallOrderItem order) {
    final createdAt = order.createdAt;
    if (createdAt == null) return order.submitTime;
    final m = createdAt.month.toString().padLeft(2, '0');
    final d = createdAt.day.toString().padLeft(2, '0');
    return '${createdAt.year}/$m/$d';
  }

  String _orderMetaLabel(HomeEhallOrderItem order) {
    final date = _orderDateLabel(order);
    if (date.isNotEmpty && order.statusName.isNotEmpty) {
      return '$date · ${order.statusName}';
    }
    return date.isNotEmpty ? date : order.statusName;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cachedAsync = ref.watch(homeEhallOrdersProvider);
    final ongoing = cachedAsync.valueOrNull ?? [];
    if (ongoing.isEmpty) return const SizedBox.shrink();

    final display = ongoing.take(3).toList();

    return HomeMergedSection(
      title: context.l10n.ehallWorkOrders,
      onMore: () {
        onNavigate('/ehall_orders', id: 'ehall_orders');
      },
      items: display
          .map((order) => HomeSectionItem(
                onTap: () => _openOrderDetail(context, ref, order),
                child: HomeSectionRow(
                  icon: Icons.description_outlined,
                  iconColor: AppPalette.neutralSlate,
                  title: order.title.isEmpty
                      ? context.l10n.repairsUnnamedOrder
                      : order.title,
                  time: _orderMetaLabel(order),
                ),
              ))
          .toList(),
    );
  }

  Future<void> _openOrderDetail(
    BuildContext context,
    WidgetRef ref,
    HomeEhallOrderItem order,
  ) async {
    if (canHomeSplitScreen(context)) {
      onNavigate(
        '/ehall_order_detail',
        extra: order.rawPayload,
        id: 'ehall_order_${order.id}',
      );
      return;
    }
    await context.push('/ehall_order_detail', extra: order.rawPayload);
    if (context.mounted) {
      ref.read(homeRefreshDetailCachesProvider)?.call();
    }
  }
}
