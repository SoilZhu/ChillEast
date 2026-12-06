import 'dart:convert';

import 'package:ChillEast/features/timetable/utils/course_color_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    CourseColorUtils.resetForTest();
  });

  test('calling getColorForCourse before init does not overwrite persisted colors',
      () async {
    final savedColor = CourseColorUtils.materialColorItems[4].color;
    SharedPreferences.setMockInitialValues({
      'custom_course_colors': jsonEncode({
        '高等数学': savedColor.toARGB32(),
      }),
    });

    // Uninitialized lookup (e.g. cold start before TimetableScreen opens)
    // must not overwrite persisted colors in SharedPreferences.
    final tempColor = CourseColorUtils.getColorForCourse('大学英语');
    expect(tempColor, isA<Color>());

    await CourseColorUtils.init();
    expect(
      CourseColorUtils.getColorForCourse('高等数学').toARGB32(),
      savedColor.toARGB32(),
    );
  });

  test('syncCourses with partial course list preserves other persisted colors',
      () async {
    await CourseColorUtils.init();
    CourseColorUtils.syncCourses(['高等数学', '大学英语', '线性代数']);

    final mathColor = CourseColorUtils.getColorForCourse('高等数学');
    final englishColor = CourseColorUtils.getColorForCourse('大学英语');
    final linearColor = CourseColorUtils.getColorForCourse('线性代数');

    // Simulate syncing only today's course + a brand-new course.
    CourseColorUtils.syncCourses(['高等数学', '计算机组成原理']);

    final csColor = CourseColorUtils.getColorForCourse('计算机组成原理');
    expect(csColor.toARGB32(), isNot(englishColor.toARGB32()));
    expect(csColor.toARGB32(), isNot(linearColor.toARGB32()));
    expect(
      CourseColorUtils.getColorForCourse('高等数学').toARGB32(),
      mathColor.toARGB32(),
    );
    expect(
      CourseColorUtils.getColorForCourse('大学英语').toARGB32(),
      englishColor.toARGB32(),
    );
    expect(
      CourseColorUtils.getColorForCourse('线性代数').toARGB32(),
      linearColor.toARGB32(),
    );
  });
}
