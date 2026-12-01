import 'package:flutter/material.dart';
import '../models/timetable_rule_model.dart';
import '../services/timetable_rule_service.dart';
import '../../../core/utils/l10n_extension.dart';

/// Shows the dialog listing all active timetable adjustment rules,
/// allowing individual deletion or clearing all rules.
Future<void> showTimetableRulesListDialog({
  required BuildContext context,
  required VoidCallback onRuleApplied,
}) async {
  final ruleService = TimetableRuleService();
  List<TimetableRule> rules = await ruleService.getRules();

  if (!context.mounted) return;

  await showDialog(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.rule_folder_outlined, color: Colors.redAccent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.l10n.myAdjustments,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: rules.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 48,
                            color: Colors.grey,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            context.l10n.noAdjustmentsYet,
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: rules.length,
                      itemBuilder: (context, index) {
                        final rule = rules[index];
                        final (typeColor, typeName) = _ruleTypeBadge(
                          context,
                          rule.type,
                        );

                        return ListTile(
                          dense: true,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 2),
                          leading: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: typeColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              typeName,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: typeColor,
                              ),
                            ),
                          ),
                          title: Text(
                            rule.getLocalizedDescription(context),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: Colors.redAccent,
                            ),
                            onPressed: () async {
                              await ruleService.deleteRule(rule.id);
                              rules = await ruleService.getRules();
                              setState(() {});
                              onRuleApplied();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(context.l10n.ruleDeleted),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              }
                            },
                          ),
                        );
                      },
                    ),
            ),
            actions: [
              if (rules.isNotEmpty)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: Text(
                          context.l10n.clearAllAdjustmentsConfirmTitle,
                        ),
                        content: Text(
                          context.l10n.clearAllAdjustmentsConfirmContent,
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(c, false),
                            child: Text(context.l10n.cancel),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.red,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () => Navigator.pop(c, true),
                            child: Text(context.l10n.clear),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await ruleService.clearAllRules();
                      rules = [];
                      setState(() {});
                      onRuleApplied();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(context.l10n.cleared),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    }
                  },
                  child: Text(context.l10n.clearAll),
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(context.l10n.close),
              ),
            ],
          );
        },
      );
    },
  );
}

(Color, String) _ruleTypeBadge(BuildContext context, TimetableRuleType type) {
  switch (type) {
    case TimetableRuleType.reschedule:
      return (Colors.blue, context.l10n.ruleTypeRescheduleDay);
    case TimetableRuleType.suspension:
      return (Colors.orange, context.l10n.ruleTypeSuspension);
    case TimetableRuleType.customCourse:
      return (Colors.green, context.l10n.ruleTypeAddCourse);
  }
}
