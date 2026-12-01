import '../utils/semester_utils.dart';

/// Parsed exam detail page timing and student metadata.
class ExamDetailInfo {
  ExamDetailInfo({
    DateTime? startTime,
    DateTime? displayTime,
    this.endTime,
    this.allTimes = const [],
    this.rawTimeStrs = const [],
    this.studentName,
    this.studentId,
  })  : assert(
          startTime != null || displayTime != null,
          'Either startTime or displayTime must be provided',
        ),
        startTime = (startTime ?? displayTime)!;

  final DateTime startTime;
  final DateTime? endTime;
  final List<DateTime> allTimes;
  final List<String> rawTimeStrs;
  final String? studentName;
  final String? studentId;

  DateTime get displayTime => startTime;
}

/// Chaoxing exam schedule item model.
class ExamScheduleModel {
  ExamScheduleModel({
    required this.id,
    required this.title,
    this.courseName = '',
    this.time,
    this.endTime,
    this.allTimes = const [],
    this.rawTimeStrs = const [],
    this.detailUrl = '',
    this.status = '',
    this.isManual = false,
    this.location,
    this.remarks,
    this.studentName,
    this.studentId,
    this.createdAt,
  });

  final String id;
  final String title;
  final String courseName;
  final DateTime? time;
  final DateTime? endTime;
  final List<DateTime> allTimes;
  final List<String> rawTimeStrs;
  final String detailUrl;
  final String status;
  final bool isManual;
  final String? location;
  final String? remarks;
  final String? studentName;
  final String? studentId;
  final DateTime? createdAt;

  DateTime? get startTime => time;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'courseName': courseName,
        'time': time?.toIso8601String(),
        'endTime': endTime?.toIso8601String(),
        'allTimes': allTimes.map((t) => t.toIso8601String()).toList(),
        'rawTimeStrs': rawTimeStrs,
        'detailUrl': detailUrl,
        'status': status,
        'isManual': isManual,
        'location': location,
        'remarks': remarks,
        'studentName': studentName,
        'studentId': studentId,
        'createdAt': createdAt?.toIso8601String(),
      };

  factory ExamScheduleModel.fromJson(Map<String, dynamic> json) {
    final rawTime = json['time'] ?? json['startTime'];
    return ExamScheduleModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      courseName: json['courseName']?.toString() ?? '',
      time: rawTime != null ? DateTime.tryParse(rawTime.toString()) : null,
      endTime: json['endTime'] != null
          ? DateTime.tryParse(json['endTime'].toString())
          : null,
      allTimes: (json['allTimes'] as List<dynamic>?)
              ?.map((t) => DateTime.tryParse(t.toString()))
              .whereType<DateTime>()
              .toList() ??
          [],
      rawTimeStrs: (json['rawTimeStrs'] as List<dynamic>?)
              ?.map((s) => s.toString())
              .toList() ??
          [],
      detailUrl: json['detailUrl']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      isManual: json['isManual'] == true,
      location: json['location']?.toString(),
      remarks: json['remarks']?.toString(),
      studentName: json['studentName']?.toString(),
      studentId: json['studentId']?.toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }

  ExamScheduleModel copyWith({
    String? id,
    String? title,
    String? courseName,
    DateTime? time,
    DateTime? endTime,
    List<DateTime>? allTimes,
    List<String>? rawTimeStrs,
    String? detailUrl,
    String? status,
    bool? isManual,
    String? location,
    String? remarks,
    String? studentName,
    String? studentId,
    DateTime? createdAt,
  }) {
    return ExamScheduleModel(
      id: id ?? this.id,
      title: title ?? this.title,
      courseName: courseName ?? this.courseName,
      time: time ?? this.time,
      endTime: endTime ?? this.endTime,
      allTimes: allTimes ?? this.allTimes,
      rawTimeStrs: rawTimeStrs ?? this.rawTimeStrs,
      detailUrl: detailUrl ?? this.detailUrl,
      status: status ?? this.status,
      isManual: isManual ?? this.isManual,
      location: location ?? this.location,
      remarks: remarks ?? this.remarks,
      studentName: studentName ?? this.studentName,
      studentId: studentId ?? this.studentId,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Compares two exams by start time (null times sort last).
  static int compareTime(ExamScheduleModel a, ExamScheduleModel b) {
    if (a.time == null && b.time == null) return 0;
    if (a.time == null) return 1;
    if (b.time == null) return -1;
    return a.time!.compareTo(b.time!);
  }

  /// Whether this exam belongs to the current semester.
  bool isCurrentSemester({DateTime? firstWeekMonday, DateTime? referenceTime}) {
    if (time == null) return true;
    return SemesterUtils.isCurrentSemester(
      time!,
      firstWeekMonday: firstWeekMonday,
      referenceTime: referenceTime,
    );
  }
}
