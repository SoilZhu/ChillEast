import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/platform/pwa_install_helper.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';
import '../providers/personal_info_provider.dart';
import '../providers/profile_hooks.dart';
import '../widgets/profile_user_header.dart';

/// Profile hub screen showing the user summary entry, secondary menu items, and logout.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  StudentProfile? _studentProfile;
  bool _loadedForCurrentSession = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final authState = ref.read(authStateProvider);
      if (authState.status == AuthStatus.authenticated) {
        _loadedForCurrentSession = true;
        _loadCachedProfile();
      }
    });
  }

  Future<void> _loadCachedProfile() async {
    final cached = await ref.read(studentProfileCachedReaderProvider)();
    final currentUsername = ref.read(authStateProvider).username;
    final matchesUser = currentUsername == null ||
        currentUsername.isEmpty ||
        cached?.studentId == currentUsername;
    if (!mounted) return;
    setState(() {
      _studentProfile = matchesUser ? cached : null;
    });
  }

  void _showLoginDialog(BuildContext context, WidgetRef ref) {
    final sheetBuilder = ref.read(profileLoginSheetBuilderProvider);
    if (sheetBuilder != null) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: sheetBuilder,
      );
      return;
    }
    context.push('/login');
  }

  Future<void> _handleLogout(BuildContext context, WidgetRef ref) async {
    final colors = context.appColors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.card),
        title: Text(
          context.l10n.logoutConfirmTitle,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        content: Text(
          context.l10n.logoutConfirmContent,
          style: TextStyle(
            fontSize: 15,
            color: colors.textMuted,
            height: 1.5,
          ),
        ),
        actionsPadding: const EdgeInsets.only(right: 12, bottom: 12),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            style: TextButton.styleFrom(
              foregroundColor: colors.textMuted,
              shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
            ),
            child: Text(
              context.l10n.cancel,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          TextButton(
            onPressed: () => context.pop(true),
            style: TextButton.styleFrom(
              foregroundColor: colors.danger,
              shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
            ),
            child: Text(
              context.l10n.confirm,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(studentProfileCacheClearerProvider)();
      await ref.read(authStateProvider.notifier).logout();
      if (context.mounted) {
        context.go('/home');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final isLoggedIn = authState.status == AuthStatus.authenticated;
    final isAuthenticating = authState.status == AuthStatus.authenticating;
    final isUnauthenticated = authState.status == AuthStatus.unauthenticated;
    final colors = context.appColors;
    final l10n = context.l10n;

    if (isLoggedIn && !_loadedForCurrentSession) {
      _loadedForCurrentSession = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadCachedProfile();
      });
    } else if (!isLoggedIn && _loadedForCurrentSession) {
      _loadedForCurrentSession = false;
      _studentProfile = null;
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        surfaceTintColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        title: null,
      ),
      body: SafeArea(
        child: ListView(
          children: [
            ProfileUserHeader(
              authState: authState,
              studentProfile: _studentProfile,
              showChevron: true,
              onTap: isUnauthenticated
                  ? () => _showLoginDialog(context, ref)
                  : () => context.push('/profile_info'),
            ),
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
            if (isLoggedIn || isAuthenticating)
              _buildListTile(
                context,
                icon: Icons.logout_rounded,
                title: l10n.logout,
                titleColor:
                    isAuthenticating ? colors.textMuted : colors.danger,
                iconColor:
                    isAuthenticating ? colors.textMuted : colors.danger,
                onTap: isAuthenticating
                    ? () {}
                    : () => _handleLogout(context, ref),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildListTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    Color? titleColor,
    Color? iconColor,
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
            Icon(icon, size: 24, color: iconColor ?? colors.textMuted),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Text(
                title,
                style: textTheme.bodyLarge?.copyWith(color: titleColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
