import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/platform/local_file_image.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/personal_info_provider.dart';
import '../providers/profile_hooks.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  StudentProfile? _studentProfile;
  DormitoryInfo? _dormitoryInfo;
  bool _loadingProfile = false;
  bool _loadingDorm = false;
  bool _hideAcademicInfo = false;
  bool _hideDormitoryInfo = false;
  String? _profileError;
  String? _dormError;
  bool _loadedForCurrentSession = false;

  @override
  void initState() {
    super.initState();
    _loadVisibilityPreferences();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final authState = ref.read(authStateProvider);
      if (authState.status == AuthStatus.authenticated) {
        _loadedForCurrentSession = true;
        _loadAll();
      }
    });
  }

  Future<void> _loadVisibilityPreferences() async {
    final prefs = await ref.read(personalInfoVisibilityReaderProvider)();
    if (!mounted) return;
    setState(() {
      _hideAcademicInfo = prefs.hideAcademic;
      _hideDormitoryInfo = prefs.hideDormitory;
    });
  }

  Future<void> _toggleAcademicVisibility() async {
    final next = !_hideAcademicInfo;
    setState(() => _hideAcademicInfo = next);
    await ref.read(personalInfoVisibilityWriterProvider)(
      hideAcademic: next,
      hideDormitory: _hideDormitoryInfo,
    );
  }

  Future<void> _toggleDormitoryVisibility() async {
    final next = !_hideDormitoryInfo;
    setState(() => _hideDormitoryInfo = next);
    await ref.read(personalInfoVisibilityWriterProvider)(
      hideAcademic: _hideAcademicInfo,
      hideDormitory: next,
    );
  }

  Future<void> _loadAll({bool forceRefresh = false}) async {
    await Future.wait([
      _loadStudentProfile(forceRefresh: forceRefresh),
      _loadDormitoryInfo(forceRefresh: forceRefresh),
    ]);
  }

  Future<void> _loadStudentProfile({bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final cached = await ref.read(studentProfileCachedReaderProvider)();
      final currentUsername = ref.read(authStateProvider).username;
      final matchesUser = currentUsername == null ||
          currentUsername.isEmpty ||
          cached?.studentId == currentUsername;
      if (cached != null && matchesUser) {
        if (mounted) {
          setState(() {
            _studentProfile = cached;
            _loadingProfile = false;
            _profileError = null;
          });
        }
        return;
      }
    }

    if (mounted) {
      setState(() {
        _loadingProfile = _studentProfile == null;
        _profileError = null;
      });
    }
    try {
      final profile = await ref.read(studentProfileFetcherProvider)();
      await ref.read(studentProfileCacheWriterProvider)(profile);
      if (!mounted) return;
      setState(() {
        _studentProfile = profile;
        _loadingProfile = false;
        _profileError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingProfile = false;
        if (_studentProfile == null) {
          _profileError = _cleanError(e);
        }
      });
    }
  }

  Future<void> _loadDormitoryInfo({bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final cached = await ref.read(dormitoryInfoCachedReaderProvider)();
      if (cached != null) {
        if (mounted) {
          setState(() {
            _dormitoryInfo = cached;
            _loadingDorm = false;
            _dormError = null;
          });
        }
        return;
      }
    }

    if (mounted && _dormitoryInfo == null) {
      setState(() {
        _loadingDorm = true;
        _dormError = null;
      });
    }

    try {
      final fresh = await ref.read(dormitoryInfoFetcherProvider)(
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _dormitoryInfo = fresh;
        _loadingDorm = false;
        _dormError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingDorm = false;
        if (_dormitoryInfo == null) {
          _dormError = _cleanError(e);
        }
      });
    }
  }

  String _cleanError(Object error) {
    return error
        .toString()
        .replaceFirst('AppException: ', '')
        .replaceFirst('Exception: ', '');
  }

  void _copyValue(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.copiedFieldValue(label, value)),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final isLoggedIn = authState.status == AuthStatus.authenticated;
    final isAuthenticating = authState.status == AuthStatus.authenticating;
    final colors = context.appColors;

    if (isLoggedIn && !_loadedForCurrentSession) {
      _loadedForCurrentSession = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadAll();
      });
    } else if (!isLoggedIn && _loadedForCurrentSession) {
      _loadedForCurrentSession = false;
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        surfaceTintColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        title: null,
        actions: [
          if (isLoggedIn)
            IconButton(
              tooltip: context.l10n.refresh,
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () => _loadAll(forceRefresh: true),
            ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: colors.brandPrimary,
          onRefresh: () =>
              isLoggedIn ? _loadAll(forceRefresh: true) : Future.value(),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _buildUserInfo(context, ref, authState),
              ),
              if (isLoggedIn)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  sliver: SliverList.list(
                    children: [
                      AppSectionHeader(
                        title: context.l10n.academicInfoSection,
                        trailing: _buildVisibilityToggle(
                          hidden: _hideAcademicInfo,
                          onPressed: _toggleAcademicVisibility,
                        ),
                      ),
                      _buildAcademicSection(context),
                      const SizedBox(height: AppSpacing.lg),
                      AppSectionHeader(
                        title: context.l10n.dormitoryInfoSection,
                        trailing: _buildVisibilityToggle(
                          hidden: _hideDormitoryInfo,
                          onPressed: _toggleDormitoryVisibility,
                        ),
                      ),
                      _buildDormitorySection(context),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ),
                ),
              SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    _buildListTile(
                      context,
                      icon: Icons.more_horiz_rounded,
                      title: context.l10n.more,
                      onTap: () => context.push('/profile_more'),
                    ),
                    if (isLoggedIn || isAuthenticating)
                      _buildListTile(
                        context,
                        icon: Icons.logout_rounded,
                        title: context.l10n.logout,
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
            ],
          ),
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
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    final displayName = !isUnauthenticated
        ? ((_studentProfile?.name.isNotEmpty ?? false)
            ? _studentProfile!.name
            : (authState.realName ?? context.l10n.defaultStudentName))
        : context.l10n.notLoggedIn;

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
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        width: double.infinity,
        child: Row(
          children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: colors.surfaceSubtle,
              backgroundImage: avatarImage,
              child: avatarImage == null
                  ? Icon(
                      Icons.person_rounded,
                      size: 36,
                      color: colors.textMuted,
                    )
                  : null,
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (isUnauthenticated) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      context.l10n.clickToLogin,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (isUnauthenticated)
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: colors.textMuted,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAcademicSection(BuildContext context) {
    final l10n = context.l10n;
    if (_loadingProfile && _studentProfile == null) {
      return _buildDormStyleBox(
        context,
        child: const Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: AppLoadingState(),
        ),
      );
    }
    if (_profileError != null && _studentProfile == null) {
      return _buildDormStyleBox(
        context,
        child: AppErrorState(
          message: _profileError!,
          onRetry: () => _loadStudentProfile(forceRefresh: true),
        ),
      );
    }

    final profile = _studentProfile;
    if (profile == null) {
      return _buildDormStyleBox(
        context,
        child: AppEmptyState(title: l10n.loadFailed),
      );
    }

    final items = <_InfoField>[
      _InfoField(l10n.studentId, profile.studentId),
      _InfoField(l10n.profileGender, profile.gender),
      _InfoField(l10n.profileBirthDate, profile.dateBirth),
      _InfoField(l10n.profileAcademy, profile.academy),
      _InfoField(l10n.profileMajor, profile.majorName),
      _InfoField(l10n.profileClass, profile.className),
      _InfoField(l10n.profileGrade, profile.inGrade),
      _InfoField(l10n.profileTrainingLevel, profile.trainingLevel),
    ];

    return _buildInfoCard(context, items, hidden: _hideAcademicInfo);
  }

  Widget _buildDormitorySection(BuildContext context) {
    final l10n = context.l10n;
    if (_loadingDorm && _dormitoryInfo == null) {
      return _buildDormStyleBox(
        context,
        child: const Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: AppLoadingState(),
        ),
      );
    }
    if (_dormError != null && _dormitoryInfo == null) {
      return _buildDormStyleBox(
        context,
        child: AppErrorState(
          message: _dormError!,
          onRetry: () => _loadDormitoryInfo(forceRefresh: true),
        ),
      );
    }

    final info = _dormitoryInfo ?? const DormitoryInfo(isAssigned: false);
    final building = info.building ??
        (!info.isAssigned ? l10n.dormitoryNotAssigned : '--');

    final items = <_InfoField>[
      _InfoField(l10n.dormitoryBuilding, building),
      if (info.unit != null && info.unit!.isNotEmpty)
        _InfoField(l10n.dormitoryUnit, info.unit!),
      _InfoField(l10n.dormitoryFloor, info.floor ?? '--'),
      _InfoField(l10n.dormitoryRoom, info.room ?? '--'),
      _InfoField(l10n.dormitoryBed, info.bed ?? '--'),
    ];

    return _buildInfoCard(context, items, hidden: _hideDormitoryInfo);
  }

  Widget _buildVisibilityToggle({
    required bool hidden,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      onPressed: onPressed,
      icon: Icon(
        hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        size: 20,
        color: context.appColors.textMuted,
      ),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(),
    );
  }

  Widget _buildDormStyleBox(BuildContext context, {required Widget child}) {
    final colors = context.appColors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: AppRadius.card,
        border: Border.all(
          color: colors.borderSubtle,
          width: 1,
        ),
      ),
      child: child,
    );
  }

  Widget _buildInfoCard(
    BuildContext context,
    List<_InfoField> items, {
    bool hidden = false,
  }) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return _buildDormStyleBox(
      context,
      child: Column(
        children: [
          for (final item in items)
            _buildInfoRow(
              context,
              label: item.label,
              value: hidden
                  ? '••••••'
                  : (item.value.isNotEmpty ? item.value : '--'),
              canCopy: !hidden,
              colors: colors,
              textTheme: textTheme,
            ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    BuildContext context, {
    required String label,
    required String value,
    required bool canCopy,
    required AppSemanticColors colors,
    required TextTheme textTheme,
  }) {
    final copyable = canCopy && value != '--' && value.isNotEmpty;
    return InkWell(
      borderRadius: AppRadius.card,
      onLongPress: copyable ? () => _copyValue(label, value) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        child: Row(
          children: [
            Text(
              label,
              style: textTheme.bodyMedium?.copyWith(
                fontSize: 15,
                color: colors.textMuted,
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: textTheme.bodyMedium?.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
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
}

class _InfoField {
  const _InfoField(this.label, this.value);

  final String label;
  final String value;
}
