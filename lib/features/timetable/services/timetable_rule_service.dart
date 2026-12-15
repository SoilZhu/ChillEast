import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';
import 'package:chilleast_core/chilleast_core.dart' hide TimetableRule;
import '../models/timetable_rule_model.dart';
import '../services/timetable_storage.dart';
import '../services/timetable_subscription_service.dart';
import '../utils/ics_generator.dart';
import '../utils/ics_parser.dart';
import '../utils/week_parser.dart';

final timetableRuleServiceProvider =
    Provider<TimetableRuleService>((ref) => TimetableRuleService());

/// 课表规则管理与应用服务
class TimetableRuleService {
  TimetableRuleService({TimetableStorage? storage})
      : _storage = storage ?? TimetableStorage();

  final Logger _logger = Logger();
  final TimetableStorage _storage;

  /// 全局异步串行锁，防止并发修改规则或重算课表时发生文件覆写竞态
  static Future<void> _writeLock = Future<void>.value();

  Future<T> _runSerialized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _writeLock = _writeLock.catchError((_) {}).then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  /// 排序规则列表：强制自定义加课 -> 调课 -> 停课 的执行顺序，同类型保持原有相对顺序
  static List<TimetableRule> sortRules(List<TimetableRule> rules) {
    if (rules.isEmpty) return [];
    return [
      ...rules.where((r) => r.type == TimetableRuleType.customCourse),
      ...rules.where((r) => r.type == TimetableRuleType.reschedule),
      ...rules.where((r) => r.type == TimetableRuleType.suspension),
    ];
  }

  /// 获取所有已配置的规则（按强制执行顺序排序）
  Future<List<TimetableRule>> getRules() async {
    final rules = await _storage.readRules();
    return sortRules(rules);
  }

  /// 添加一条新规则并重新应用生成 ICS 与课表
  Future<void> addRule(TimetableRule rule) {
    return _runSerialized(() async {
      final rules = await _storage.readRules();
      rules.add(rule);
      final sortedRules = sortRules(rules);
      await _storage.saveRules(sortedRules);
      await _applyRulesAndRegenerateInternal();
    });
  }

  /// 根据 ID 删除一条规则并重新应用生成 ICS 与课表
  Future<void> deleteRule(String ruleId) {
    return _runSerialized(() async {
      final rules = await _storage.readRules();
      rules.removeWhere((r) => r.id == ruleId);
      await _storage.saveRules(rules);
      await _applyRulesAndRegenerateInternal();
    });
  }

  /// 清空所有规则并重新应用恢复原始课表
  Future<void> clearAllRules() {
    return _runSerialized(() async {
      await _storage.deleteRules();
      await _applyRulesAndRegenerateInternal();
    });
  }

  /// 纯函数：将规则列表应用到原始课程列表中，返回修改后的课程列表。
  /// 强制规则执行顺序：自定义加课 -> 调课 (reschedule) -> 停课 (suspension)。
  /// 即使用户先添加停课再添加调课，也强制先执行调课以确保被调课程能被正确定位与转移，再执行停课。
  List<CourseModel> applyRules(
      List<CourseModel> rawCourses, List<TimetableRule> rules) {
    if (rules.isEmpty) {
      return List<CourseModel>.from(rawCourses);
    }

    // 工作课程列表
    List<CourseModel> workingCourses = List<CourseModel>.from(rawCourses);

    // 强制先调课再停课（自定义加课 -> 调课 -> 停课）
    final sortedRules = sortRules(rules);

    for (final rule in sortedRules) {
      switch (rule.type) {
        case TimetableRuleType.customCourse:
          workingCourses = _applyCustomCourse(workingCourses, rule);
          break;
        case TimetableRuleType.reschedule:
          workingCourses = _applyReschedule(workingCourses, rule);
          break;
        case TimetableRuleType.suspension:
          workingCourses = _applySuspension(workingCourses, rule);
          break;
      }
    }

    // 压缩合并相同课程、过滤空周次课程
    return _compactCourses(workingCourses);
  }

