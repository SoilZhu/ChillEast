import 'package:flutter/material.dart';
import '../../../core/utils/l10n_extension.dart';
import '../widgets/legal_document_view.dart';

/// 开源声明页面
class OssLicensesScreen extends StatelessWidget {
  static const String openSourceUrl =
      'https://chilleast.soilzhu.su/open-source';

  const OssLicensesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LegalDocumentView(
      title: context.l10n.openSourceLicenses,
      url: openSourceUrl,
    );
  }
}
