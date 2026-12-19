import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../../core/widgets/app_state_views.dart';

/// 单个依赖包的开源许可证聚合数据
@immutable
class OssPackageLicense {
  final String name;
  final List<String> licenseTexts;

  const OssPackageLicense({
    required this.name,
    required this.licenseTexts,
  });
}

/// 将 [LicenseRegistry.licenses] 流按包名聚合并排序
Future<List<OssPackageLicense>> aggregateOssLicenses(
  Stream<LicenseEntry> entries,
) async {
  final grouped = <String, List<String>>{};

  await for (final entry in entries) {
    final buffer = StringBuffer();
    var first = true;
    for (final paragraph in entry.paragraphs) {
      final rawText = paragraph.text;
      if (rawText.trim().isEmpty) continue;
      if (!first) {
        buffer.write('\n\n');
      }
      first = false;
      if (paragraph.indent > 0) {
        buffer.write('  ' * paragraph.indent);
      }
      buffer.write(rawText);
    }
    final formatted = buffer.toString().trim();
    if (formatted.isEmpty) continue;

    for (final package in entry.packages) {
      final list = grouped.putIfAbsent(package, () => <String>[]);
      if (!list.contains(formatted)) {
        list.add(formatted);
      }
    }
  }

  final packages = grouped.entries
      .map(
        (entry) => OssPackageLicense(
          name: entry.key,
          licenseTexts: List<String>.unmodifiable(entry.value),
        ),
      )
      .toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  return List<OssPackageLicense>.unmodifiable(packages);
}

/// 缓存并异步加载应用内所有依赖包的开源许可证
final ossLicensesProvider = FutureProvider<List<OssPackageLicense>>((ref) {
  final stream = OssLicensesScreen.debugLicensesStream?.call() ??
      LicenseRegistry.licenses;
  return aggregateOssLicenses(stream);
});

/// 开源声明页面（基于 Flutter 内置 [LicenseRegistry] 自动收集依赖包许可）
class OssLicensesScreen extends ConsumerWidget {
  /// 测试时用于替换 [LicenseRegistry.licenses] 数据源
  @visibleForTesting
  static Stream<LicenseEntry> Function()? debugLicensesStream;

  const OssLicensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final licensesAsync = ref.watch(ossLicensesProvider);

    return AppPageScaffold(
      title: l10n.openSourceLicenses,
      body: licensesAsync.when(
        loading: () => const AppLoadingState(),
        error: (error, _) => AppErrorState(
          message: '$error',
          retryLabel: l10n.retry,
          onRetry: () => ref.invalidate(ossLicensesProvider),
        ),
        data: (packages) {
          if (packages.isEmpty) {
            return AppEmptyState(
              icon: Icons.description_outlined,
              title: l10n.noData,
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Text(
                  l10n.ossDescription,
                  textAlign: TextAlign.start,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textMuted,
                    height: 1.5,
                  ),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                  itemCount: packages.length,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    indent: AppSpacing.lg,
                    endIndent: AppSpacing.lg,
                    color: colors.borderSubtle,
                  ),
                  itemBuilder: (context, index) {
                    final pkg = packages[index];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.xs,
                      ),
                      title: Text(
                        pkg.name,
                        style: textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (pkg.licenseTexts.length > 1) ...[
                            Text(
                              '${pkg.licenseTexts.length}',
                              style: textTheme.labelMedium?.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                          ],
                          Icon(
                            Icons.chevron_right,
                            color: colors.textMuted,
                          ),
                        ],
                      ),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                _OssLicenseDetailScreen(package: pkg),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _OssLicenseDetailScreen extends StatelessWidget {
  final OssPackageLicense package;

  const _OssLicenseDetailScreen({required this.package});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return AppPageScaffold(
      title: package.name,
      body: SelectionArea(
        child: ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.lg),
          itemCount: package.licenseTexts.length,
          separatorBuilder: (_, __) => Divider(
            height: AppSpacing.xl * 2,
            color: colors.borderSubtle,
          ),
          itemBuilder: (context, index) {
            return Text(
              package.licenseTexts[index],
              style: textTheme.bodySmall?.copyWith(
                height: 1.55,
                fontFamily: 'monospace',
              ),
            );
          },
        ),
      ),
    );
  }
}
