import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/leave_service.dart';

class LeaveApplyState {
  final bool loading;
  final Object? loadError;
  final bool submitting;
  final bool calculating;

  final List<LeaveDictItem> types;
  final String? typeId;
  final List<RegionNode> regions;

  final String? startTime;
  final String? endTime;
  final String days;
  final String hours;

  final bool leaveSchool;
  final bool backDorm;
  final bool outCity;
  final bool outProvince;

  final String? provinceId;
  final String? cityId;
  final String? countyId;

  final String? attachmentPath;
  final String? attachmentName;

  const LeaveApplyState({
    this.loading = true,
    this.loadError,
    this.submitting = false,
    this.calculating = false,
    this.types = const [],
    this.typeId,
    this.regions = const [],
    this.startTime,
    this.endTime,
    this.days = '',
    this.hours = '',
    this.leaveSchool = false,
    this.backDorm = false,
    this.outCity = false,
    this.outProvince = false,
    this.provinceId,
    this.cityId,
    this.countyId,
    this.attachmentPath,
    this.attachmentName,
  });

  List<RegionNode> get cities {
    if (provinceId == null) return const [];
    for (final p in regions) {
      if (p.id == provinceId) return p.children;
    }
    return const [];
  }

  List<RegionNode> get counties {
    if (cityId == null) return const [];
    for (final c in cities) {
      if (c.id == cityId) return c.children;
    }
    return const [];
  }

  static const _unset = Object();

  LeaveApplyState copyWith({
    bool? loading,
    Object? loadError = _unset,
    bool? submitting,
    bool? calculating,
    List<LeaveDictItem>? types,
    Object? typeId = _unset,
    List<RegionNode>? regions,
    Object? startTime = _unset,
    Object? endTime = _unset,
    String? days,
    String? hours,
    bool? leaveSchool,
    bool? backDorm,
    bool? outCity,
    bool? outProvince,
    Object? provinceId = _unset,
    Object? cityId = _unset,
    Object? countyId = _unset,
    Object? attachmentPath = _unset,
    Object? attachmentName = _unset,
  }) {
    return LeaveApplyState(
      loading: loading ?? this.loading,
      loadError: loadError == _unset ? this.loadError : loadError,
      submitting: submitting ?? this.submitting,
      calculating: calculating ?? this.calculating,
      types: types ?? this.types,
      typeId: typeId == _unset ? this.typeId : typeId as String?,
      regions: regions ?? this.regions,
      startTime: startTime == _unset ? this.startTime : startTime as String?,
      endTime: endTime == _unset ? this.endTime : endTime as String?,
      days: days ?? this.days,
      hours: hours ?? this.hours,
      leaveSchool: leaveSchool ?? this.leaveSchool,
      backDorm: backDorm ?? this.backDorm,
      outCity: outCity ?? this.outCity,
      outProvince: outProvince ?? this.outProvince,
      provinceId:
          provinceId == _unset ? this.provinceId : provinceId as String?,
      cityId: cityId == _unset ? this.cityId : cityId as String?,
      countyId: countyId == _unset ? this.countyId : countyId as String?,
      attachmentPath: attachmentPath == _unset
          ? this.attachmentPath
          : attachmentPath as String?,
      attachmentName: attachmentName == _unset
          ? this.attachmentName
          : attachmentName as String?,
    );
  }
}

final leaveApplyProvider =
    NotifierProvider.autoDispose<LeaveApplyNotifier, LeaveApplyState>(
  LeaveApplyNotifier.new,
);

class LeaveApplyNotifier extends AutoDisposeNotifier<LeaveApplyState> {
  @override
  LeaveApplyState build() {
    Future.microtask(load);
    return const LeaveApplyState();
  }

  Future<void> load() async {
    state = state.copyWith(loading: true, loadError: null);
    try {
      final service = ref.read(leaveServiceProvider);
      final results = await Future.wait([
        service.fetchTypes(),
        service.fetchRegions(),
      ]);
      final types = results[0] as List<LeaveDictItem>;
      state = state.copyWith(
        loading: false,
        types: types,
        typeId: types.isNotEmpty ? types.first.id : null,
        regions: results[1] as List<RegionNode>,
      );
    } catch (e) {
      state = state.copyWith(loading: false, loadError: e);
    }
  }

  void setTypeId(String? value) => state = state.copyWith(typeId: value);

  void setLeaveSchool(bool value) => state = state.copyWith(leaveSchool: value);

  void setBackDorm(bool value) => state = state.copyWith(backDorm: value);

  void setOutCity(bool value) => state = state.copyWith(outCity: value);

  void setOutProvince(bool value) => state = state.copyWith(outProvince: value);

