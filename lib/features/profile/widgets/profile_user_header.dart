import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';

import '../../../core/platform/local_file_image.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';

/// Shared avatar and display name header used by profile hub and detail screens.
class ProfileUserHeader extends StatelessWidget {
  const ProfileUserHeader({
    super.key,
    required this.authState,
    this.studentProfile,
    this.onTap,
    this.showChevron = false,
  });

  final AuthState authState;
  final StudentProfile? studentProfile;
  final VoidCallback? onTap;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final isUnauthenticated = authState.status == AuthStatus.unauthenticated;
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    final displayName = !isUnauthenticated
        ? ((studentProfile?.name.isNotEmpty ?? false)
            ? studentProfile!.name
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
      onTap: onTap,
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
            if (showChevron || isUnauthenticated)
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
}
