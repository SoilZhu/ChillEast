import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/l10n_extension.dart';
import '../providers/notice_provider.dart';
import '../services/notice_service.dart';
import '../widgets/notice_rich_content_view.dart';
import '../widgets/notice_sender_avatar.dart';
import 'package:logger/logger.dart';

class NoticeDetailScreen extends ConsumerStatefulWidget {
  final String noticeId;
  final bool isEmbedded;
  final VoidCallback? onClose;
  
  const NoticeDetailScreen({
    super.key,
    required this.noticeId,
    this.isEmbedded = false,
    this.onClose,
  });

  @override
  ConsumerState<NoticeDetailScreen> createState() => _NoticeDetailScreenState();
}

class _NoticeDetailScreenState extends ConsumerState<NoticeDetailScreen> {
  final Logger _logger = Logger();
  NoticeService get _noticeService => ref.read(noticeServiceProvider);
  
  bool _isLoading = true;
  Map<String, dynamic>? _detailData;
  String? _errorMessage;
  
  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  @override
  void didUpdateWidget(NoticeDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.noticeId != widget.noticeId) {
      _loadDetail();
    }
  }
  
  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    
    try {
      final data = await _noticeService.fetchNoticeDetail(widget.noticeId);
      if (mounted) {
        setState(() {
          _detailData = data;
          _isLoading = false;
        });
        
        // ✨ 加载成功后发送“标记已读”请求
        _noticeService.setNoticeRead(widget.noticeId);
        // ✨ 同时更新本地 Provider 状态，让列表页即时消除红点/加粗并回填老师头像
        final detail = NoticeParser.parseNoticeDetailFromMsg(data);
        ref.read(noticeProvider.notifier).markAsRead(
              widget.noticeId,
              createrPic: detail.createrPic,
              createrPuid: detail.createrPuid,
            );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
      _logger.e('Detail load error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      appBar: AppBar(
        title: Text(context.l10n.noticeDetail),
        elevation: 0,
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        foregroundColor: isDark ? Colors.white : Colors.black87,
        leading: widget.isEmbedded
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  if (widget.onClose != null) {
                    widget.onClose!();
                  }
                },
              )
            : null,
        automaticallyImplyLeading: !widget.isEmbedded,
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    
    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.orange),
            const SizedBox(height: 16),
            Text(_errorMessage!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _loadDetail, child: Text(context.l10n.retry)),
          ],
        ),
      );
    }

    if (_detailData == null) {
      return Center(child: Text(context.l10n.noticeNotFound));
    }

    final detail = NoticeParser.parseNoticeDetailFromMsg(_detailData!);
    final String title =
        detail.title.isNotEmpty ? detail.title : context.l10n.noTitle;
    final String sender = detail.createrName.isNotEmpty
        ? detail.createrName
        : context.l10n.senderSystem;
    final String time = detail.sendTime;
    final String initial =
        sender.isNotEmpty ? sender[0] : context.l10n.noticeTagNotice;
    final avatarColor =
        Colors.primaries[sender.hashCode % Colors.primaries.length];

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题渲染
          Text(
            title,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.3,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),

          // 简洁发件人栏（大头像 + 姓名 + 具体时间）
          Row(
            children: [
              NoticeSenderAvatar(
                senderName: sender,
                avatarUrl: detail.createrPic,
                initial: initial,
                backgroundColor: avatarColor,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sender,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (time.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        time,
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // 图文混排正文渲染（段落、链接、图片、附件）
          NoticeRichContentView(
            blocks: detail.blocks,
            images: detail.images,
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