  /// 处理停课规则
  List<CourseModel> _applySuspension(
      List<CourseModel> courses, TimetableRule rule) {
    final startWeek = rule.data['startWeek'] as int? ?? 1;
    final endWeek = rule.data['endWeek'] as int? ?? 25;
    final dayOfWeek = rule.data['dayOfWeek'] as int?;
    final startDayOfWeek = rule.data['startDayOfWeek'] as int?;
    final endDayOfWeek = rule.data['endDayOfWeek'] as int?;
    final courseName = (rule.data['courseName'] as String?)?.trim();
    final startPeriod = rule.data['startPeriod'] as int?;
    final endPeriod = rule.data['endPeriod'] as int?;

    final updated = <CourseModel>[];

    final hasRangeDays = startDayOfWeek != null || endDayOfWeek != null;
    final effStartDay = startDayOfWeek ?? dayOfWeek ?? 1;
    final effEndDay = endDayOfWeek ?? dayOfWeek ?? 7;
    final startKey = startWeek * 7 + effStartDay;
    final endKey = endWeek * 7 + effEndDay;

    for (final course in courses) {
      // 课程名称过滤
      if (courseName != null && courseName.isNotEmpty) {
        if (!course.name.toLowerCase().contains(courseName.toLowerCase())) {
          updated.add(course);
          continue;
        }
      }

      // 节次过滤
      if (startPeriod != null && endPeriod != null) {
        final overlap =
            !(course.endPeriod < startPeriod || course.startPeriod > endPeriod);
        if (!overlap) {
          updated.add(course);
          continue;
        }
      }

      // 如果是旧格式规则（未包含 startDayOfWeek/endDayOfWeek，但指定了特定的 dayOfWeek）
      if (!hasRangeDays && dayOfWeek != null && dayOfWeek > 0) {
        if (course.dayOfWeek != dayOfWeek) {
          updated.add(course);
          continue;
        }
        final weeks = WeekParser.parseWeeks(course.weeks);
        weeks.removeWhere((w) => w >= startWeek && w <= endWeek);
        if (weeks.isNotEmpty) {
          updated.add(course.copyWith(
            weeks: WeekParser.formatWeeksForCourse(weeks),
          ));
        }
        continue;
      }

      // 剔除日期范围内的周次 (course.dayOfWeek 与周次组成的连续天)
      final weeks = WeekParser.parseWeeks(course.weeks);
      weeks.removeWhere((w) {
        final currentKey = w * 7 + course.dayOfWeek;
        return currentKey >= startKey && currentKey <= endKey;
      });

      if (weeks.isNotEmpty) {
        updated.add(course.copyWith(
          weeks: WeekParser.formatWeeksForCourse(weeks),
        ));
      }
      // weeks.isEmpty 时直接不添加到 updated，表示该课在该时段完全停课
    }

    return updated;
  }

