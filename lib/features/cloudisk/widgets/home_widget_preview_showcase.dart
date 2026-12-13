import 'package:flutter/material.dart';

/// 引导页中展示 Android 桌面小组件真实样式的缩略图拼贴。
class HomeWidgetPreviewShowcase extends StatelessWidget {
  const HomeWidgetPreviewShowcase({super.key});

  static const Color _brandGreen = Color(0xFF09C489);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E2022) : Colors.white;
    final borderColor =
        isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE0E3E7);
    final titleColor = isDark ? Colors.white : const Color(0xFF202124);
    final subColor = isDark ? Colors.white60 : const Color(0xFF5F6368);

    return Align(
      alignment: Alignment.bottomLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.bottomLeft,
        child: SizedBox(
          width: 344,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildAgendaCard(
                      isDark: isDark,
                      cardBg: cardBg,
                      borderColor: borderColor,
                      titleColor: titleColor,
                      subColor: subColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildQuickCard(
                      cardBg: cardBg,
                      borderColor: borderColor,
                      titleColor: titleColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildComboCard(
                isDark: isDark,
                cardBg: cardBg,
                borderColor: borderColor,
                titleColor: titleColor,
                subColor: subColor,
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
      ),
      child: child,
    );
  }

  Widget _buildHeader(
    String title,
    Color titleColor, {
    String? trailing,
    Color? subColor,
  }) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 12,
          color: _brandGreen,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: titleColor,
            ),
          ),
        ),
        if (trailing != null)
          Text(
            trailing,
            style: TextStyle(
              fontSize: 9,
              color: subColor,
            ),
          ),
      ],
    );
  }

  Widget _buildAgendaContent({
    required bool isDark,
    required Color titleColor,
    required Color subColor,
  }) {
    final hwBg =
        isDark ? const Color(0xFF332818) : const Color(0xFFFFF8E1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildHeader('今日日程', titleColor, trailing: '第8周 周一', subColor: subColor),
        const SizedBox(height: 6),
        // 作业卡片：浅黄底 + 左侧橙条
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
          color: hwBg,
          child: Row(
            children: [
              Container(
                width: 3,
                height: 22,
                color: const Color(0xFFF39C12),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '实验报告三',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: titleColor,
                      ),
                    ),
                    Text(
                      '数据结构 · 截止 23:59',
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
        ),
        const SizedBox(height: 5),
        // 课程卡片：纯色块 + 白字
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          color: const Color(0xFF5C6BC0),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '数据结构与算法',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              Text(
                '@教1-201',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 8.5,
                  color: Colors.white70,
                ),
              ),
            ],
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
    return _buildCardShell(
      cardBg: cardBg,
      borderColor: borderColor,
      child: _buildAgendaContent(
        isDark: isDark,
        titleColor: titleColor,
        subColor: subColor,
      ),
    );
  }

  Widget _buildQuickGrid(Color titleColor) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _quickItem(
                icon: Icons.qr_code_2_rounded,
                color: const Color(0xFF00C853),
                label: '付款码',
                titleColor: titleColor,
              ),
            ),
            Expanded(
              child: _quickItem(
                icon: Icons.menu_book_rounded,
                color: const Color(0xFF795548),
                label: '图书馆',
                titleColor: titleColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _quickItem(
                icon: Icons.handyman_rounded,
                color: const Color(0xFF607D8B),
                label: '报修平台',
                titleColor: titleColor,
              ),
            ),
            Expanded(
              child: _quickItem(
                icon: Icons.meeting_room_outlined,
                color: const Color(0xFF9C27B0),
                label: '空教室',
                titleColor: titleColor,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _quickItem({
    required IconData icon,
    required Color color,
    required String label,
    required Color titleColor,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 22, color: color),
        const SizedBox(height: 3),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 8.5,
            color: titleColor,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickCard({
    required Color cardBg,
    required Color borderColor,
    required Color titleColor,
  }) {
    return _buildCardShell(
      cardBg: cardBg,
      borderColor: borderColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildHeader('快捷功能', titleColor),
          const SizedBox(height: 8),
          _buildQuickGrid(titleColor),
        ],
      ),
    );
  }

  Widget _buildComboCard({
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color titleColor,
    required Color subColor,
  }) {
    return _buildCardShell(
      cardBg: cardBg,
      borderColor: borderColor,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: _buildAgendaContent(
              isDark: isDark,
              titleColor: titleColor,
              subColor: subColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildQuickGrid(titleColor),
          ),
        ],
      ),
    );
  }
}
