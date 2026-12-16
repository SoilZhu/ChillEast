import 'dart:convert';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/adapters/host_ports_adapters.dart';

const String _cachedStudentProfileKey = 'cached_student_profile_v1';
const String _hideAcademicInfoKey = 'profile_hide_academic_info_v1';
const String _hideDormitoryInfoKey = 'profile_hide_dormitory_info_v1';

/// Reads the persisted visibility preferences for profile sections.
final personalInfoVisibilityReaderProvider =
    Provider<Future<({bool hideAcademic, bool hideDormitory})> Function()>(
        (ref) {
  return () async {
    final prefs = await SharedPreferences.getInstance();
    return (
      hideAcademic: prefs.getBool(_hideAcademicInfoKey) ?? false,
      hideDormitory: prefs.getBool(_hideDormitoryInfoKey) ?? false,
    );
  };
});

/// Persists the visibility preferences for profile sections.
final personalInfoVisibilityWriterProvider = Provider<
    Future<void> Function({
      required bool hideAcademic,
      required bool hideDormitory,
    })>((ref) {
  return ({
    required bool hideAcademic,
    required bool hideDormitory,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hideAcademicInfoKey, hideAcademic);
    await prefs.setBool(_hideDormitoryInfoKey, hideDormitory);
  };
});

/// Reads the locally cached student profile, if available.
final studentProfileCachedReaderProvider =
    Provider<Future<StudentProfile?> Function()>((ref) {
  return () async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cachedStudentProfileKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return StudentProfile.fromJson(decoded);
      }
      if (decoded is Map) {
        return StudentProfile.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      return null;
    }
    return null;
  };
});

/// Persists the student profile locally.
final studentProfileCacheWriterProvider =
    Provider<Future<void> Function(StudentProfile profile)>((ref) {
  return (StudentProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cachedStudentProfileKey,
      jsonEncode(profile.toJson()),
    );
  };
});

/// Clears the locally cached student profile.
final studentProfileCacheClearerProvider =
    Provider<Future<void> Function()>((ref) {
  return () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cachedStudentProfileKey);
  };
});

/// Fetches the current student's non-sensitive academic profile.
final studentProfileFetcherProvider =
    Provider<Future<StudentProfile> Function()>((ref) {
  final gateway = ref.watch(campusApiProvider).studentProfile;
  return gateway.fetchStudentProfile;
});

/// Reads cached dormitory info for instant first-frame rendering.
final dormitoryInfoCachedReaderProvider =
    Provider<Future<DormitoryInfo?> Function()>((ref) {
  final gateway = ref.watch(campusApiProvider).dormitory;
  return gateway.getCachedDormitoryInfo;
});

/// Fetches dormitory info from the upstream gateway.
final dormitoryInfoFetcherProvider =
    Provider<Future<DormitoryInfo> Function({bool forceRefresh})>((ref) {
  final gateway = ref.watch(campusApiProvider).dormitory;
  return ({bool forceRefresh = false}) =>
      gateway.fetchDormitoryInfo(forceRefresh: forceRefresh);
});
