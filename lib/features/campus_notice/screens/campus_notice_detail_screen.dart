import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/campus_notice_models.dart';
import '../services/campus_notice_service.dart';
import '../widgets/article_html_view.dart';

/// 校园公告正文详情页（UI 与 NoticeDetailScreen 保持一致）。
class CampusNoticeDetailScreen extends ConsumerStatefulWidget {
  final CampusNoticeItem item;
  final bool isEmbedded;
  final VoidCallback? onClose;

  const CampusNoticeDetailScreen({
    super.key,
    required this.item,
    this.isEmbedded = false,
    this.onClose,
  });

  @override
  ConsumerState<CampusNoticeDetailScreen> createState() =>
      _CampusNoticeDetailScreenState();
}

class _CampusNoticeDetailScreenState
    extends ConsumerState<CampusNoticeDetailScreen> {
  bool _isLoading = true;
  String _bodyHtml = '';
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadBody();
  }

  @override
  void didUpdateWidget(covariant CampusNoticeDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id) {
      _loadBody();
    }
  }

  Future<void> _loadBody() async {
    if (widget.item.attachment) {
      setState(() {
        _isLoading = false;
        _bodyHtml = '';
        _errorMessage = null;
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final html = await ref
          .read(campusNoticeServiceProvider)
          .fetchFulltextBody(widget.item.fullUrl);
      if (!mounted) return;
      setState(() {
        _bodyHtml = html;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _openExternal(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text('公告详情'),
        elevation: 0,
        backgroundColor: bgColor,
        foregroundColor: isDark ? Colors.white : Colors.black87,
        leading: widget.isEmbedded
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: widget.onClose,
              )
            : null,
        automaticallyImplyLeading: !widget.isEmbedded,
        actions: [
          TextButton.icon(
            onPressed: () => _openExternal(widget.item.url),
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: const Text('原文'),
          ),
        ],
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (!widget.item.attachment && _isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.orange),
              const SizedBox(height: 16),
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                children: [
                  ElevatedButton(
                    onPressed: _loadBody,
                    child: const Text('重试'),
                  ),
                  OutlinedButton(
                    onPressed: () => _openExternal(widget.item.url),
                    child: const Text('打开原网页'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.item.title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.5,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.account_balance_outlined,
                      size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      widget.item.siteName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.schedule, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 6),
                  Text(
                    widget.item.date,
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 13,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (widget.item.attachment)
            _buildAttachmentBlock(context)
          else
            ArticleHtmlView(htmlContent: _bodyHtml),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildAttachmentBlock(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.attach_file_rounded, size: 18, color: Colors.grey[600]),
            const SizedBox(width: 6),
            const Text(
              '文件附件',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ElevatedButton.icon(
          onPressed: () => _openExternal(widget.item.url),
          icon: const Icon(Icons.open_in_new_rounded, size: 18),
          label: const Text('打开附件链接'),
        ),
      ],
    );
  }
}