  /// 处理调休/调课规则
  List<CourseModel> _applyReschedule(
      List<CourseModel> courses, TimetableRule rule) {
    final sourceWeek = rule.data['sourceWeek'] as int;
    final sourceDayOfWeek = rule.data['sourceDayOfWeek'] as int;
    final targetWeek = rule.data['targetWeek'] as int;
    final targetDayOfWeek = rule.data['targetDayOfWeek'] as int;
    final courseName = (rule.data['courseName'] as String?)?.trim();
    final isSwap = rule.data['isSwap'] as bool? ?? false;
    final action =
        (rule.data['action'] as String?) ?? (isSwap ? 'swap' : 'move');
    final isCopy = action == 'copy';
    final effectiveIsSwap = action == 'swap' || isSwap;
    final sourceStartPeriod = rule.data['sourceStartPeriod'] as int?;
    final sourceEndPeriod = rule.data['sourceEndPeriod'] as int?;
    final targetStartPeriod = rule.data['targetStartPeriod'] as int?;
    final targetEndPeriod = rule.data['targetEndPeriod'] as int?;

    // 1. 查找源日期需要移动的课程（记录下标，避免依赖对象 identity）
    bool isSourceMatch(CourseModel c) {
      if (c.dayOfWeek != sourceDayOfWeek) return false;
      if (!WeekParser.parseWeeks(c.weeks).contains(sourceWeek)) return false;
      if (courseName != null && courseName.isNotEmpty) {
        if (!c.name.toLowerCase().contains(courseName.toLowerCase())) {
          return false;
        }
      }
      if (sourceStartPeriod != null && sourceEndPeriod != null) {
        if (c.startPeriod != sourceStartPeriod ||
            c.endPeriod != sourceEndPeriod) {
          return false;
        }
      }
      return true;
    }

    final sourceMatchedIdx = <int>{};
    for (var i = 0; i < courses.length; i++) {
      if (isSourceMatch(courses[i])) sourceMatchedIdx.add(i);
    }
    final sourceMatches = sourceMatchedIdx.map((i) => courses[i]).toList();

    _logger.i(
        'Reschedule: action:$action looking for w:$sourceWeek d:$sourceDayOfWeek c:$courseName p:$sourceStartPeriod-$sourceEndPeriod => matched ${sourceMatches.length} courses');
    if (sourceMatches.isEmpty) {
      _logger.w(
          '⚠️ Reschedule rule matched 0 courses! Source week:$sourceWeek day:$sourceDayOfWeek course:$courseName');
    }

    // 2. 若是互换模式，查找目标日期需要移动的课程
    final targetMatchedIdx = <int>{};
    if (effectiveIsSwap) {
      for (var i = 0; i < courses.length; i++) {
        final c = courses[i];
        if (c.dayOfWeek != targetDayOfWeek) continue;
        if (!WeekParser.parseWeeks(c.weeks).contains(targetWeek)) continue;
        if (courseName != null && courseName.isNotEmpty) {
          if (!c.name.toLowerCase().contains(courseName.toLowerCase())) {
            continue;
          }
        }
        targetMatchedIdx.add(i);
      }
    }
    final targetMatches = targetMatchedIdx.map((i) => courses[i]).toList();

    final updated = <CourseModel>[];

    for (var i = 0; i < courses.length; i++) {
      final course = courses[i];
      var currentCourse = course;

      // 如果是源日期的匹配课程，非复制模式下移除 sourceWeek
      if (sourceMatchedIdx.contains(i)) {
        if (!isCopy) {
          final weeks = WeekParser.parseWeeks(currentCourse.weeks);
          weeks.remove(sourceWeek);
          if (weeks.isEmpty) {
            continue; // 原时段不再有这门课
          }
          currentCourse = currentCourse.copyWith(
            weeks: WeekParser.formatWeeksForCourse(weeks),
          );
        }
      }

      // 处理目标日期原有的课：如果不是互换且源日期有课移过去，目标日期当前周被冲突课程应当被冲掉/替换
      if (!effectiveIsSwap &&
          sourceMatches.isNotEmpty &&
          currentCourse.dayOfWeek == targetDayOfWeek) {
        final weeks = WeekParser.parseWeeks(currentCourse.weeks);
        if (weeks.contains(targetWeek)) {
          // 如果是指定单门课程且指定了目标节次，只冲突同节次或同名课程
          final bool shouldReplace;
          if (targetStartPeriod != null && targetEndPeriod != null) {
            final overlap = !(currentCourse.endPeriod < targetStartPeriod ||
                currentCourse.startPeriod > targetEndPeriod);
            shouldReplace = overlap ||
                (courseName != null &&
                    courseName.isNotEmpty &&
                    currentCourse.name
                        .toLowerCase()
                        .contains(courseName.toLowerCase()));
          } else if (courseName != null && courseName.isNotEmpty) {
            shouldReplace = currentCourse.name
                .toLowerCase()
                .contains(courseName.toLowerCase());
          } else {
            // 整天替换
            shouldReplace = true;
          }

          if (shouldReplace) {
            weeks.remove(targetWeek);
            if (weeks.isEmpty) {
              continue;
            }
            currentCourse = currentCourse.copyWith(
              weeks: WeekParser.formatWeeksForCourse(weeks),
            );
          }
        }
      } else if (effectiveIsSwap && targetMatchedIdx.contains(i)) {
        // 互换模式下，目标课程移除 targetWeek
        final weeks = WeekParser.parseWeeks(currentCourse.weeks);
        weeks.remove(targetWeek);
        if (weeks.isEmpty) {
          continue;
        }
        currentCourse = currentCourse.copyWith(
          weeks: WeekParser.formatWeeksForCourse(weeks),
        );
      }

      updated.add(currentCourse);
    }

    // 3. 将源课程放置到目标日期 (targetWeek, targetDayOfWeek)
    for (final sc in sourceMatches) {
      final startP = targetStartPeriod ?? sc.startPeriod;
      final endP = targetEndPeriod ?? sc.endPeriod;
      final periodStr = '$startP-$endP';
      updated.add(CourseModel(
        id: '${sc.id}_rescheduled_to_${targetWeek}_${targetDayOfWeek}_$periodStr',
        name: sc.name,
        teacher: sc.teacher,
        classroom: sc.classroom,
        weeks: WeekParser.formatWeeksForCourse([targetWeek]),
        periods: periodStr,
        dayOfWeek: targetDayOfWeek,
        startPeriod: startP,
        endPeriod: endP,
      ));
    }

    // 4. 若为互换模式，将目标课程放置到源日期 (sourceWeek, sourceDayOfWeek)
    if (effectiveIsSwap) {
      for (final tc in targetMatches) {
        updated.add(CourseModel(
          id: '${tc.id}_rescheduled_to_${sourceWeek}_$sourceDayOfWeek',
          name: tc.name,
          teacher: tc.teacher,
          classroom: tc.classroom,
          weeks: WeekParser.formatWeeksForCourse([sourceWeek]),
          periods: tc.periods,
          dayOfWeek: sourceDayOfWeek,
          startPeriod: tc.startPeriod,
          endPeriod: tc.endPeriod,
        ));
      }
    }

    return updated;
  }

