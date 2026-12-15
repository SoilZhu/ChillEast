import '../../../core/platform/local_file_image.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/avatar_service.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/widgets/avatar_initial.dart';
import '../../../core/utils/l10n_extension.dart';

/// Mobile global top bar showing hitokoto on the home tab, AI entry, and avatar.
class MainGlobalTopBar extends StatelessWidget implements PreferredSizeWidget {
  const MainGlobalTopBar({
    super.key,
    required this.authState,
    required this.isHomeTab,
    required this.hitokoto,
    required this.onEnterAiMode,
  });

  final AuthState authState;
  final bool isHomeTab;
  final String? hitokoto;
  final VoidCallback onEnterAiMode;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // 一言只在主页 tab 显示。controller 在点击帧就同步翻 index，
    // listener 无条件重绘，所以这里与页面翻页是同一帧，并行动画。
    return PreferredSize(
      preferredSize: preferredSize,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  layoutBuilder: (currentChild, previousChildren) {
                    return Stack(
                      alignment: Alignment.centerLeft,
                      clipBehavior: Clip.none,
                      children: [
                        ...previousChildren,
                        if (currentChild != null) currentChild,
                      ],
                    );
                  },
                  transitionBuilder: (child, animation) {
                    final isText = child.key == const ValueKey('hitokoto_text');
                    if (!isText) {
                      return FadeTransition(
                        opacity: animation,
                        child: child,
                      );
                    }
                    final curve =
                        isHomeTab ? Curves.easeOutCubic : Curves.easeInCubic;
                    final curved = CurvedAnimation(
                      parent: animation,
                      curve: curve,
                    );
                    final slide = isHomeTab
                        ? Tween<Offset>(
                                begin: const Offset(0, 0.5), end: Offset.zero)
                            .animate(curved)
                        : Tween<Offset>(
                                begin: const Offset(0, -0.5), end: Offset.zero)
                            .animate(curved);
                    return FadeTransition(
                      opacity: curved,
                      child: SlideTransition(
                        position: slide,
                        child: child,
                      ),
                    );
                  },
                  child: isHomeTab
                      ? Text(
                          hitokoto ?? context.l10n.defaultHitokoto,
                          key: const ValueKey('hitokoto_text'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.2,
                            color: isDark ? Colors.white54 : Colors.grey[800],
                          ),
                        )
                      : const SizedBox.shrink(key: ValueKey('hitokoto_empty')),
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                button: true,
                label: context.l10n.a11yAiAssistant,
                child: GestureDetector(
                  key: const ValueKey('ai_entry_button'),
                  onTap: onEnterAiMode,
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: Center(
                      child: ExcludeSemantics(
                        child: SvgPicture.asset(
                          'assets/images/ai_button.svg',
                          width: 24,
                          height: 24,
                          colorFilter: ColorFilter.mode(
                            isDark ? Colors.white54 : Colors.grey,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              SizedBox(
                width: 40,
                height: 40,
                child: MainUserAvatar(authState: authState, isDark: isDark),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tablet/landscape left navigation rail with tab items, AI entry, and avatar.
class MainLeftRail extends StatelessWidget {
  const MainLeftRail({
    super.key,
    required this.selectedIndex,
    required this.authState,
    required this.isDark,
    required this.onSelectTab,
    required this.onEnterAiMode,
  });

  final int selectedIndex;
  final AuthState authState;
  final bool isDark;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onEnterAiMode;

  @override
  Widget build(BuildContext context) {
    final navItems = [
      (
        icon: Icons.home_outlined,
        selectedIcon: Icons.home,
        label: context.l10n.tabHome
      ),
      (
        icon: Icons.calendar_month_outlined,
        selectedIcon: Icons.calendar_month,
        label: context.l10n.tabTimetable
      ),
      (
        icon: Icons.assignment_outlined,
        selectedIcon: Icons.assignment,
        label: context.l10n.tabHomework
      ),
      (
        icon: Icons.inbox_outlined,
        selectedIcon: Icons.inbox,
        label: context.l10n.tabNotice
      ),
      (
        icon: Icons.dashboard_outlined,
        selectedIcon: Icons.dashboard,
        label: context.l10n.tabFunctions
      ),
    ];

    return Container(
      key: const ValueKey('tablet_navigation_rail'),
      width: 76,
      decoration: BoxDecoration(
        color: Theme.of(context).bottomNavigationBarTheme.backgroundColor,
        border: Border(
          right: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.05)
                : const Color(0x0D000000),
            width: 0.5,
          ),
        ),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            const SizedBox(height: 12),
            // 上方放置底栏的5个页面导航项
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    for (int i = 0; i < navItems.length; i++) ...[
                      _buildRailItem(
                        index: i,
                        icon: navItems[i].icon,
                        selectedIcon: navItems[i].selectedIcon,
                        label: navItems[i].label,
                        isSelected: selectedIndex == i,
                      ),
                      if (i < navItems.length - 1) const SizedBox(height: 4),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            // 底部：AI 入口与头像
            Semantics(
              button: true,
              label: context.l10n.a11yAiAssistant,
              child: GestureDetector(
                key: const ValueKey('ai_entry_button'),
                onTap: onEnterAiMode,
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: ExcludeSemantics(
                      child: SvgPicture.asset(
                        'assets/images/ai_button.svg',
                        width: 24,
                        height: 24,
                        colorFilter: ColorFilter.mode(
                          isDark ? Colors.white54 : Colors.grey,
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            MainUserAvatar(authState: authState, isDark: isDark),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildRailItem({
    required int index,
    required IconData icon,
    required IconData selectedIcon,
    required String label,
    required bool isSelected,
  }) {
    const activeColor = Color(0xFF09C489);
    final unselectedColor = isDark ? Colors.white54 : Colors.grey;

    return Semantics(
      button: true,
      label: label,
      selected: isSelected,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => onSelectTab(index),
          child: SizedBox(
            width: 76,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isSelected ? selectedIcon : icon,
                        color: isSelected ? activeColor : unselectedColor,
                        size: 22,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 10,
                          color: isSelected ? activeColor : unselectedColor,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (isSelected)
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: Container(
                        width: 3,
                        height: 24,
                        decoration: const BoxDecoration(
                          color: activeColor,
                          borderRadius: BorderRadius.horizontal(
                            left: Radius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 头像（含登录状态圆环），plain 顶栏与侧边栏共用
class MainUserAvatar extends ConsumerWidget {
  const MainUserAvatar({
    super.key,
    required this.authState,
    required this.isDark,
  });

  final AuthState authState;
  final bool isDark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusText = authState.status == AuthStatus.authenticated
        ? context.l10n.loginStatusLoggedIn
        : (authState.status == AuthStatus.authenticating
            ? context.l10n.loginStatusLoggingIn
            : context.l10n.notLoggedIn);

    final uid = authState.uid;
    final customAvatarPath = uid == null
        ? null
        : ref.watch(customAvatarPathProvider(uid)).asData?.value;
    final avatarImage = _getAvatarImage(authState, customAvatarPath);

    return Semantics(
      button: true,
      label: context.l10n.a11yProfileWithStatus(statusText),
      excludeSemantics: true,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          GestureDetector(
            onTap: () {
              context.push('/profile');
            },
            child: SizedBox(
              width: 40,
              height: 40,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (authState.status == AuthStatus.authenticating)
                    const SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(Colors.orange),
                      ),
                    )
                  else
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _getAuthStatusColor(authState.status),
                          width: 2,
                        ),
                      ),
                    ),
                  avatarImage == null
                      ? AvatarInitial(
                          name: authState.realName ??
                              authState.username ??
                              '?',
                          radius: 16,
                        )
                      : CircleAvatar(
                          radius: 16,
                          backgroundColor:
                              isDark ? Colors.white10 : const Color(0xFFEEEEEE),
                          backgroundImage: avatarImage,
                        ),
                  // 登录失败/身份过期显示感叹号
                  if (authState.status == AuthStatus.unauthenticated &&
                      authState.hasAccount)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.priority_high_rounded,
                          color: Colors.white,
                          size: 10,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  ImageProvider? _getAvatarImage(AuthState authState, String? customAvatarPath) {
    if (customAvatarPath != null && customAvatarPath.isNotEmpty) {
      return localFileImageProvider(customAvatarPath);
    }
    if (authState.avatarUrl == null) {
      return null;
    }

    if (authState.avatarUrl!.startsWith('http') ||
        authState.avatarUrl!.startsWith('data:')) {
      return NetworkImage(authState.avatarUrl!);
    } else {
      return localFileImageProvider(authState.avatarUrl!);
    }
  }

  Color _getAuthStatusColor(AuthStatus status) {
    switch (status) {
      case AuthStatus.authenticated:
        return Colors.green;
      case AuthStatus.unauthenticated:
        return Colors.red;
      case AuthStatus.authenticating:
        return Colors.orange;
    }
  }
}
