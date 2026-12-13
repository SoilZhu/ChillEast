import 'package:flutter/material.dart';
import '../../../core/utils/l10n_extension.dart';
import '../widgets/legal_document_view.dart';

/// 隐私政策页面
class PrivacyPolicyScreen extends StatelessWidget {
  static const String privacyUrl = 'https://chilleast.soilzhu.su/privacy';

  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LegalDocumentView(
      title: context.l10n.privacyPolicy,
      url: privacyUrl,
    );
  }
}
