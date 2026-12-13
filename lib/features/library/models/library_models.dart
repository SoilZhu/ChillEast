import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/widgets.dart';

import '../../../core/utils/l10n_extension.dart';

export 'package:chilleast_core/chilleast_core.dart'
    show
        ReserveStatus,
        LibraryReserveModel,
        LibraryRoomModel,
        LibrarySeatItem,
        LibraryGridConfigItem,
        LibrarySeatGridData,
        LibrarySeatConfig,
        LibraryIndexData,
        LibraryMatchedSeatModel,
        LibraryReserveHistoryPage;

extension ReserveStatusL10n on ReserveStatus {
  String getLocalizedLabel(BuildContext context) {
    switch (this) {
      case ReserveStatus.reserved:
        return context.l10n.libraryStatusPendingCheckIn;
      case ReserveStatus.inUse:
        return context.l10n.libraryStatusInUse;
      case ReserveStatus.signedOut:
        return context.l10n.libraryStatusFinished;
      case ReserveStatus.temporarilyAway:
        return context.l10n.libraryStatusAway;
      case ReserveStatus.flexibleSign:
        return context.l10n.libraryStatusCanCheckIn;
      case ReserveStatus.completed:
        return context.l10n.libraryStatusFinished;
      case ReserveStatus.cancelled:
        return context.l10n.libraryStatusCancelled;
      case ReserveStatus.unknown:
        return context.l10n.statusUnknown;
    }
  }
}
