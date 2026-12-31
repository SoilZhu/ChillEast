import '../../../core/platform/local_file_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:go_router/go_router.dart';
import '../../../core/ai/ai_provider.dart';
import '../../../core/ai/models/ai_attachment.dart';
import '../../../core/utils/l10n_extension.dart';

/// AI 响应卡片内的单条消息渲染组件（用户气泡 / Assistant Markdown 输出）
class AiMessageItem extends StatelessWidget {
  final AiDisplayMessage msg;
  final bool isDark;

  const AiMessageItem({
    super.key,
    required this.msg,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    if (msg.role == 'user') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF09C489)
                    .withValues(alpha: isDark ? 0.25 : 0.12),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(8),
                  topRight: Radius.circular(8),
                  bottomLeft: Radius.circular(8),
                  bottomRight: Radius.circular(2),
                ),
                border: Border.all(
                  color: const Color(0xFF09C489)
                      .withValues(alpha: isDark ? 0.4 : 0.2),
                  width: 0.8,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (msg.attachments.isNotEmpty) ...[
                    Padding(
                      padding:
                          EdgeInsets.only(bottom: msg.text.isNotEmpty ? 6 : 0),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: msg.attachments.map((att) {
                          if (att.isImage && localFileExistsSync(att.path)) {
                            return GestureDetector(
                              onTap: () =>
                                  _showImagePreview(context, att.path),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: buildLocalFileImage(
                                  att.path,
                                  width: msg.attachments.length == 1 ? 140 : 88,
                                  height:
                                      msg.attachments.length == 1 ? 140 : 88,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            );
                          }
                          final isXlsx = att.kind == AiAttachmentKind.xlsx;
                          final color = isXlsx
                              ? const Color(0xFF1D6F42)
                              : const Color(0xFF2B579A);
                          return Container(
                            constraints: const BoxConstraints(maxWidth: 220),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.white.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: color.withValues(alpha: 0.35),
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isXlsx
                                      ? Icons.table_chart_outlined
                                      : Icons.description_outlined,
                                  size: 16,
                                  color: color,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    att.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDark
                                          ? Colors.white
                                          : const Color(0xFF202124),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                  if (msg.text.isNotEmpty)
                    SelectableText(
                      msg.text,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: isDark ? Colors.white : const Color(0xFF202124),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MarkdownBody(
              data: msg.text,
              selectable: true,
              shrinkWrap: true,
              styleSheet:
                  MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
                p: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color:
                      isDark ? const Color(0xFFEEEEEE) : const Color(0xFF202124),
                ),
                strong: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
                em: TextStyle(
                  fontStyle: FontStyle.italic,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
                h1: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : const Color(0xFF202124),
                ),
                h2: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : const Color(0xFF202124),
                ),
                h3: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : const Color(0xFF202124),
                ),
                listBullet: TextStyle(
                  fontSize: 13.5,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
                code: TextStyle(
                  fontSize: 12,
                  backgroundColor: isDark
                      ? Colors.white10
                      : Colors.black.withValues(alpha: 0.06),
                  color: isDark
                      ? const Color(0xFF4ADE80)
                      : const Color(0xFF09C489),
                  fontFamily: 'monospace',
                ),
                codeblockDecoration: BoxDecoration(
                  color:
                      isDark ? const Color(0xFF1E1E1E) : const Color(0xFFEAEAEA),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: isDark ? Colors.white12 : Colors.black12,
                    width: 0.5,
                  ),
                ),
                blockquoteDecoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : Colors.black.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(2),
                  border: const Border(
                    left: BorderSide(
                      color: Color(0xFF09C489),
                      width: 3,
                    ),
                  ),
                ),
                tableBorder: TableBorder.all(
                  color: isDark ? Colors.white24 : Colors.grey[300]!,
                  width: 0.5,
                ),
                tableHead: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : const Color(0xFF202124),
                ),
                tableBody: TextStyle(
                  color: isDark ? Colors.white70 : const Color(0xFF3C4043),
                ),
                pPadding: const EdgeInsets.only(bottom: 4),
                listIndent: 16,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: msg.text));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(context.l10n.copiedAnswer),
                        duration: const Duration(seconds: 1),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      children: [
                        Icon(
                          Icons.copy_rounded,
                          size: 13,
                          color: isDark ? Colors.white54 : Colors.grey[500],
                        ),
                        const SizedBox(width: 4),
                        Text(
                          context.l10n.copy,
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark ? Colors.white54 : Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showImagePreview(BuildContext context, String imagePath) {
    final TransformationController transformationController = TransformationController();
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            Center(
              child: InteractiveViewer(
                transformationController: transformationController,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: buildLocalFileImage(imagePath),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded,
                  color: Colors.white, size: 28),
              onPressed: () {
                transformationController.value = Matrix4.identity();
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    ).then((_) {
      transformationController.dispose();
    });
  }
}

/// 加载等待指示（直接在背景之上展示）
class AiThinkingBubble extends StatelessWidget {
  final bool isDark;

  const AiThinkingBubble({super.key, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation(Color(0xFF09C489)),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              context.l10n.aiThinking,
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.white70 : Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 错误提示气泡
class AiErrorMessageBubble extends StatelessWidget {
  final String error;
  final bool isDark;

  const AiErrorMessageBubble({
    super.key,
    required this.error,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.redAccent.withValues(alpha: isDark ? 0.2 : 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Colors.redAccent.withValues(alpha: isDark ? 0.4 : 0.3),
              width: 0.8,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline_rounded,
                      size: 14, color: Colors.redAccent),
                  const SizedBox(width: 4),
                  Text(
                    context.l10n.requestException,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.redAccent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              SelectableText(
                error,
                style: TextStyle(
                  fontSize: 12.5,
                  color: isDark ? Colors.white : const Color(0xFF202124),
                ),
              ),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () => context.push('/ai_settings'),
                child: Text(
                  context.l10n.checkAgentSettingsArrow,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF09C489),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 对话轮次达到上限提示横幅
class AiRoundLimitBanner extends StatelessWidget {
  final bool isDark;
  final VoidCallback onNewSession;

  const AiRoundLimitBanner({
    super.key,
    required this.isDark,
    required this.onNewSession,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.orangeAccent.withValues(alpha: 0.12)
            : const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark
              ? Colors.orangeAccent.withValues(alpha: 0.3)
              : Colors.orangeAccent.withValues(alpha: 0.4),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 15,
                color: Colors.orangeAccent,
              ),
              const SizedBox(width: 6),
              Text(
                '已达本轮对话上限（20 轮）',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color:
                      isDark ? Colors.orangeAccent : const Color(0xFFE65100),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '为了保证回答质量，每次对话最多支持 20 个来回。关键信息与偏好已沉淀至长期记忆，开启新对话即可继续交流。',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              color: isDark ? Colors.white70 : Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              onTap: onNewSession,
              borderRadius: BorderRadius.circular(4),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF09C489),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  '开启新对话',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
