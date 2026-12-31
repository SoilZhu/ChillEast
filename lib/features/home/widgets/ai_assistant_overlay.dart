import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/ai/ai_provider.dart';
import '../../../core/ai/models/ai_attachment.dart';
import '../../../core/platform/local_file_image.dart';
import '../../../core/utils/l10n_extension.dart';
import 'ai_response_card.dart';

/// Full-screen AI assistant overlay with animated backdrop, response card /
/// quick prompts, and floating input bar with image attachment support.
class AiAssistantOverlay extends ConsumerStatefulWidget {
  const AiAssistantOverlay({
    super.key,
    required this.animation,
    required this.onExit,
  });

  final Animation<double> animation;
  final VoidCallback onExit;

  @override
  ConsumerState<AiAssistantOverlay> createState() =>
      _AiAssistantOverlayState();
}

class _AiAssistantOverlayState extends ConsumerState<AiAssistantOverlay> {
  final TextEditingController _inputController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _inputController.addListener(_onInputChanged);
    // 进入 AI 模式后自动聚焦输入框并调起键盘
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _inputFocusNode.requestFocus();
      }
    });
  }

  void _onInputChanged() {
    setState(() {});
  }

  @override
  void dispose() {
    _inputController.removeListener(_onInputChanged);
    _inputController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  void _handleExit() {
    _inputFocusNode.unfocus();
    widget.onExit();
  }

  Future<void> _pickAttachment() async {
    _inputFocusNode.unfocus();
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(context.l10n.chooseFromGallery),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: Text(context.l10n.takePhoto),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: const Text('选择文档（.docx / .xlsx）'),
              onTap: () => Navigator.pop(context, 'document'),
            ),
          ],
        ),
      ),
    );

    if (choice == null || !mounted) return;
    final notifier = ref.read(aiAssistantProvider.notifier);

    try {
      if (choice == 'gallery') {
        final picker = ImagePicker();
        final files = await picker.pickMultiImage(
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 80,
        );
        if (files.isNotEmpty && mounted) {
          final items = <AiAttachment>[];
          for (final file in files) {
            final size = await file.length();
            items.add(AiAttachment.fromLocalFile(
              path: file.path,
              name: file.name,
              sizeBytes: size,
            ));
          }
          notifier.addDraftAttachments(items);
        }
      } else if (choice == 'camera') {
        final picker = ImagePicker();
        final file = await picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 80,
        );
        if (file != null && mounted) {
          final size = await file.length();
          notifier.addDraftAttachments([
            AiAttachment.fromLocalFile(
              path: file.path,
              name: file.name,
              sizeBytes: size,
            ),
          ]);
        }
      } else if (choice == 'document') {
        final result = await FilePicker.platform.pickFiles(
          allowMultiple: true,
          type: FileType.custom,
          allowedExtensions: const ['docx', 'xlsx'],
        );
        if (result != null && result.files.isNotEmpty && mounted) {
          final items = <AiAttachment>[];
          for (final f in result.files) {
            final path = f.path;
            if (path == null || path.isEmpty) continue;
            items.add(AiAttachment.fromLocalFile(
              path: path,
              name: f.name,
              sizeBytes: f.size,
            ));
          }
          notifier.addDraftAttachments(items);
        }
      }
    } catch (e) {
      debugPrint('Failed to pick attachment: $e');
    }
  }

  void _submitAiQuery(String text) {
    final query = text.trim();
    final aiState = ref.read(aiAssistantProvider);
    if (query.isEmpty && aiState.draftAttachments.isEmpty) return;
    if (aiState.isLoading) return;
    _inputController.clear();
    ref.read(aiAssistantProvider.notifier).sendMessage(query);
  }

  @override
  Widget build(BuildContext context) {
    final aiState = ref.watch(aiAssistantProvider);
    final hasChat = aiState.displayMessages.isNotEmpty ||
        aiState.isLoading ||
        aiState.errorMessage != null;

    final size = MediaQuery.sizeOf(context);
    final orientation = MediaQuery.orientationOf(context);
    final isTabletOrLandscape = size.width >= 600 ||
        (orientation == Orientation.landscape && size.width >= 500);
    final pageWidth = isTabletOrLandscape ? (size.width - 76.0) : size.width;
    final canSplit = pageWidth >= 600;
    final aiLeft = isTabletOrLandscape ? 76.0 : 0.0;
    final aiRight = canSplit ? (pageWidth / 2) : 0.0;

    final fadeAnimation = CurvedAnimation(
      parent: widget.animation,
      curve: Curves.easeOutCubic,
    );

    return Positioned.fill(
      child: Stack(
        children: [
          Positioned.fill(
            child: FadeTransition(
              opacity: fadeAnimation,
              child: GestureDetector(
                onTap: _handleExit,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  color: Colors.black.withValues(alpha: 0.54),
                ),
              ),
            ),
          ),
          Positioned(
            left: aiLeft,
            right: aiRight,
            top: MediaQuery.of(context).padding.top + 8,
            bottom: (MediaQuery.of(context).viewInsets.bottom > 0
                ? MediaQuery.of(context).viewInsets.bottom + 8
                : MediaQuery.of(context).padding.bottom + 8),
            child: FadeTransition(
              opacity: fadeAnimation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.0, 0.05), // 自底栏平滑上移淡入
                  end: Offset.zero,
                ).animate(fadeAnimation),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 点击之后先不展示卡片，而是直接暴露原本的快捷提问按钮（一行一个）；
                    // 出现对话或正在加载时才展示卡片
                    Flexible(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeOutCubic,
                        layoutBuilder: (currentChild, previousChildren) {
                          return Stack(
                            alignment: Alignment.bottomLeft,
                            children: [
                              ...previousChildren,
                              if (currentChild != null) currentChild,
                            ],
                          );
                        },
                        child: hasChat
                            ? KeyedSubtree(
                                key: const ValueKey('ai_response_card'),
                                child: AiResponseCard(
                                  onClose: _handleExit,
                                  onQuickQuerySelected: (query) {
                                    _inputController.clear();
                                  },
                                ),
                              )
                            : KeyedSubtree(
                                key: const ValueKey('ai_exposed_quick_prompts'),
                                child: AiQuickPromptsList(
                                  onDismiss: _handleExit,
                                  onPromptSelected: (prompt) {
                                    _inputController.clear();
                                    _inputFocusNode.unfocus();
                                  },
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    // 原顶栏现成为底栏（拦截内部点击，避免误触退出）
                    Material(
                      type: MaterialType.transparency,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {},
                        child: _buildAiBottomBar(context, aiState),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// AI 模式悬浮底栏（原顶栏）
  Widget _buildAiBottomBar(BuildContext context, AiAssistantState aiState) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLimitReached = aiState.isRoundLimitReached;
    final drafts = aiState.draftAttachments;
    final canSend = !isLimitReached &&
        !aiState.isLoading &&
        (_inputController.text.trim().isNotEmpty || drafts.isNotEmpty);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(8), // MD2 圆角 8
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.5)
                : Colors.black.withValues(alpha: 0.2),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : Colors.grey.withValues(alpha: 0.1),
          width: 1.0,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 输入行：输入框
          SizedBox(
            height: 44,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('ai_text_field'),
                    controller: _inputController,
                    focusNode: _inputFocusNode,
                    autofocus: true,
                    enabled: !isLimitReached,
                    textInputAction: TextInputAction.send,
                    onSubmitted: canSend ? _submitAiQuery : null,
                    cursorColor: const Color(0xFF09C489),
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.2,
                      color: isDark ? Colors.white : const Color(0xFF202124),
                    ),
                    decoration: InputDecoration(
                      hintText: isLimitReached
                          ? '本轮对话已达上限（20次），请开启新对话'
                          : context.l10n.whatsNewHint,
                      hintStyle: TextStyle(
                        fontSize: isLimitReached ? 14 : 16,
                        height: 1.2,
                        color: isDark ? Colors.white38 : Colors.grey[400],
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      filled: false,
                      fillColor: Colors.transparent,
                      hoverColor: Colors.transparent,
                      focusColor: Colors.transparent,
                      isDense: true,
                      isCollapsed: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          // 操作行：已附带文件预览（左侧横向滚动）+ 附件选择 + 发送按钮
          SizedBox(
            height: 42,
            child: Row(
              children: [
                Expanded(
                  child: drafts.isNotEmpty
                      ? ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: drafts.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 6),
                          itemBuilder: (context, index) {
                            final att = drafts[index];
                            return _buildDraftAttachmentChip(att, isDark);
                          },
                        )
                      : const SizedBox.shrink(),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: isLimitReached ? null : _pickAttachment,
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: Center(
                      child: Icon(
                        drafts.isNotEmpty
                            ? Icons.attach_file_rounded
                            : Icons.add_circle_outline_rounded,
                        color: isLimitReached
                            ? (isDark ? Colors.white24 : Colors.grey[400])
                            : (drafts.isNotEmpty
                                ? const Color(0xFF09C489)
                                : (isDark ? Colors.white70 : Colors.grey[600])),
                        size: 22,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: canSend
                      ? () => _submitAiQuery(_inputController.text)
                      : null,
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: canSend
                              ? const Color(0xFF09C489)
                              : (isDark
                                  ? Colors.white.withValues(alpha: 0.1)
                                  : Colors.grey[300]),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.arrow_upward_rounded,
                          color: canSend
                              ? Colors.white
                              : (isDark ? Colors.white38 : Colors.grey[500]),
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDraftAttachmentChip(AiAttachment att, bool isDark) {
    final docIcon = att.kind == AiAttachmentKind.xlsx
        ? Icons.table_chart_outlined
        : Icons.description_outlined;
    final docColor = att.kind == AiAttachmentKind.xlsx
        ? const Color(0xFF1D6F42)
        : const Color(0xFF2B579A);

    return Container(
      height: 40,
      constraints: const BoxConstraints(maxWidth: 190),
      padding: const EdgeInsets.only(left: 4, right: 6),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: const Color(0xFF09C489).withValues(alpha: 0.4),
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (att.isImage && localFileExistsSync(att.path))
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: buildLocalFileImage(
                att.path,
                width: 32,
                height: 32,
                fit: BoxFit.cover,
              ),
            )
          else
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: docColor.withValues(alpha: isDark ? 0.25 : 0.12),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Icon(docIcon, size: 18, color: docColor),
            ),
          if (!att.isImage) ...[
            const SizedBox(width: 6),
            Flexible(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    att.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: isDark ? Colors.white : const Color(0xFF202124),
                    ),
                  ),
                  if (att.formattedSize.isNotEmpty)
                    Text(
                      att.formattedSize,
                      style: TextStyle(
                        fontSize: 10,
                        color: isDark ? Colors.white54 : Colors.grey[600],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () => ref
                .read(aiAssistantProvider.notifier)
                .removeDraftAttachment(att.id),
            behavior: HitTestBehavior.opaque,
            child: Icon(
              Icons.close_rounded,
              size: 16,
              color: isDark ? Colors.white70 : Colors.black54,
            ),
          ),
        ],
      ),
    );
  }
}
