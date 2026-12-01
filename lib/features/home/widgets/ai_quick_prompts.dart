import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/ai/ai_provider.dart';
import '../../../core/utils/l10n_extension.dart';

class _QuickPromptItem {
  final IconData icon;
  final String text;
  const _QuickPromptItem(this.icon, this.text);
}

List<_QuickPromptItem> _buildQuickPrompts(BuildContext context) => [
      _QuickPromptItem(
          Icons.calendar_today_outlined, context.l10n.promptTodayCourses),
      _QuickPromptItem(
          Icons.assignment_outlined, context.l10n.promptPendingHomework),
      _QuickPromptItem(
          Icons.local_library_outlined, context.l10n.promptReserveLibrary),
      _QuickPromptItem(
          Icons.wb_sunny_outlined, context.l10n.promptSubmitSunshine),
      _QuickPromptItem(
          Icons.credit_card_outlined, context.l10n.promptCampusCardBalance),
      _QuickPromptItem(
          Icons.flash_on_outlined, context.l10n.promptDormElectricity),
      _QuickPromptItem(
          Icons.meeting_room_outlined, context.l10n.promptEmptyClassrooms),
      _QuickPromptItem(
          Icons.campaign_outlined, context.l10n.promptImportantNotices),
    ];

Widget _buildQuickPromptChip({
  required _QuickPromptItem item,
  required bool isDark,
  required VoidCallback? onPressed,
  double? elevation,
  double? pressElevation,
  Color? shadowColor,
}) {
  return ActionChip(
    elevation: elevation,
    pressElevation: pressElevation,
    shadowColor: shadowColor,
    avatar: Icon(
      item.icon,
      size: 15,
      color: const Color(0xFF09C489),
    ),
    label: Text(
      item.text,
      style: TextStyle(
        fontSize: 12.5,
        color: isDark ? Colors.white : const Color(0xFF202124),
      ),
    ),
    backgroundColor: isDark ? const Color(0xFF282828) : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(6),
      side: BorderSide(
        color: isDark ? Colors.white24 : const Color(0xFFE0E0E0),
        width: 1.0,
      ),
    ),
    onPressed: onPressed,
  );
}

/// 卡片内初始快捷提问推荐面板
class AiQuickPromptsPanel extends ConsumerWidget {
  final bool isDark;

  const AiQuickPromptsPanel({super.key, required this.isDark});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quickPrompts = _buildQuickPrompts(context);
    final isLoading = ref.watch(aiAssistantProvider).isLoading;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                context.l10n.quickPromptsTitle,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white70 : Colors.grey[600],
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => context.push('/ai_settings'),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    Icons.code_rounded,
                    size: 16,
                    color: isDark ? Colors.white60 : Colors.grey[500],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: quickPrompts
                .map((item) => _buildQuickPromptChip(
                      item: item,
                      isDark: isDark,
                      onPressed: isLoading
                          ? null
                          : () => ref
                              .read(aiAssistantProvider.notifier)
                              .sendMessage(item.text),
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }
}

/// 暴露在底栏上方的快捷提问按钮列表（无卡片包裹，一行一个）
class AiQuickPromptsList extends ConsumerWidget {
  final ValueChanged<String>? onPromptSelected;
  final VoidCallback? onDismiss;

  const AiQuickPromptsList({
    super.key,
    this.onPromptSelected,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final quickPrompts = _buildQuickPrompts(context);
    final isLoading = ref.watch(aiAssistantProvider).isLoading;

    return Material(
      type: MaterialType.transparency,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onDismiss,
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 16),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: quickPrompts
                    .map((item) => Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: _buildQuickPromptChip(
                            item: item,
                            isDark: isDark,
                            elevation: 2,
                            pressElevation: 4,
                            shadowColor: Colors.black26,
                            onPressed: isLoading
                                ? null
                                : () {
                                    onPromptSelected?.call(item.text);
                                    ref
                                        .read(aiAssistantProvider.notifier)
                                        .sendMessage(item.text);
                                  },
                          ),
                        ))
                    .toList(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
