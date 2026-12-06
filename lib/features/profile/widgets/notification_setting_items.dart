import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/l10n_extension.dart';
import '../../../core/widgets/brand_switch.dart';
import '../providers/notification_settings_controller.dart';
import '../providers/settings_provider.dart';

class NotificationSettingItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final double indent;

  const NotificationSettingItem({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.indent = 0,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16 + indent, 16, 16, 16),
        child: Row(
          children: [
            Icon(icon, size: 24, color: const Color(0xFF5F6368)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                      color: isDark ? Colors.white : const Color(0xFF202124),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NotificationSwitchItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final double indent;

  const NotificationSwitchItem({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.indent = 0,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16 + indent, 12, 16, 12),
        child: Row(
          children: [
            Icon(icon, size: 24, color: const Color(0xFF5F6368)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                      color: isDark ? Colors.white : const Color(0xFF202124),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            BrandSwitch(
              value: value,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

void showNotificationDurationPicker<T>(
  BuildContext context, {
  required String title,
  required List<({String label, T value})> options,
  required T currentValue,
  required Future<void> Function(T) onSelected,
}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                title,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (itemContext, index) {
                  final opt = options[index];
                  final isSelected = opt.value == currentValue;
                  return ListTile(
                    title: Text(opt.label),
                    trailing: isSelected
                        ? const Icon(Icons.check, color: Color(0xFF09C489))
                        : null,
                    onTap: () async {
                      sheetContext.pop();
                      try {
                        await onSelected(opt.value);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content:
                                Text(context.l10n.setSuccessfully(opt.label)),
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 1),
                          ),
                        );
                      } catch (e) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              context.l10n.setNotificationFailed(e.toString()),
                            ),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// 统一的实时活动 / Flyme 实况通知开关与测试行。
class LiveNotificationSection extends ConsumerWidget {
  final LiveNotificationKind kind;

  const LiveNotificationSection({super.key, required this.kind});

  void _snack(BuildContext context, String msg, {bool error = false}) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? Colors.red : null,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liveState = ref.watch(liveSectionControllerProvider(kind));
    if (liveState.supported != true) return const SizedBox.shrink();

    final controller = ref.read(liveSectionControllerProvider(kind).notifier);
    final isCourseLive = kind == LiveNotificationKind.courseLive;
    final enabled = ref.watch(
      settingsProvider.select(
        (s) => isCourseLive ? s.courseLiveEnabled : s.flymeLiveEnabled,
      ),
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = context.l10n;

    var subtitle =
        isCourseLive ? l10n.liveActivitySubtitle : l10n.flymeLiveSubtitle;
    if (liveState.testing) {
      subtitle += ' · ${l10n.doubleTapToRetract}';
    } else if (!liveState.notifOn) {
      subtitle += ' · ${l10n.systemNotificationDisabled}';
    }

    return InkWell(
      onTap: liveState.busy
          ? null
          : () async {
              final ok = await controller.openSettings();
              if (!ok && context.mounted) {
                _snack(context, l10n.openSystemSettingsFailed, error: true);
              }
            },
      onDoubleTap: liveState.busy
          ? null
          : () async {
              final outcome = await controller.toggleTest();
              if (!context.mounted) return;
              switch (outcome) {
                case LiveTestOutcome.notSupported:
                  _snack(context, l10n.liveUpdatesNotSupported, error: true);
                case LiveTestOutcome.retracted:
                  _snack(context, l10n.testRetracted);
                case LiveTestOutcome.sent:
                  _snack(context, l10n.testSent);
                case LiveTestOutcome.failed:
                  _snack(context, l10n.sendFailedCheckPermission, error: true);
              }
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Icon(
              isCourseLive
                  ? Icons.timeline_outlined
                  : Icons.notifications_active_outlined,
              size: 24,
              color: const Color(0xFF5F6368),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        isCourseLive ? l10n.liveActivity : l10n.flymeLive,
                        style: const TextStyle(fontSize: 16),
                      ),
                      if (liveState.testing) ...[
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: isDark ? Colors.white : null,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            BrandSwitch(
              value: enabled && liveState.supported == true,
              onChanged: (liveState.supported == null || liveState.busy)
                  ? null
                  : (value) async {
                      final outcome = await controller.toggle(value);
                      if (!context.mounted) return;
                      switch (outcome) {
                        case LiveToggleOutcome.notSupported:
                          _snack(
                            context,
                            l10n.liveUpdatesNotSupported,
                            error: true,
                          );
                        case LiveToggleOutcome.permissionDenied:
                          _snack(
                            context,
                            l10n.needNotificationPermission,
                            error: true,
                          );
                        case LiveToggleOutcome
                              .enabledWithMutuallyExclusiveDisabled:
                          _snack(
                            context,
                            isCourseLive
                                ? l10n.liveActivityEnabledFlymeDisabled
                                : l10n.flymeLiveEnabledActivityDisabled,
                          );
                        case LiveToggleOutcome.enabled:
                          _snack(
                            context,
                            isCourseLive
                                ? l10n.liveActivityEnabled
                                : l10n.flymeLiveEnabled,
                          );
                        case LiveToggleOutcome.disabled:
                          _snack(
                            context,
                            isCourseLive
                                ? l10n.liveActivityDisabled
                                : l10n.flymeLiveDisabled,
                          );
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }
}

class CourseLiveSection extends StatelessWidget {
  const CourseLiveSection({super.key});

  @override
  Widget build(BuildContext context) =>
      const LiveNotificationSection(kind: LiveNotificationKind.courseLive);
}

class FlymeLiveSection extends StatelessWidget {
  const FlymeLiveSection({super.key});

  @override
  Widget build(BuildContext context) =>
      const LiveNotificationSection(kind: LiveNotificationKind.flymeLive);
}
