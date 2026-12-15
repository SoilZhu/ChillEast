## 关联 Issue
Closes #

## 改动摘要
<!-- 简述本 PR 解决的问题与实现方式 -->

## 门禁与自检 Checklist
- [ ] `flutter analyze --no-fatal-infos` 通过
- [ ] `flutter test` 通过
- [ ] `python3 scripts/check_architecture.py --baseline` 通过
- [ ] `python3 scripts/verify_arb.py lib/l10n/app_en.arb` 通过
- [ ] 未新增 `pubspec_overrides.yaml` 或本地 `path:` 依赖
- [ ] （若涉及核心能力新增）已确认是否需要同步暴露至 `chilleast-cli` 与 `lib/core/mcp/tools/`

## UI 变更自检（如适用）
- [ ] 仅使用 `AppTheme` / `lib/core/widgets/` 标准组件，无新增硬编码色值或魔法圆角
- [ ] 已附上新旧对照或 Mock 运行截图
