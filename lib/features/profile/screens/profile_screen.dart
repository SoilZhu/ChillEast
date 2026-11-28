import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/services/avatar_service.dart';
import '../../../core/widgets/avatar_initial.dart';
import '../../../core/platform/platform_support.dart';
import '../../../core/utils/route_utils.dart';
import '../../auth/screens/login_screen.dart';
import 'settings_screen.dart';
import 'about_screen.dart';
import 'help_feedback_screen.dart';
import '../../cloudisk/screens/cloud_sync_prompt_screen.dart';
import '../../../core/utils/l10n_extension.dart';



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
              onTap: () {
                Navigator.push(
                  context,
                  createSlideHorizontalRoute(const SettingsScreen()),
                );
              },
            ),
            _buildListTile(
              context,
              icon: Icons.help_outline_rounded,
              title: context.l10n.helpFeedback,
              onTap: () {
                Navigator.push(
                  context,
                  createSlideHorizontalRoute(const HelpFeedbackScreen()),
                );
              },
            ),
            _buildListTile(
              context,
              icon: Icons.rocket_launch_outlined,
              title: context.l10n.startGuide,
              onTap: () {
                Navigator.push(
                  context,
                  CloudSyncPromptScreen.route(),
                );
              },
            ),
            _buildListTile(
              context,
              icon: Icons.info_outline_rounded,
              title: context.l10n.about,
              onTap: () {
                Navigator.push(
                  context,
                  createSlideHorizontalRoute(const AboutScreen()),
                );
              },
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
    final isAuthenticating = authState.status == AuthStatus.authenticating;
    
    ImageProvider? avatarImage;
    if (!isUnauthenticated && authState.avatarUrl != null) {
      if (authState.avatarUrl!.startsWith('http')) {
        avatarImage = NetworkImage(authState.avatarUrl!);
      } else {
        final file = File(authState.avatarUrl!);
        if (file.existsSync()) {
          avatarImage = FileImage(file);
        }
      }
    }

    final initial = avatarInitial(authState.realName);

    return InkWell(
      onTap: isUnauthenticated ? () => _showLoginDialog(context) : null,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        width: double.infinity,
        child: Row(
          children: [
            // 头像（登录后可点击更换，仅保存在本机）
            GestureDetector(
              onTap: isUnauthenticated
                  ? null
                  : () => _showAvatarSheet(context, ref, authState),
              // 桌面端习惯：右键/长按头像也能打开更换菜单
              onSecondaryTap: isUnauthenticated
                  ? null
                  : () => _showAvatarSheet(context, ref, authState),
              onLongPress: isUnauthenticated
                  ? null
                  : () => _showAvatarSheet(context, ref, authState),
              child: MouseRegion(
                cursor: isUnauthenticated
                    ? SystemMouseCursors.basic
                    : SystemMouseCursors.click,
                child: Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: avatarImage == null && initial != null
                        ? avatarGreen
                        : const Color(0xFFF5F5F5),
                    backgroundImage: avatarImage,
                    child: avatarImage == null
                        ? (initial != null
                            ? Text(
                                initial,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                ),
                              )
                            : const Icon(
                                Icons.person_rounded,
                                size: 36,
                                color: Color(0xFFBDBDBD),
                              ))
                        : null,
                  ),
                  if (!isUnauthenticated)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: const Color(0xFF09C489),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Theme.of(context).scaffoldBackgroundColor,
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          Icons.edit_rounded,
                          size: 12,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
                ),
              ),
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

  Future<void> _showAvatarSheet(
    BuildContext context,
    WidgetRef ref,
    AuthState authState,
  ) async {
    final uid = authState.uid;
    if (uid == null || uid.isEmpty) return;

    final hasCustom = await AvatarService().customPathFor(uid) != null;
    if (!context.mounted) return;

    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('从相册选择'),
              onTap: () => Navigator.pop(sheetContext, 'gallery'),
            ),
            if (PlatformSupport.isMobile)
              ListTile(
                leading: const Icon(Icons.photo_camera_rounded),
                title: const Text('拍照'),
                onTap: () => Navigator.pop(sheetContext, 'camera'),
              ),
            if (hasCustom)
              ListTile(
                leading: const Icon(Icons.restart_alt_rounded),
                title: const Text('恢复系统头像'),
                onTap: () => Navigator.pop(sheetContext, 'reset'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == null) return;

    try {
      if (choice == 'reset') {
        await AvatarService().removeCustomAvatar(uid);
        await ref.read(authStateProvider.notifier).reloadAvatar();
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('已恢复系统头像'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      final source =
          choice == 'camera' ? ImageSource.camera : ImageSource.gallery;
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 90,
      );
      if (picked == null) return;

      await AvatarService().saveCustomAvatar(
        uid: uid,
        sourcePath: picked.path,
      );
      await ref.read(authStateProvider.notifier).reloadAvatar();

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('头像已更新，仅保存在本机'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('头像更新失败：$e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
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

  void _showLoginDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const LoginScreen(),
    );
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
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF5F6368),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            ),
            child: Text(context.l10n.cancel, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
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
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }
}