  /// 处理手动添加课程规则
  List<CourseModel> _applyCustomCourse(
      List<CourseModel> courses, TimetableRule rule) {
    final custom = rule.customCourse;
    if (custom != null) {
      final customWithFlag =
          custom.isCustom ? custom : custom.copyWith(isCustom: true);
      return [...courses, customWithFlag];
    }
    return courses;
  }

  /// 压缩整理课程：合并相同基本属性的课程周次，去重
  List<CourseModel> _compactCourses(List<CourseModel> courses) {
    final Map<String, List<CourseModel>> grouped = {};

    for (final course in courses) {
      final key =
          '${course.name}|${course.teacher}|${course.classroom}|${course.dayOfWeek}|${course.startPeriod}|${course.endPeriod}';
      grouped.putIfAbsent(key, () => []).add(course);
    }

    final result = <CourseModel>[];

    grouped.forEach((key, list) {
      final first = list.first;
      final allWeeks = <int>{};
      for (final c in list) {
        allWeeks.addAll(WeekParser.parseWeeks(c.weeks));
      }

      if (allWeeks.isNotEmpty) {
        final sortedWeeks = allWeeks.toList()..sort();
        result.add(first.copyWith(
          id: first.id,
          weeks: WeekParser.formatWeeksForCourse(sortedWeeks),
        ));
      }
    });

    return result;
  }

  /// 重新从本地原始课表应用所有规则，并覆盖保存 current_timetable.ics 和 courses.json
  ///
  /// 数据不变式：
  /// - raw_courses.json 是教务原始数据（不可变基准），仅在两种情况下写入：
  ///   1) 从教务同步全新课表时（见 YdjwxtService.syncTimetable）；
  ///   2) 历史版本升级的一次性迁移（本地无 raw 文件但有旧 courses.json 且纯净无自定义课程时）。
  /// - 严禁将包含自定义课程的 courses.json 当作 raw 写入！
  /// - 在读取或使用 raw_courses.json 时，增加防御自愈：过滤掉任何 isCustom == true 的课程，确保 raw 基准层绝对不被自定义加课规则污染。
  /// - clearAllRules 或重新应用规则时，必须始终以纯净的 raw 为输入进行计算。
  /// - 已存在的 raw 基准绝不被覆盖，避免把已应用规则的数据写回基准导致规则“没生效”或叠加错乱。
  /// - ICS 是 lossy 的派生产物（会拆散非连续周、重造 id），绝不用它作为规则计算的基准。
  static Set<String> _courseSignatureSet(List<CourseModel> courses) {
    return courses
        .map((c) =>
            '${c.name}|${c.teacher}|${c.classroom}|${c.dayOfWeek}|${c.startPeriod}|${c.endPeriod}|${c.weeks}')
        .toSet();
  }

  /// 校验当前 `courses.json` 是否与 `timetable_rules.json` 一致；
  /// 若发现不一致（例如曾因并发写或异常中断导致规则未同步落盘），自动重算并覆写落盘。
  Future<List<CourseModel>> reconcileIfNeeded(
      List<CourseModel> currentCourses) async {
    try {
      final rules = await _storage.readRules();
      if (rules.isEmpty) {
        if (currentCourses.any((c) => c.isCustom)) {
          _logger.w(
              'Detected stale custom courses without rules; regenerating timetable...');
          return await applyRulesAndRegenerate();
        }
        return currentCourses;
      }

      final rawCourses = (await _storage.readRawCourseList())
          .where((c) => !c.isCustom)
          .toList();

      if (rawCourses.isEmpty) {
        // 无本地教务课表场景：仅校验自定义加课是否缺失
        final customCourses = rules
            .where((r) => r.type == TimetableRuleType.customCourse)
            .map((r) => r.customCourse)
            .whereType<CourseModel>()
            .toList();
        if (customCourses.isNotEmpty) {
          final currentSigs = _courseSignatureSet(currentCourses);
          final expectedCustomSigs = _courseSignatureSet(
            applyRules(const [], rules),
          );
          if (currentSigs.length != expectedCustomSigs.length ||
              !currentSigs.containsAll(expectedCustomSigs)) {
            _logger.w(
                'Detected mismatch between custom rules and courses.json; regenerating...');
            return await applyRulesAndRegenerate();
          }
        }
        return currentCourses;
      }

      final expected = applyRules(rawCourses, rules);
      final currentSigs = _courseSignatureSet(currentCourses);
      final expectedSigs = _courseSignatureSet(expected);
      if (currentSigs.length != expectedSigs.length ||
          !currentSigs.containsAll(expectedSigs)) {
        _logger.w(
            'Detected mismatch between rules (${rules.length}) and courses.json; regenerating...');
        return await applyRulesAndRegenerate();
      }
      return currentCourses;
    } catch (e) {
      _logger.w('Failed to reconcile courses with rules: $e');
      return currentCourses;
    }
  }

