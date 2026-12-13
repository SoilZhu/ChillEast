import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/file_export_helper.dart';
import '../../../core/state/auth_state.dart';
import '../models/semester_report_models.dart';
import '../providers/semester_report_provider.dart';
import '../widgets/semester_report_slides.dart';

/// 学期回顾故事流与长截图分享页。
class SemesterReportScreen extends ConsumerStatefulWidget {
  const SemesterReportScreen({super.key});

  @override
  ConsumerState<SemesterReportScreen> createState() =>
      _SemesterReportScreenState();
}

class _SemesterReportScreenState extends ConsumerState<SemesterReportScreen> {
  final PageController _pageController = PageController();
  final GlobalKey _posterKey = GlobalKey();

  SemesterReportData? _data;
  bool _isLoading = true;
  bool _isExporting = false;
  String _loadingStage = '正在穿越回开学…';
  String? _errorMessage;
  int _currentPage = 0;
  String? _customDisplayName;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(semesterReportMarkViewedProvider)?.call();
      }
    });
    _loadReport();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadReport() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _loadingStage = '正在穿越回开学…';
    });

    try {
      final collector = ref.read(semesterReportCollectorProvider);
      final authState = ref.read(authStateProvider);
      final data = await collector.collect(
        studentId: authState.username,
        studentName: authState.realName,
        onProgress: (msg) {
          if (mounted) {
            setState(() => _loadingStage = msg);
          }
        },
      );
      if (!mounted) return;
      setState(() {
        _data = data;
        _isLoading = false;
        _currentPage = 0;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = '生成学期回顾失败：$e';
      });
    }
  }

  List<Widget> _buildSlides(SemesterReportData data) {
    final slides = <Widget>[
      ReportStorySlide(
        backgroundColor: SemesterReportPalette.indigo,
        eyebrow: data.semesterLabel,
        title: '这一学期，\n你在农大走了这么远',
        body: ReportBigMetric(
          value: '${data.currentWeek}',
          unit: '周',
          subtitle: '左滑或点击右侧继续',
        ),
        footnote: '数据仅在本地生成',
      ),
    ];

    final course = data.courseStats;
    if (course != null) {
      slides.add(
        ReportStorySlide(
          backgroundColor: SemesterReportPalette.blue,
          title: '这一学期\n你一共上了',
          body: ReportBigMetric(
            value: '${course.totalPeriods}',
            unit: '节课',
            subtitle: [
              '累计 ${course.totalHours.toStringAsFixed(1)} 小时课堂时光',
              '共 ${course.totalSessions} 次出勤',
              if (course.topClassroom != null)
                '最常去的教室：${course.topClassroom}',
            ].join('\n'),
          ),
        ),
      );

      slides.add(
        ReportStorySlide(
          backgroundColor: SemesterReportPalette.deepOrange,
          title: '那些早起、夜归\n和周末的课',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              ReportBigMetric(
                value: '${course.earlyEightCount}',
                unit: '次早八',
                fontSize: 56,
              ),
              const SizedBox(height: 20),
              ReportBigMetric(
                value: '${course.eveningClassCount}',
                unit: '次晚课',
                fontSize: 56,
              ),
              const SizedBox(height: 20),
              ReportBigMetric(
                value: '${course.weekendClassCount}',
                unit: '次周末上课',
                fontSize: 56,
              ),
            ],
          ),
        ),
      );
    }

    final tx = data.transactionStats;
    if (tx != null) {
      slides.add(
        ReportStorySlide(
          backgroundColor: SemesterReportPalette.teal,
          title: '本学期校园卡\n一共消费了',
          body: ReportBigMetric(
            value: tx.totalConsumeAmount.toStringAsFixed(2),
            unit: '元',
            fontSize: 58,
            subtitle: [
              '累计刷卡 ${tx.consumeCount} 次',
              if (tx.topMerchant != null) '最常光顾：${tx.topMerchant}',
              if (tx.latestConsumeTime != null)
                '最晚一次消费在 ${tx.latestConsumeTime}',
            ].join('\n'),
          ),
        ),
      );
    }

    final repair = data.repairStats;
    if (repair != null) {
      slides.add(
        ReportStorySlide(
          backgroundColor: SemesterReportPalette.pink,
          title: '这学期一共\n提交了报修',
          body: ReportBigMetric(
            value: '${repair.repairCount}',
            unit: '次',
            subtitle: repair.repairCount == 0
                ? '宿舍与校园设施一路顺顺利利'
                : (repair.topCategory != null
                    ? '最常报修类型：${repair.topCategory}'
                    : '每一次小插曲都被妥善解决'),
          ),
        ),
      );
    }

    final library = data.libraryStats;
    if (library != null) {
      slides.add(
        ReportStorySlide(
          backgroundColor: SemesterReportPalette.deepPurple,
          title: '在图书馆\n留下了这些专注',
          body: ReportBigMetric(
            value: '${library.reserveCount}',
            unit: '次预约',
            subtitle: '累计泡馆 ${library.totalHours.toStringAsFixed(1)} 小时',
          ),
        ),
      );
    }

    final homework = data.homeworkStats;
    if (homework != null) {
      slides.add(
        ReportStorySlide(
          backgroundColor: SemesterReportPalette.green,
          title: '这一学期\n你一共完成了',
          body: ReportBigMetric(
            value: '${homework.completedCount}',
            unit: '项作业',
            subtitle: '共统计到 ${homework.totalCount} 项课程任务',
          ),
        ),
      );
    }

    final notice = data.noticeStats;
    if (notice != null) {
      slides.add(
        ReportStorySlide(
          backgroundColor: SemesterReportPalette.cyan,
          title: '这一学期\n一共收到了',
          body: ReportBigMetric(
            value: '${notice.totalCount}',
            unit: '条通知',
            subtitle: '已读 ${notice.readCount} 条',
          ),
        ),
      );
    }

    // 最后一页：长截图分享页
    slides.add(_buildSharePosterPage(data));
    return slides;
  }

  Widget _buildSharePosterPage(SemesterReportData data) {
    return ColoredBox(
      color: SemesterReportPalette.posterFallback,
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 44),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        textScaler: TextScaler.noScaling,
                      ),
                      child: Material(
                        color: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.25),
                            width: 1,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: RepaintBoundary(
                          key: _posterKey,
                          child: SemesterReportLongPoster(
                            data: data,
                            displayName: _customDisplayName,
                            showEditButton: !_isExporting,
                            onEditName: () => _showEditNameDialog(data),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isExporting ? null : _exportPosterImage,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: SemesterReportPalette.posterFallback,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: _isExporting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: SemesterReportPalette.posterFallback,
                          ),
                        )
                      : const Icon(Icons.ios_share_rounded, size: 18),
                  label: Text(
                    _isExporting ? '正在生成长图…' : '分享 / 保存长截图',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditNameDialog(SemesterReportData data) async {
    final current = (_customDisplayName ?? data.studentName ?? '').trim();
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _EditNameDialog(initialName: current),
    );
    if (result != null && mounted) {
      setState(() {
        _customDisplayName = result.trim();
      });
    }
  }

  Future<void> _exportPosterImage() async {
    setState(() => _isExporting = true);
    try {
      // 等待一帧重绘，确保导出前隐藏编辑按钮
      await WidgetsBinding.instance.endOfFrame;
      final boundary = _posterKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('海报尚未渲染完成');
      }
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('无法编码 PNG 图片');
      }
      final bytes = byteData.buffer.asUint8List();
      final semesterTag = _data?.semesterLabel ?? 'semester';
      await exportAndShareBinaryFile(
        fileName: 'chilleast_review_$semesterTag.png',
        bytes: bytes,
        mimeType: 'image/png',
        subject: '我的农大学期回顾',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('导出长截图失败：$e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: SemesterReportPalette.indigo,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
                const Spacer(),
                const SizedBox(
                  width: 32,
                  height: 32,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 3,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  _loadingStage,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(flex: 2),
              ],
            ),
          ),
        ),
      );
    }

    if (_errorMessage != null || _data == null) {
      return Scaffold(
        backgroundColor: SemesterReportPalette.indigo,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
                const Spacer(),
                const Text(
                  '暂时没能汇总完成',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _errorMessage ?? '请检查网络或登录后重试',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _loadReport,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: SemesterReportPalette.indigo,
                  ),
                  child: const Text('重试'),
                ),
                const Spacer(flex: 2),
              ],
            ),
          ),
        ),
      );
    }

    final slides = _buildSlides(_data!);
    final isLastPage = _currentPage == slides.length - 1;

    return Scaffold(
      body: Stack(
        children: [
          PageView(
            controller: _pageController,
            onPageChanged: (index) => setState(() => _currentPage = index),
            children: slides,
          ),
          // 顶部进度条与关闭按钮
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 0),
                child: Column(
                  children: [
                    Row(
                      children: List.generate(slides.length, (i) {
                        final active = i <= _currentPage;
                        return Expanded(
                          child: Container(
                            height: 3,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: Colors.white
                                  .withValues(alpha: active ? 0.95 : 0.28),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          // 非最后一页时，底部提供轻量的上一页/下一页点击引导
          if (!isLastPage)
            Positioned(
              left: 28,
              right: 28,
              bottom: 24,
              child: SafeArea(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (_currentPage > 0)
                      TextButton(
                        onPressed: () {
                          _pageController.previousPage(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                          );
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white.withValues(alpha: 0.85),
                        ),
                        child: const Text('上一页'),
                      )
                    else
                      const SizedBox.shrink(),
                    FilledButton(
                      onPressed: () {
                        _pageController.nextPage(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                        );
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        foregroundColor: Colors.white,
                        elevation: 0,
                      ),
                      child: Text(
                        _currentPage == slides.length - 2 ? '查看长截图' : '下一页',
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EditNameDialog extends StatefulWidget {
  final String initialName;

  const _EditNameDialog({required this.initialName});

  @override
  State<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('修改展示名称'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 20,
        decoration: const InputDecoration(
          hintText: '留空或填“我”则显示“我的学期回顾”',
        ),
        onSubmitted: (val) => Navigator.of(context).pop(val),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('确定'),
        ),
      ],
    );
  }
}
