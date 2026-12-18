import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Feature-agnostic descriptor for a function entry displayed in [FunctionsScreen].
class WorkspaceFunctionItem {
  final String id;
  final String label;
  final IconData icon;
  final Color color;
  final String? svgAsset;
  final bool isVisible;
  final String Function(BuildContext context)? titleBuilder;

  const WorkspaceFunctionItem({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
    this.svgAsset,
    this.isVisible = true,
    this.titleBuilder,
  });

  String getLocalizedTitle(BuildContext context) =>
      titleBuilder?.call(context) ?? label;
}

class WorkspaceFunctionGroup {
  final String titleKey;
  final List<String> ids;

  const WorkspaceFunctionGroup({
    required this.titleKey,
    required this.ids,
  });
}

class WorkspaceFunctionsConfig {
  final List<WorkspaceFunctionItem> functionItems;
  final List<String> functionGroupOrder;
  final List<String> hiddenFunctionGroups;
  final List<WorkspaceFunctionGroup> groups;
  final String Function(BuildContext context, String titleKey)? groupTitleBuilder;

  const WorkspaceFunctionsConfig({
    this.functionItems = const [],
    this.functionGroupOrder = const [],
    this.hiddenFunctionGroups = const [],
    this.groups = const [],
    this.groupTitleBuilder,
  });

  String resolveGroupTitle(BuildContext context, String titleKey) {
    return groupTitleBuilder?.call(context, titleKey) ?? titleKey;
  }
}

/// Overridable provider supplying function grid items and ordering from
/// `appearanceProvider` at the app layer so `features/workspace` does not
/// import `features/profile`.
final workspaceFunctionsConfigProvider =
    Provider<WorkspaceFunctionsConfig>((ref) => const WorkspaceFunctionsConfig());

/// Overridable provider building an embedded detail widget for tablet
/// split-screen mode (wired to `AppRouteRegistry.createScreenWidget` in app).
final functionEmbeddedBuilderProvider =
    Provider<Widget? Function(String routeId, Map<String, dynamic>? extra)?>(
  (ref) => null,
);

/// Overridable provider resolving the current academic week number (`1..20+`)
/// without requiring `features/workspace` to import `features/timetable`.
final currentAcademicWeekProvider =
    Provider<Future<int?> Function()>((ref) => () async => null);

/// Cached async week number for UI consumers (survives hot reload cleanly).
final currentAcademicWeekFutureProvider = FutureProvider<int?>((ref) {
  return ref.watch(currentAcademicWeekProvider)();
});
