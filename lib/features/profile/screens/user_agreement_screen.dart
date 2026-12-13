import 'package:flutter/material.dart';
import '../../../core/utils/l10n_extension.dart';
import '../widgets/legal_document_view.dart';

/// 用户协议页面
class UserAgreementScreen extends StatelessWidget {
  static const String termsUrl = 'https://chilleast.soilzhu.su/terms';

  const UserAgreementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LegalDocumentView(
      title: context.l10n.userAgreement,
      url: termsUrl,
    );
  }
}
