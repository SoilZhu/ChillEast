import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/widgets.dart';

import '../../../core/utils/l10n_extension.dart';

export 'package:chilleast_core/chilleast_core.dart'
    show
        QuestionnaireItem,
        QuestionnaireOption,
        QuestionnaireQuestion,
        QuestionnaireDetail;

extension QuestionnaireItemL10n on QuestionnaireItem {
  String getLocalizedStatus(BuildContext context) {
    if (isSubmitted) return context.l10n.statusSubmitted;
    if (isExpired) return context.l10n.statusExpired;
    return context.l10n.statusPendingFill;
  }
}
