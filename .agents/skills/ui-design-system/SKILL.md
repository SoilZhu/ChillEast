---
name: ui-design-system
description: ChillEast UI design tokens, standard building blocks, and static style guardrails. Use whenever creating or modifying Flutter screens or widgets under lib/features/.
---

# ChillEast UI Design System

## 1. Tokens (`lib/core/theme/app_tokens.dart`)
- **Spacing**: Always use `AppSpacing` (`xs=4`, `sm=8`, `md=12`, `lg=16`, `xl=24`, `xxl=32`).
- **Radius**: Always use `AppRadius` (`sm=4`, `md=6`, `lg=12`, `AppRadius.card`, `AppRadius.button`, `AppRadius.sheet`). Never write magic `BorderRadius.circular(<number>)` in `lib/features/`.
- **Colors**: Use `Theme.of(context).colorScheme` or `context.appColors` (`AppSemanticColors`). Never introduce hardcoded `Color(0x...)` or `Colors.*` (except `Colors.transparent`) in `lib/features/`.

## 2. Standard Building Blocks (`lib/core/widgets/`)
Prefer composing existing shared widgets:
- `AppPageScaffold`, `AppCard`, `AppSectionHeader`
- `AppEmptyState`, `AppErrorState`, `AppLoadingState`
- `BrandSwitch` (never use raw `Switch` or `SwitchListTile`)

## 3. Verification
Before finishing any UI change:
```bash
python3 scripts/check_ui_style.py --baseline
flutter test test/mock_ui_traversal_test.dart
```
