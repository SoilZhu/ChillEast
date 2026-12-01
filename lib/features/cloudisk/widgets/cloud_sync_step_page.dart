import 'package:flutter/material.dart';

import '../../../core/utils/l10n_extension.dart';
import '../../../core/widgets/brand_switch.dart';

/// 引导向导单步页面模板。
class CloudSyncStepPage extends StatelessWidget {
  final String imageAsset;
  final String title;
  final String message;
  final Widget? extraWidget;
  final Widget? bottomLeadingWidget;
  final bool showSkipButton;
  final bool showArrowIcon;
  final String? enableButtonText;
  final bool busy;
  final VoidCallback onEnable;
  final VoidCallback onSkip;

  const CloudSyncStepPage({
    super.key,
    required this.imageAsset,
    required this.title,
    required this.message,
    this.extraWidget,
    this.bottomLeadingWidget,
    this.showSkipButton = true,
    this.showArrowIcon = true,
    this.enableButtonText,
    required this.busy,
    required this.onEnable,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = context.l10n;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                heightFactor: 0.5,
                alignment: Alignment.bottomLeft,
                child: Image.asset(
                  imageAsset,
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomLeft,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : const Color(0xFF202124),
                  letterSpacing: -0.5,
                ),
                textAlign: TextAlign.left,
              ),
              const SizedBox(height: 10),
              Text(
                message,
                style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.white70 : const Color(0xFF5F6368),
                  height: 1.5,
                ),
                textAlign: TextAlign.left,
              ),
              if (extraWidget != null) extraWidget!,
              const SizedBox(height: 24),
              Row(
                children: [
                  if (bottomLeadingWidget != null)
                    Expanded(child: bottomLeadingWidget!)
                  else
                    const Spacer(),
                  if (showSkipButton) ...[
                    TextButton(
                      onPressed: busy ? null : onSkip,
                      style: TextButton.styleFrom(
                        foregroundColor:
                            isDark ? Colors.white60 : const Color(0xFF5F6368),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        minimumSize: const Size(64, 36),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      child: Text(
                        l10n.postLoginSetupSkip,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  ElevatedButton(
                    onPressed: busy ? null : onEnable,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primaryColor,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor:
                          theme.primaryColor.withValues(alpha: 0.12),
                      disabledForegroundColor:
                          theme.primaryColor.withValues(alpha: 0.38),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      minimumSize: const Size(88, 36),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                      elevation: 0,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (busy) ...[
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          enableButtonText ?? l10n.postLoginSetupEnable,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (showArrowIcon) ...[
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_forward_rounded, size: 18),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ],
    );
  }
}

/// 引导向导通用时长下拉框。
class CloudSyncTimeDropdown<T> extends StatelessWidget {
  final String labelText;
  final T value;
  final List<({String label, T value})> items;
  final ValueChanged<T?> onChanged;
  final bool busy;

  const CloudSyncTimeDropdown({
    super.key,
    required this.labelText,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.busy,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: DropdownButtonFormField<T>(
        initialValue: value,
        items: items.map((item) {
          return DropdownMenuItem<T>(
            value: item.value,
            child: Text(
              item.label,
              style: TextStyle(
                fontSize: 15,
                color: isDark ? Colors.white : const Color(0xFF202124),
              ),
            ),
          );
        }).toList(),
        onChanged: busy ? null : onChanged,
        decoration: InputDecoration(
          labelText: labelText,
          labelStyle: TextStyle(
            color: theme.primaryColor,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(
              color: isDark ? Colors.white24 : const Color(0xFFDADCE0),
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(
              color: isDark ? Colors.white24 : const Color(0xFFDADCE0),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(
              color: theme.primaryColor,
              width: 2,
            ),
          ),
          filled: true,
          fillColor: isDark
              ? Colors.white.withValues(alpha: 0.04)
              : const Color(0xFFF8F9FA),
          prefixIcon: Icon(
            Icons.access_time_rounded,
            color: theme.primaryColor,
            size: 20,
          ),
        ),
        dropdownColor: isDark ? const Color(0xFF2A2B2E) : Colors.white,
        borderRadius: BorderRadius.circular(8),
        icon: const Icon(Icons.arrow_drop_down_rounded),
      ),
    );
  }
}

/// 引导向导中上课实时活动开关卡片。
class CloudSyncLiveActivityToggle extends StatelessWidget {
  final bool value;
  final bool busy;
  final ValueChanged<bool> onChanged;

  const CloudSyncLiveActivityToggle({
    super.key,
    required this.value,
    required this.busy,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = context.l10n;

    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? Colors.white24 : const Color(0xFFDADCE0),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: busy ? null : () => onChanged(!value),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Icon(
                  Icons.notifications_active_outlined,
                  color: theme.primaryColor,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.useLiveActivityPrompt,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: isDark ? Colors.white : const Color(0xFF202124),
                    ),
                  ),
                ),
                BrandSwitch(
                  value: value,
                  onChanged: busy ? null : onChanged,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 引导向导完成页的匿名统计开关。
class CloudSyncAnalyticsSwitch extends StatelessWidget {
  final bool value;
  final bool busy;
  final ValueChanged<bool> onChanged;

  const CloudSyncAnalyticsSwitch({
    super.key,
    required this.value,
    required this.busy,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = context.l10n;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: busy ? null : () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.analyticsPromptTitle,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white : const Color(0xFF202124),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.analyticsPromptSubtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color:
                            isDark ? Colors.white60 : const Color(0xFF5F6368),
                        height: 1.25,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              BrandSwitch(
                value: value,
                onChanged: busy ? null : onChanged,
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }
}