  void setProvince(String? value) {
    state = state.copyWith(
      provinceId: value,
      cityId: null,
      countyId: null,
    );
  }

  void setCity(String? value) {
    state = state.copyWith(
      cityId: value,
      countyId: null,
    );
  }

  void setCounty(String? value) => state = state.copyWith(countyId: value);

  void setAttachment(String path, String name) {
    state = state.copyWith(attachmentPath: path, attachmentName: name);
  }

  void clearAttachment() {
    state = state.copyWith(attachmentPath: null, attachmentName: null);
  }

  static DateTime? parseDateTime(String? value) {
    if (value == null) return null;
    try {
      return DateTime.parse(value.replaceFirst(' ', 'T'));
    } catch (_) {
      return null;
    }
  }

  static String formatDateTime(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  Future<void> updatePickedDateTime({
    required bool isStart,
    required DateTime picked,
  }) async {
    final formatted = formatDateTime(picked);
    if (isStart) {
      final endDt = parseDateTime(state.endTime);
      if (endDt != null && !endDt.isAfter(picked)) {
        state = state.copyWith(
          startTime: formatted,
          endTime: null,
          days: '',
          hours: '',
        );
      } else {
        state = state.copyWith(startTime: formatted);
      }
    } else {
      state = state.copyWith(endTime: formatted);
    }
    await autoCalculate();
  }

  Future<void> autoCalculate() async {
    final start = state.startTime;
    final end = state.endTime;
    if (start == null || end == null || state.calculating) return;
    state = state.copyWith(calculating: true);
    try {
      final duration =
          await ref.read(leaveServiceProvider).calculate(start, end);
      state = state.copyWith(
        days: duration.days.toString(),
        hours: duration.hours.toString(),
      );
    } catch (_) {
      // 试算失败不打断填写，提交时再校验
    } finally {
      state = state.copyWith(calculating: false);
    }
  }

  Future<void> ensureDurationCalculated() async {
    if (state.startTime != null &&
        state.endTime != null &&
        state.days.trim().isEmpty &&
        state.hours.trim().isEmpty) {
      try {
        final duration = await ref
            .read(leaveServiceProvider)
            .calculate(state.startTime!, state.endTime!);
        state = state.copyWith(
          days: duration.days.toString(),
          hours: duration.hours.toString(),
        );
      } catch (_) {}
    }
  }

  void setSubmitting(bool value) => state = state.copyWith(submitting: value);

  Future<void> submit({
    required String reason,
    required String contact,
    required String phone,
    required String companions,
    required String address,
    required String remark,
  }) async {
    final typeName = state.types
        .firstWhere(
          (t) => t.id == state.typeId,
          orElse: () => LeaveDictItem(id: state.typeId!, name: ''),
        )
        .name;

    String regionId = '';
    String regionName = '';
    if (state.leaveSchool) {
      final province = state.regions.where((e) => e.id == state.provinceId);
      final city = state.cities.where((e) => e.id == state.cityId);
      final county = state.counties.where((e) => e.id == state.countyId);
      if (county.isNotEmpty) {
        regionId = county.first.id;
        regionName = county.first.name;
      } else if (city.isNotEmpty) {
        regionId = city.first.id;
        regionName = city.first.name;
      } else if (province.isNotEmpty) {
        regionId = province.first.id;
        regionName = province.first.name;
      }
    }

    final daysVal = state.days.trim().isEmpty ? '0' : state.days.trim();
    final hoursVal = state.hours.trim().isEmpty ? '0' : state.hours.trim();

    final fields = <String, String>{
      'qjlxM.dm': state.typeId!,
      'qjlx': typeName,
      'kssj': state.startTime!,
      'jssj': state.endTime!,
      'ts': daysVal,
      'jsTs': daysVal,
      'hour': hoursVal,
      'jsHour': hoursVal,
      'qjsy': reason.trim(),
      'lxr': contact.trim(),
      'lxrdh': phone.trim(),
      'txry': companions.trim(),
      'lxInd': state.leaveSchool ? '1' : '0',
      'lxqx.dm': regionId,
      'lxqx1': regionName,
      'lxMdd': address.trim(),
      'huisusheInd': state.backDorm ? '1' : '0',
      'lxBz': remark.trim(),
      'chushiInd': state.outCity ? '1' : '0',
      'chushengInd': state.outProvince ? '1' : '0',
      'pathFile': '',
      'qjLocation': '',
      'qjLocationZb': '',
      'operationType': 'Create',
      'id': '',
    };

    await ref.read(leaveServiceProvider).submit(
          fields: fields,
          attachmentPath: state.attachmentPath,
        );
  }
}
