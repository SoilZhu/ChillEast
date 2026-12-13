import 'package:flutter/material.dart';

/// 引导页中展示 Android 桌面小组件样式的缩略图拼贴。
class HomeWidgetPreviewShowcase extends StatelessWidget {
  const HomeWidgetPreviewShowcase({super.key});

  static const Color _brandGreen = Color(0xFF09C489);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E2022) : Colors.white;
    final borderColor =
        isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE3E6EA);
    final titleColor = isDark ? Colors.white : const Color(0xFF202124);
    final subColor = isDark ? Colors.white60 : const Color(0xFF5F6368);

    return Align(
      alignment: Alignment.bottomLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.bottomLeft,
        child: SizedBox(
          width: 344,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                flex: 11,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildAgendaCard(
                      isDark: isDark,
                      cardBg: cardBg,
                      borderColor: borderColor,
                      titleColor: titleColor,
                      subColor: subColor,
                    ),
                    const SizedBox(height: 10),
                    _buildQuickCard(
                      cardBg: cardBg,
                      borderColor: borderColor,
                      titleColor: titleColor,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 10,
                child: _buildWeekCard(
                  cardBg: cardBg,
                  borderColor: borderColor,
                  titleColor: titleColor,
                  subColor: subColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardShell({
    required Color cardBg,
    required Color borderColor,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildHeader(String title, Color titleColor, {String? trailing, Color? subColor}) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 11,
          decoration: BoxDecoration(
            color: _brandGreen,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: titleColor,
            ),
          ),
        ),
        if (trailing != null)
          Text(
            trailing,
            style: TextStyle(
              fontSize: 8.5,
              color: subColor,
            ),
          ),
      ],
    );
  }

  Widget _buildAgendaCard({
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color titleColor,
    required Color subColor,
  }) {
    final hwBg = isDark
        ? const Color(0xFF332818)
        : const Color(0xFFFFF8EC);
    final courseBg = isDark
        ? const Color(0xFF232830)
        : const Color(0xFFF3F6FA);

    return _buildCardShell(
      cardBg: cardBg,
      borderColor: borderColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildHeader('今日日程', titleColor, trailing: '周一', subColor: subColor),
          const SizedBox(height: 7),
          _buildAgendaRow(
            bg: hwBg,
            accent: const Color(0xFFF39C12),
            title: '实验报告三',
            sub: '23:59 截止',
            titleColor: titleColor,
            subColor: subColor,
          ),
          const SizedBox(height: 5),
          _buildAgendaRow(
            bg: courseBg,
            accent: const Color(0xFF5C6BC0),
            title: '数据结构与算法',
            sub: '08:00 · 教1-201',
            titleColor: titleColor,
            subColor: subColor,
          ),
        ],
      ),
    );
  }

  Widget _buildAgendaRow({
    required Color bg,
    required Color accent,
    required String title,
    required String sub,
    required Color titleColor,
    required Color subColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 20,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: titleColor,
                  ),
                ),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 8,
                    color: subColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickCard({
    required Color cardBg,
    required Color borderColor,
    required Color titleColor,
  }) {
    const items = [
      (icon: Icons.qr_code_2_rounded, color: Color(0xFF00C853), label: '付款码'),
      (icon: Icons.local_library_rounded, color: Color(0xFF795548), label: '图书馆'),
      (icon: Icons.build_rounded, color: Color(0xFF607D8B), label: '报修'),
      (icon: Icons.meeting_room_rounded, color: Color(0xFF9C27B0), label: '空教室'),
    ];

    return _buildCardShell(
      cardBg: cardBg,
      borderColor: borderColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildHeader('快捷功能', titleColor),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: items
                .map(
                  (item) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: item.color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(item.icon, size: 15, color: item.color),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 8,
                          color: titleColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekCard({
    required Color cardBg,
    required Color borderColor,
    required Color titleColor,
    required Color subColor,
  }) {
    const days = ['一', '二', '三', '四', '五'];
    return _buildCardShell(
      cardBg: cardBg,
      borderColor: borderColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildHeader('本周课表', titleColor, trailing: '第8周', subColor: subColor),
          const SizedBox(height: 7),
          Row(
            children: days.asMap().entries.map((entry) {
              final isMon = entry.key == 0;
              return Expanded(
                child: Center(
                  child: Text(
                    entry.value,
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: isMon ? FontWeight.w700 : FontWeight.w500,
                      color: isMon ? _brandGreen : subColor,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 112,
            child: Column(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      _weekBlock('数据结构', const Color(0xFF5C6BC0)),
                      _weekSpacer(),
                      _weekBlock('高数 A', const Color(0xFF26A69A)),
                      _weekSpacer(),
                      _weekBlock('数据结构', const Color(0xFF5C6BC0)),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Expanded(
                  child: Row(
                    children: [
                      _weekSpacer(),
                      _weekBlock('大学英语', const Color(0xFFEC407A)),
                      _weekSpacer(),
                      _weekBlock('离散数学', const Color(0xFFAB47BC)),
                      _weekSpacer(),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Expanded(
                  child: Row(
                    children: [
                      _weekBlock('计网', const Color(0xFF1E88E5)),
                      _weekSpacer(),
                      _weekBlock('体育', const Color(0xFF66BB6A)),
                      _weekSpacer(),
                      _weekBlock('思政', const Color(0xFFEF5350)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _weekBlock(String label, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 1),
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 7.5,
            fontWeight: FontWeight.w600,
            height: 1.15,
          ),
        ),
      ),
    );
  }

  Widget _weekSpacer() => const Expanded(child: SizedBox.shrink());
}
