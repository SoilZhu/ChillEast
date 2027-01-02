import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/l10n_extension.dart';
import '../../../core/widgets/brand_switch.dart';
import '../providers/appearance_provider.dart';

/// Toggle row for showing/hiding text labels on Android quick home widgets.
class WidgetShowLabelsTile extends ConsumerWidget {
  const WidgetShowLabelsTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showLabels = ref.watch(
      appearanceProvider.select((s) => s.showQuickWidgetLabels),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 20, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              context.l10n.widgetShowLabels,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          BrandSwitch(
            value: showLabels,
            onChanged: (value) {
              ref
                  .read(appearanceProvider.notifier)
                  .updateShowQuickWidgetLabels(value);
            },
          ),
        ],
      ),
    );
  }
}
