import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/utils/l10n_extension.dart';
import '../providers/leave_apply_provider.dart';
import '../services/leave_service.dart';
import '../widgets/leave_apply_form_fields.dart';

/// 请假申请填单页
/// 字段与校验对照请假 HAR 填单页脚本（sfvalidation + beforeSubmit）。
class LeaveApplyScreen extends ConsumerStatefulWidget {
  const LeaveApplyScreen({super.key});

  @override
  ConsumerState<LeaveApplyScreen> createState() => _LeaveApplyScreenState();
}

class _LeaveApplyScreenState extends ConsumerState<LeaveApplyScreen> {
  final _reasonController = TextEditingController();
  final _contactController = TextEditingController();
  final _phoneController = TextEditingController();
  final _companionsController = TextEditingController();
  final _addressController = TextEditingController();
  final _remarkController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    _contactController.dispose();
    _phoneController.dispose();
    _companionsController.dispose();
    _addressController.dispose();
    _remarkController.dispose();
    super.dispose();
  }

  String _getErrorMessage(Object e) {
    if (e is LeaveException) {
      if (e.message.contains('统一认证已过期')) return context.l10n.ssoExpiredRelogin;
      if (e.message.contains('登录已失效')) {
        return context.l10n.studentSystemSessionExpired;
      }
      return e.message;
    }
    return context.l10n.loadFailedCheckNetwork;
  }

  Future<void> _pickDateTime(bool isStart, LeaveApplyState state) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final lastDay = now.add(const Duration(days: 365));
    final startDt = LeaveApplyNotifier.parseDateTime(state.startTime);
    final first = isStart ? today : (startDt ?? today);
    var initial = (isStart
            ? LeaveApplyNotifier.parseDateTime(state.startTime)
            : LeaveApplyNotifier.parseDateTime(state.endTime)) ??
        (isStart ? now : (startDt ?? now));
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(lastDay)) initial = lastDay;

    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: lastDay,
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (time == null || !mounted) return;

    final picked =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    await ref
        .read(leaveApplyProvider.notifier)
        .updatePickedDateTime(isStart: isStart, picked: picked);
  }

  String _durationText(LeaveApplyState state) {
    final days = state.days.trim();
    final hours = state.hours.trim();
    if (days.isEmpty && hours.isEmpty) {
      return context.l10n.selectTimeAutoCalculateDuration;
    }
    final d = days.isEmpty ? '0' : days;
    final h = hours.isEmpty ? '0' : hours;
    return '${context.l10n.durationDays(d)} ${context.l10n.durationHours(h)}';
  }

  String? _validate(LeaveApplyState state) {
    if (state.typeId == null || state.typeId!.isEmpty) {
      return context.l10n.pleaseSelectLeaveType;
    }
    if (state.startTime == null) return context.l10n.pleaseSelectStartTime;
    if (state.endTime == null) return context.l10n.pleaseSelectEndTime;
    final start = LeaveApplyNotifier.parseDateTime(state.startTime);
    final end = LeaveApplyNotifier.parseDateTime(state.endTime);
    if (start == null || end == null) {
      return context.l10n.timeFormatErrorReselect;
    }
    if (!end.isAfter(start)) return context.l10n.endTimeMustBeAfterStartTime;
    final days = state.days.trim();
    final hours = state.hours.trim();
    if (days.isEmpty && hours.isEmpty) {
      return context.l10n.durationCalculateFailedReselect;
    }
    final dayInt = int.tryParse(days.isEmpty ? '0' : days);
    final hourInt = int.tryParse(hours.isEmpty ? '0' : hours);
    if (dayInt == null || hourInt == null) {
      return context.l10n.durationMustBeInteger;
    }
    if (dayInt < 0 || hourInt < 0 || hourInt > 23) {
      return context.l10n.pleaseEnterValidDuration;
    }
    if (_reasonController.text.trim().isEmpty) {
      return context.l10n.pleaseFillLeaveReason;
    }
    if (_contactController.text.trim().isEmpty) {
      return context.l10n.pleaseFillEmergencyContact;
    }
    final phone = _phoneController.text.trim();
    if (phone.isEmpty) return context.l10n.pleaseFillEmergencyContactPhone;
    if (!RegExp(r'^1\d{10}$').hasMatch(phone)) {
      return context.l10n.invalidEmergencyContactPhone;
    }
    if (state.leaveSchool) {
      if (state.provinceId == null) {
        return context.l10n.pleaseSelectLeaveDestination;
      }
      if (_addressController.text.trim().isEmpty) {
        return context.l10n.pleaseFillDetailedAddress;
      }
      if (_remarkController.text.trim().isEmpty) {
        return context.l10n.pleaseFillRemark;
      }
    }
    return null;
  }

  Future<void> _pickAttachment() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1920,
      imageQuality: 85,
    );
    if (file == null || !mounted) return;
    ref.read(leaveApplyProvider.notifier).setAttachment(file.path, file.name);
  }

  Future<void> _submit() async {
    final notifier = ref.read(leaveApplyProvider.notifier);
    if (ref.read(leaveApplyProvider).submitting) return;
    notifier.setSubmitting(true);
    try {
      await notifier.ensureDurationCalculated();
      if (!mounted) return;

      final currentState = ref.read(leaveApplyProvider);
      final error = _validate(currentState);
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error), behavior: SnackBarBehavior.floating),
        );
        return;
      }

      await notifier.submit(
        reason: _reasonController.text,
        contact: _contactController.text,
        phone: _phoneController.text,
        companions: _companionsController.text,
        address: _addressController.text,
        remark: _remarkController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(context.l10n.submitSuccess),
            behavior: SnackBarBehavior.floating),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              e is LeaveException ? e.message : context.l10n.submitFailedRetry),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) notifier.setSubmitting(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final state = ref.watch(leaveApplyProvider);
    final notifier = ref.read(leaveApplyProvider.notifier);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(context.l10n.leaveApplication),
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: theme.scaffoldBackgroundColor,
        foregroundColor: isDark ? Colors.white : Colors.black87,
        elevation: 0,
      ),
      body: state.loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF09C489)),
            )
          : state.loadError != null && state.types.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_getErrorMessage(state.loadError!)),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: notifier.load,
                          child: Text(context.l10n.retry),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    LeaveFieldLabel(context.l10n.leaveType, required: true),
                    DropdownButtonFormField<String>(
                      initialValue: state.typeId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        filled: false,
                        border: OutlineInputBorder(),
                      ),
                      items: state.types
                          .map((t) => DropdownMenuItem(
                              value: t.id, child: Text(t.name)))
                          .toList(),
                      onChanged: notifier.setTypeId,
                    ),
                    const SizedBox(height: 20),
                    LeaveFieldLabel(context.l10n.startTime, required: true),
                    LeaveDateField(
                      value: state.startTime,
                      onTap: () => _pickDateTime(true, state),
                    ),
                    const SizedBox(height: 20),
                    LeaveFieldLabel(context.l10n.endTime, required: true),
                    LeaveDateField(
                      value: state.endTime,
                      onTap: () => _pickDateTime(false, state),
                    ),
                    const SizedBox(height: 20),
                    LeaveFieldLabel(
                      context.l10n.leaveDuration,
                      required: true,
                      suffix: state.calculating
                          ? context.l10n.calculatingDuration
                          : '',
                    ),
                    Text(
                      _durationText(state),
                      style: TextStyle(
                        fontSize: 15,
                        color: isDark ? Colors.white : const Color(0xFF222222),
                      ),
                    ),
                    const SizedBox(height: 20),
                    LeaveFieldLabel(context.l10n.leaveReason, required: true),
                    TextField(
                      controller: _reasonController,
                      maxLines: 3,
                      minLines: 3,
                      decoration: InputDecoration(
                        hintText: context.l10n.pleaseEnter,
                        filled: false,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 20),
                    LeaveFieldLabel(context.l10n.emergencyContact,
                        required: true),
                    TextField(
                      controller: _contactController,
                      decoration: InputDecoration(
                        hintText: context.l10n.pleaseEnter,
                        filled: false,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 20),
                    LeaveFieldLabel(context.l10n.emergencyContactPhone,
                        required: true),
                    TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9]'))
                      ],
                      decoration: InputDecoration(
                        hintText: context.l10n.pleaseEnter11DigitPhone,
                        filled: false,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 20),
                    LeaveFieldLabel(context.l10n.accompanyingPersons),
                    TextField(
                      controller: _companionsController,
                      decoration: InputDecoration(
                        hintText: context.l10n.optional,
                        filled: false,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      value: state.leaveSchool,
                      onChanged: notifier.setLeaveSchool,
                      title: Text(context.l10n.leaveCampus,
                          style: const TextStyle(fontSize: 15)),
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: const Color(0xFF09C489),
                    ),
                    if (state.leaveSchool)
                      LeaveRegionSection(
                        regions: state.regions,
                        cities: state.cities,
                        counties: state.counties,
                        provinceId: state.provinceId,
                        cityId: state.cityId,
                        countyId: state.countyId,
                        backDorm: state.backDorm,
                        addressController: _addressController,
                        remarkController: _remarkController,
                        onProvinceChanged: notifier.setProvince,
                        onCityChanged: notifier.setCity,
                        onCountyChanged: notifier.setCounty,
                        onBackDormChanged: notifier.setBackDorm,
                      ),
                    SwitchListTile(
                      value: state.outCity,
                      onChanged: notifier.setOutCity,
                      title: Text(context.l10n.leaveCity,
                          style: const TextStyle(fontSize: 15)),
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: const Color(0xFF09C489),
                    ),
                    SwitchListTile(
                      value: state.outProvince,
                      onChanged: notifier.setOutProvince,
                      title: Text(context.l10n.leaveProvince,
                          style: const TextStyle(fontSize: 15)),
                      contentPadding: EdgeInsets.zero,
                      activeThumbColor: const Color(0xFF09C489),
                    ),
                    LeaveAttachmentField(
                      attachmentPath: state.attachmentPath,
                      attachmentName: state.attachmentName,
                      onPick: _pickAttachment,
                      onRemove: notifier.clearAttachment,
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        onPressed: state.submitting ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF09C489),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 28, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: state.submitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(context.l10n.submit,
                                style: const TextStyle(fontSize: 15)),
                      ),
                    ),
                  ],
                ),
    );
  }
}
