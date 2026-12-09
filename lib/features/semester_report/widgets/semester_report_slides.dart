import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/semester_report_models.dart';

/// 源于课表 `CourseColorUtils.defaultPaletteOrder` 的高对比纯色色板。
class SemesterReportPalette {
  const SemesterReportPalette._();

  static const Color indigo = Color(0xFF303F9F);
  static const Color blue = Color(0xFF1976D2);
  static const Color deepOrange = Color(0xFFE64A19);
  static const Color teal = Color(0xFF00796B);
  static const Color pink = Color(0xFFC2185B);
  static const Color deepPurple = Color(0xFF512DA8);
  static const Color green = Color(0xFF388E3C);
  static const Color cyan = Color(0xFF0097A7);
  static const Color posterFallback = Color(0xFF0C382C);
}

/// 统一左对齐白字加粗大数字排版组件。
class ReportBigMetric extends StatelessWidget {
  final String value;
  final String unit;
  final String? subtitle;
  final double fontSize;

  const ReportBigMetric({
    super.key,
    required this.value,
    this.unit = '',
    this.subtitle,
    this.fontSize = 72,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: Text(
                value,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w900,
                  height: 1.0,
                  letterSpacing: -2.0,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (unit.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                unit,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            subtitle!,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 16,
              fontWeight: FontWeight.w500,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }
}

/// 单页纯色故事卡片外壳。
class ReportStorySlide extends StatelessWidget {
  final Color backgroundColor;
  final String? eyebrow;
  final String title;
  final Widget body;
  final String? footnote;

  const ReportStorySlide({
    super.key,
    required this.backgroundColor,
    this.eyebrow,
    required this.title,
    required this.body,
    this.footnote,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: backgroundColor,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 72, 28, 88),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null && eyebrow!.isNotEmpty) ...[
                Text(
                  eyebrow!,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                ),
              ),
              const Spacer(),
              body,
              const Spacer(flex: 2),
              if (footnote != null && footnote!.isNotEmpty)
                Text(
                  footnote!,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    height: 1.5,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 最后一页：用于渲染并导出高清长截图的固定背景长海报。
class SemesterReportLongPoster extends StatelessWidget {
  final SemesterReportData data;
  final String? displayName;
  final bool showEditButton;
  final VoidCallback? onEditName;

  const SemesterReportLongPoster({
    super.key,
    required this.data,
    this.displayName,
    this.showEditButton = false,
    this.onEditName,
  });

  @override
  Widget build(BuildContext context) {
    final isZh = Localizations.localeOf(context).languageCode.startsWith('zh');
    final brandName = isZh ? '自在东湖' : 'ChillEast';
    final course = data.courseStats;
    final tx = data.transactionStats;
    final repair = data.repairStats;
    final library = data.libraryStats;
    final homework = data.homeworkStats;
    final notice = data.noticeStats;

    final resolvedName = (displayName ?? data.studentName ?? '').trim();
    final posterTitle = resolvedName.isEmpty || resolvedName == '我'
        ? '我的学期回顾'
        : '$resolvedName的学期回顾';

    return Container(
      width: 420,
      color: SemesterReportPalette.posterFallback,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/semester_report_bg.webp',
              fit: BoxFit.cover,
              alignment: Alignment.bottomLeft,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
          Text(
            data.semesterLabel,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  posterTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    height: 1.15,
                  ),
                ),
              ),
              if (showEditButton && onEditName != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  onPressed: onEditName,
                  tooltip: '修改名字',
                  padding: const EdgeInsets.all(6),
                  constraints: const BoxConstraints(),
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 20,
                    color: Colors.white.withValues(alpha: 0.78),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '截至第 ${data.currentWeek} 周',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (course != null) ...[
            _posterDivider(),
            _sectionLabel('课堂总计'),
            const SizedBox(height: 8),
            ReportBigMetric(
              value: '${course.totalPeriods}',
              unit: '节课',
              fontSize: 64,
              subtitle:
                  '累计 ${course.totalHours.toStringAsFixed(1)} 小时'
                  '${course.topClassroom != null ? ' · 最常去 ${course.topClassroom}' : ''}',
            ),
            const SizedBox(height: 24),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _compactStat(
                    label: '早八',
                    value: '${course.earlyEightCount}',
                    unit: '次',
                  ),
                ),
                Expanded(
                  child: _compactStat(
                    label: '晚课',
                    value: '${course.eveningClassCount}',
                    unit: '次',
                  ),
                ),
                Expanded(
                  child: _compactStat(
                    label: '周末上课',
                    value: '${course.weekendClassCount}',
                    unit: '次',
                  ),
                ),
              ],
            ),
          ],
          if (tx != null) ...[
            _posterDivider(),
            _sectionLabel('校园卡消费'),
            const SizedBox(height: 8),
            ReportBigMetric(
              value: tx.totalConsumeAmount.toStringAsFixed(2),
              unit: '元',
              fontSize: 56,
              subtitle:
                  '一共刷卡 ${tx.consumeCount} 次'
                  '${tx.topMerchant != null ? ' · 最偏爱 ${tx.topMerchant}（${tx.topMerchantCount} 次）' : ''}'
                  '${tx.latestConsumeTime != null ? '\n最晚一笔消费在 ${tx.latestConsumeTime}' : ''}',
            ),
          ],
          if (repair != null) ...[
            _posterDivider(),
            _sectionLabel('后勤报修'),
            const SizedBox(height: 8),
            ReportBigMetric(
              value: '${repair.repairCount}',
              unit: '次',
              fontSize: 56,
              subtitle: repair.repairCount == 0
                  ? '本学期设施顺顺利利，零报修'
                  : (repair.topCategory != null
                      ? '最常报修：${repair.topCategory}'
                      : '每一次报修都记录了生活日常'),
            ),
          ],
          if (library != null) ...[
            _posterDivider(),
            _sectionLabel('图书馆足迹'),
            const SizedBox(height: 8),
            ReportBigMetric(
              value: '${library.reserveCount}',
              unit: '次',
              fontSize: 56,
              subtitle: '累计泡馆 ${library.totalHours.toStringAsFixed(1)} 小时',
            ),
          ],
          if (homework != null || notice != null) ...[
            _posterDivider(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (homework != null)
                  Expanded(
                    child: _compactStat(
                      label: '完成作业',
                      value: '${homework.completedCount}',
                      unit: '项',
                    ),
                  ),
                if (notice != null)
                  Expanded(
                    child: _compactStat(
                      label: '收到通知',
                      value: '${notice.totalCount}',
                      unit: '条',
                    ),
                  ),
              ],
            ),
          ],
          _posterDivider(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      brandName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isZh
                          ? '浏览器打开「chilleast.soilzhu.su」\n下载湘农专属 App 查看你的学期回顾'
                          : 'Visit chilleast.soilzhu.su\nto download ChillEast and view your review',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              SvgPicture.asset(
                'assets/images/semester_report_qr.svg',
                width: 68,
                height: 68,
              ),
            ],
          ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _posterDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 22),
      child: Container(
        height: 1,
        color: Colors.white.withValues(alpha: 0.22),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.78),
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.0,
      ),
    );
  }

  Widget _compactStat({
    required String label,
    required String value,
    required String unit,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.78),
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.w900,
                height: 1.0,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 3),
            Text(
              unit,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
