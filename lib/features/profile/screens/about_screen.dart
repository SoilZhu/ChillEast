import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/services/update_service.dart';
import '../../../core/utils/l10n_extension.dart';

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        iconTheme: IconThemeData(
          color: isDark ? Colors.white : Colors.black87,
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Logo - 圆角矩形 + 固定大小 (80x80)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : Colors.black.withValues(alpha: 0.08),
                    width: 1,
                  ),
                  image: DecorationImage(
                    image: AssetImage(
                      isDark
                          ? 'assets/images/logo_dark.webp'
                          : 'assets/images/logo.webp',
                    ),
                    fit: BoxFit.cover,
                  ),
                  boxShadow: [
                    if (!isDark)
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            
            // 应用名称
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Text(
                context.l10n.appTitle,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : const Color(0xFF202124),
                  letterSpacing: -0.5,
                ),
              ),
            ),
            
            // 版本号
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: FutureBuilder<PackageInfo>(
                future: PackageInfo.fromPlatform(),
                builder: (context, snapshot) {
                  final versionStr = snapshot.hasData ? snapshot.data!.version : '2';
                  return Text(
                    'Version $versionStr',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                      letterSpacing: 0.2,
                    ),
                  );
                },
              ),
            ),
            
            const SizedBox(height: 48),
            
            // 列表项 - 无分割线，涟漪延伸到两侧
            _buildAboutItem(
              context,
              title: context.l10n.visitWebsite,
              onTap: () async {
                final Uri url = Uri.parse('https://chilleast.soilzhu.su');
                if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('无法打开 $url')),
                    );
                  }
                }
              },
            ),
            _buildAboutItem(
              context,
              title: context.l10n.checkUpdate,
              onTap: () => ref
                  .read(updateServiceProvider)
                  .checkUpdate(context, showNoUpdate: true),
            ),
            _buildAboutItem(
              context,
              title: context.l10n.userAgreement,
              onTap: () => context.push('/user_agreement'),
            ),
            _buildAboutItem(
              context,
              title: context.l10n.privacyPolicy,
              onTap: () => context.push('/privacy_policy'),
            ),
            _buildAboutItem(
              context,
              title: context.l10n.openSourceLicenses,
              onTap: () => context.push('/oss_licenses'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAboutItem(
    BuildContext context, {
    required String title,
    required VoidCallback onTap,
  }) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    
    return InkWell(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w400,
                color: isDark ? Colors.white.withValues(alpha: 0.9) : const Color(0xFF202124),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