  Future<List<CourseModel>> applyRulesAndRegenerate() {
    return _runSerialized(_applyRulesAndRegenerateInternal);
  }

  Future<List<CourseModel>> _applyRulesAndRegenerateInternal() async {
    try {
      _logger.i('Applying timetable rules and regenerating ICS...');
      // 1. 读取原始课程（不可变基准优先，增加防御自愈过滤）
      final hasRaw = await _storage.hasRawCourseList();
      List<CourseModel> rawCourses = (await _storage.readRawCourseList())
          .where((c) => !c.isCustom)
          .toList();

      if (rawCourses.isEmpty) {
        // 一次性迁移：历史版本没有 raw 文件。
        // 严禁将包含自定义课程的 courses.json 当作 raw 写入！
        final legacyCourses = await _storage.readCourseList();
        final sanitizedLegacy =
            legacyCourses.where((c) => !c.isCustom).toList();
        final existingRules = await _storage.readRules();
        final hasCustomCoursesInLegacy =
            legacyCourses.any((c) => c.isCustom);

        if (sanitizedLegacy.isNotEmpty) {
          rawCourses = sanitizedLegacy;
          // 仅当原始 courses.json 纯净无自定义课程、且本地完全没有 rules 时，才允许一次性固化为 raw
          if (!hasRaw && !hasCustomCoursesInLegacy && existingRules.isEmpty) {
            await _storage.saveRawCourseList(rawCourses);
            _logger.i(
                'Migrated pure legacy courses.json to raw baseline (${rawCourses.length} courses)');
          } else if (hasCustomCoursesInLegacy) {
            _logger.w(
                '⚠️ Legacy courses.json contains custom courses; refusing to persist as raw baseline.');
          }
        }
      }

      if (rawCourses.isEmpty) {
        // 最后兜底：从已有 ICS 日历文件解析
        final icsContent = await _storage.readTimetable();
        if (icsContent != null && icsContent.isNotEmpty) {
          final parsed = IcsParser.parse(icsContent)
              .where((c) => !c.isCustom)
              .toList();
          if (parsed.isNotEmpty) {
            rawCourses = parsed;
            final existingRules = await _storage.readRules();
            if (!hasRaw && existingRules.isEmpty) {
              await _storage.saveRawCourseList(rawCourses);
            }
          }
        }
      }

      // 确保 rawCourses 绝对无任何自定义课程污染
      rawCourses = rawCourses.where((c) => !c.isCustom).toList();

      // 2. 读取规则
      final rules = await _storage.readRules();
      _logger.i(
          'Applying ${rules.length} rules to ${rawCourses.length} raw courses...');

      // 3. 应用规则 (始终以纯净的 raw 为基准输入进行计算)
      final modifiedCourses = applyRules(rawCourses, rules);

      // 4. 读取开学周一（元数据 > 手动设置 > 猜测）
      final firstWeekMonday = await _storage.resolveFirstWeekMonday();

      // 5. 生成 ICS 并保存
      final icsContent =
          IcsGenerator.generate(modifiedCourses, firstWeekMonday);
      await _storage.saveTimetable(icsContent);
      await _storage.saveCourseList(modifiedCourses);

      // 若开启了课表云端订阅，自动将调停后的最新课表同步至云端
      try {
        final subService = TimetableSubscriptionService(storage: _storage);
        if (await subService.isEnabled()) {
          unawaited(subService.uploadTimetable(icsContent: icsContent));
        }
      } catch (_) {}

      _logger.i(
          'Timetable regenerated with ${modifiedCourses.length} courses (rules count: ${rules.length})');
      return modifiedCourses;
    } catch (e) {
      _logger.e('Failed to apply rules and regenerate timetable: $e');
      rethrow;
    }
  }
}
