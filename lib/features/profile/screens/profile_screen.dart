import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../../../core/platform/local_file_image.dart';
import '../../../core/platform/pwa_install_helper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/utils/l10n_extension.dart';
import '../providers/profile_hooks.dart';



class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final isLoggedIn = authState.status == AuthStatus.authenticated;
    final isAuthenticating = authState.status == AuthStatus.authenticating;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        title: null,
        iconTheme: IconThemeData(
          color: Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black87
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // 用户信息区域
            _buildUserInfo(context, ref, authState),
            
            const SizedBox(height: 20),
            
            // 设置项列表
            _buildListTile(
              context,
              icon: Icons.settings_outlined,
              title: context.l10n.settings,
              onTap: () => context.push('/settings'),
            ),
            _buildListTile(
              context,
              icon: Icons.help_outline_rounded,
              title: context.l10n.helpFeedback,
              onTap: () => context.push('/help_feedback'),
            ),
            _buildListTile(
              context,
              icon: Icons.rocket_launch_outlined,
              title: context.l10n.startGuide,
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
              title: context.l10n.about,
              onTap: () => context.push('/about'),
            ),
            
            // 退出登录按钮 (作为列表项)
            if (isLoggedIn || isAuthenticating)
              _buildListTile(
                context,
                icon: Icons.logout_rounded,
                title: context.l10n.logout,
                titleColor: isAuthenticating 
                    ? (Theme.of(context).brightness == Brightness.dark ? Colors.white38 : Colors.grey) 
                    : Colors.redAccent,
                iconColor: isAuthenticating 
                    ? (Theme.of(context).brightness == Brightness.dark ? Colors.white38 : Colors.grey) 
                    : Colors.redAccent,
                onTap: isAuthenticating 
                    ? () {} 
                    : () => _handleLogout(context, ref),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserInfo(
    BuildContext context,
    WidgetRef ref,
    AuthState authState,
  ) {
    final isUnauthenticated = authState.status == AuthStatus.unauthenticated;
    
    ImageProvider? avatarImage;
    if (!isUnauthenticated && authState.avatarUrl != null) {
      if (authState.avatarUrl!.startsWith('http') ||
          authState.avatarUrl!.startsWith('data:')) {
        avatarImage = NetworkImage(authState.avatarUrl!);
      } else {
        avatarImage = localFileImageProvider(authState.avatarUrl!);
      }
    }

    return InkWell(
      onTap: isUnauthenticated ? () => _showLoginDialog(context, ref) : null,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        width: double.infinity,
        child: Row(
          children: [
            // 头像
            CircleAvatar(
              radius: 36,
              backgroundColor: const Color(0xFFF5F5F5),
              backgroundImage: avatarImage,
              child: avatarImage == null ? const Icon(
                Icons.person_rounded,
                size: 36,
                color: Color(0xFFBDBDBD),
              ) : null,
            ),
            const SizedBox(width: 20),
            // 姓名与学号
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    !isUnauthenticated ? (authState.realName ?? context.l10n.defaultStudentName) : context.l10n.notLoggedIn,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).brightness == Brightness.dark ? Colors.white : const Color(0xFF202124),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    !isUnauthenticated ? (authState.username ?? '') : context.l10n.clickToLogin,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
            if (isUnauthenticated)
              const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.grey),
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
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Icon(icon, size: 24, color: iconColor ?? const Color(0xFF5F6368)),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                  color: titleColor ?? (Theme.of(context).brightness == Brightness.dark ? Colors.white : const Color(0xFF202124)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)), // MD2 风格圆角
        title: Text(
          context.l10n.logoutConfirmTitle,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        content: Text(
          context.l10n.logoutConfirmContent,
          style: const TextStyle(fontSize: 15, color: Color(0xFF5F6368), height: 1.5),
        ),
        actionsPadding: const EdgeInsets.only(right: 12, bottom: 12),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF5F6368),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            ),
            child: Text(context.l10n.cancel, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          TextButton(
            onPressed: () => context.pop(true),
            style: TextButton.styleFrom(
              foregroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            ),
            child: Text(context.l10n.confirm, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(authStateProvider.notifier).logout();
      if (context.mounted) {
        context.go('/home');
      }
    }
  }
}

