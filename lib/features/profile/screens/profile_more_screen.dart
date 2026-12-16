import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/platform/pwa_install_helper.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../../core/widgets/app_state_views.dart';

/// More options screen containing secondary profile entries without header or logout.
class ProfileMoreScreen extends StatelessWidget {
  const ProfileMoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return AppPageScaffold(
      title: l10n.more,
      body: ListView(
        children: [
          _buildListTile(
            context,
            icon: Icons.settings_outlined,
            title: l10n.settings,
            onTap: () => context.push('/settings'),
          ),
          _buildListTile(
            context,
            icon: Icons.help_outline_rounded,
            title: l10n.helpFeedback,
            onTap: () => context.push('/help_feedback'),
          ),
          _buildListTile(
            context,
            icon: Icons.rocket_launch_outlined,
            title: l10n.startGuide,
            onTap: () => context.push('/cloud_sync_prompt'),
          ),
          if (kIsWeb)
            _buildListTile(
              context,
              icon: Icons.install_mobile_outlined,
              title: '安装应用',
              onTap: () => triggerPwaInstallWithFeedback(context),
            ),
          _buildListTile(
            context,
            icon: Icons.info_outline_rounded,
            title: l10n.about,
            onTap: () => context.push('/about'),
          ),
        ],
      ),
    );
  }

  Widget _buildListTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        child: Row(
          children: [
            Icon(icon, size: 24, color: colors.textMuted),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Text(
                title,
                style: textTheme.bodyLarge,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
