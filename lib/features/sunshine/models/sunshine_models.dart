import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/widgets.dart';

import '../../../core/utils/l10n_extension.dart';

export 'package:chilleast_core/chilleast_core.dart'
    show
        SunshineStatistics,
        SunshineLetter,
        SunshineLetterPage,
        SunshineTicketDetail,
        SunshineDepartment,
        SunshineIdentity,
        SunshineFormData;

extension SunshineLetterL10n on SunshineLetter {
  String getLocalizedStatus(BuildContext context) => switch (status) {
        '0' || '1' => context.l10n.statusInProgress,
        '2' => context.l10n.statusResolved,
        _ => context.l10n.statusUnknown,
      };
}

extension SunshineTicketDetailL10n on SunshineTicketDetail {
  String getLocalizedStatus(BuildContext context) => switch (status) {
        '0' || '1' => context.l10n.statusInProgress,
        '2' => context.l10n.statusResolved,
        _ => context.l10n.statusUnknown,
      };
}
