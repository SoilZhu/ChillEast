import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/widgets.dart';

import '../../../core/utils/l10n_extension.dart';

export 'package:chilleast_core/chilleast_core.dart'
    show LeaveDictItem, RegionNode, LeaveDuration, LeaveRecord, LeaveDetail;

extension LeaveRecordL10n on LeaveRecord {
  String getLocalizedStatus(BuildContext context) {
    if (auditStatus == '0') return context.l10n.statusPendingAudit;
    if (auditStatus == '8') return context.l10n.statusAuditing;
    if (auditStatus == '9') {
      if (auditResultName.isNotEmpty) {
        return '${context.l10n.statusAudited} · $auditResultName';
      }
      return context.l10n.statusAudited;
    }
    if (auditStatusName.isNotEmpty) {
      if (auditStatusName == '待审核') return context.l10n.statusPendingAudit;
      if (auditStatusName == '审核中') return context.l10n.statusAuditing;
      if (auditStatusName == '已审核') {
        return auditResultName.isNotEmpty
            ? '${context.l10n.statusAudited} · $auditResultName'
            : context.l10n.statusAudited;
      }
      return auditStatusName;
    }
    return context.l10n.statusUnknown;
  }

  String getLocalizedDuration(BuildContext context) {
    final parts = <String>[];
    if (days > 0) parts.add(context.l10n.durationDays(days.toString()));
    if (hours > 0) parts.add(context.l10n.durationHours(hours.toString()));
    if (parts.isEmpty) return '';
    return parts.join(' ');
  }
}
