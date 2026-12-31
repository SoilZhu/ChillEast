import 'package:flutter/material.dart';
import '../../../core/theme/app_tokens.dart';

/// Renders a sender avatar for notice list and detail views.
///
/// Built-in system senders use fixed tinted icon badges instead of fetching
/// remote Chaoxing avatars:
/// - `学习通知` / `学工系统`: tinted notification icon
/// - `运维平台` / `《运维平台》`: repair-platform handyman icon
class NoticeSenderAvatar extends StatelessWidget {
  const NoticeSenderAvatar({
    super.key,
    required this.senderName,
    required this.avatarUrl,
    required this.initial,
    required this.backgroundColor,
    this.radius = 20,
  });

  static const Map<String, String> _chaoxingHeaders = {
    'Referer': 'https://notice.chaoxing.com/',
  };

  final String senderName;
  final String? avatarUrl;
  final String initial;
  final Color backgroundColor;
  final double radius;

  /// Deterministic palette color for a sender name.
  static Color colorForName(String name) {
    const palette = [
      AppPalette.groupPayment,
      AppPalette.groupStudy,
      AppPalette.groupLife,
      AppPalette.groupTravel,
      AppPalette.groupTools,
      AppPalette.groupMiniApps,
      AppPalette.jwxt,
      AppPalette.emailApply,
      AppPalette.deepseek,
      AppPalette.keychain,
      AppPalette.neutralSlate,
    ];
    return palette[name.hashCode.abs() % palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    final normalized = senderName.trim();
    if (normalized == '学习通知') {
      return CircleAvatar(
        radius: radius,
        backgroundColor: backgroundColor,
        child: Icon(
          Icons.campaign_outlined,
          color: onPrimary,
          size: radius,
        ),
      );
    }

    if (normalized == '学工系统') {
      return CircleAvatar(
        radius: radius,
        backgroundColor: backgroundColor,
        child: Icon(
          Icons.connect_without_contact_outlined,
          color: onPrimary,
          size: radius,
        ),
      );
    }

    if (normalized == '运维平台' || normalized == '《运维平台》') {
      return CircleAvatar(
        radius: radius,
        backgroundColor: backgroundColor,
        child: Icon(
          Icons.handyman_outlined,
          color: onPrimary,
          size: radius,
        ),
      );
    }

    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      child: Text(
        initial,
        style: TextStyle(
          color: onPrimary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );

    if (avatarUrl == null || avatarUrl!.isEmpty) {
      return fallback;
    }

    final diameter = radius * 2;
    return ClipOval(
      child: Image.network(
        avatarUrl!,
        headers: _chaoxingHeaders,
        width: diameter,
        height: diameter,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) return child;
          return fallback;
        },
      ),
    );
  }
}
