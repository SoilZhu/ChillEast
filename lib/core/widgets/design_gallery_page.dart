import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'app_state_views.dart';
import 'brand_switch.dart';

/// Design system anchor page showcasing shared tokens and standard widgets.
class DesignGalleryPage extends StatefulWidget {
  const DesignGalleryPage({super.key});

  @override
  State<DesignGalleryPage> createState() => _DesignGalleryPageState();
}

class _DesignGalleryPageState extends State<DesignGalleryPage> {
  bool _switchValue = true;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return AppPageScaffold(
      title: 'Design Gallery',
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          const AppSectionHeader(title: 'Semantic Colors & Cards'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    _ColorChip(label: 'Brand', color: colors.brandPrimary),
                    _ColorChip(label: 'Success', color: colors.success),
                    _ColorChip(label: 'Warning', color: colors.warning),
                    _ColorChip(label: 'Danger', color: colors.danger),
                    _ColorChip(label: 'Info', color: colors.info),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    const Expanded(child: Text('BrandSwitch')),
                    Semantics(
                      label: 'Mock toggle switch',
                      child: BrandSwitch(
                        value: _switchValue,
                        onChanged: (v) => setState(() => _switchValue = v),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const AppSectionHeader(title: 'State Views'),
          const AppCard(
            child: AppEmptyState(
              title: 'No items yet',
              subtitle: 'Mock empty state preview',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: AppErrorState(
              message: 'Mock error state preview',
              onRetry: () {},
            ),
          ),
        ],
      ),
    );
  }
}

class _ColorChip extends StatelessWidget {
  final String label;
  final Color color;

  const _ColorChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadius.button,
        border: Border.all(color: color),
      ),
      child: Text(label, style: TextStyle(color: color)),
    );
  }
}
