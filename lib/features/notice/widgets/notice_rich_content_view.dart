import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_tokens.dart';

/// Renders Chaoxing notice rich blocks (paragraphs, links, images, attachments)
/// in the exact order extracted from `rtf_content`.
class NoticeRichContentView extends StatelessWidget {
  const NoticeRichContentView({
    super.key,
    required this.blocks,
    this.images = const [],
  });

  static const Map<String, String> _chaoxingImageHeaders = {
    'Referer': 'https://notice.chaoxing.com/',
  };

  final List<NoticeContentBlock> blocks;
  final List<NoticeImage> images;

  @override
  Widget build(BuildContext context) {
    final galleryImages = images.isNotEmpty
        ? images
        : blocks
            .whereType<NoticeImageBlock>()
            .map((b) => b.image)
            .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < blocks.length; i++) ...[
          _buildBlock(context, blocks[i], galleryImages),
          if (i < blocks.length - 1) const SizedBox(height: 14),
        ],
      ],
    );
  }

  Widget _buildBlock(
    BuildContext context,
    NoticeContentBlock block,
    List<NoticeImage> galleryImages,
  ) {
    return switch (block) {
      NoticeParagraphBlock(:final spans) =>
        _NoticeParagraphWidget(spans: spans),
      NoticeImageBlock(:final image) => _NoticeImageCard(
          image: image,
          headers: _chaoxingImageHeaders,
          onTap: () => _openImageViewer(context, image, galleryImages),
        ),
      NoticeAttachmentBlock(:final attachment) =>
        _NoticeAttachmentCard(attachment: attachment),
    };
  }

  void _openImageViewer(
    BuildContext context,
    NoticeImage tappedImage,
    List<NoticeImage> galleryImages,
  ) {
    final effectiveImages =
        galleryImages.isNotEmpty ? galleryImages : [tappedImage];
    final initialIndex = effectiveImages.indexWhere(
      (img) => img.url == tappedImage.url,
    );
    showDialog<void>(
      context: context,
      builder: (_) => _NoticeImageGalleryDialog(
        images: effectiveImages,
        initialIndex: initialIndex >= 0 ? initialIndex : 0,
        headers: _chaoxingImageHeaders,
      ),
    );
  }
}

class _NoticeParagraphWidget extends StatefulWidget {
  const _NoticeParagraphWidget({required this.spans});

  final List<NoticeTextSpan> spans;

  @override
  State<_NoticeParagraphWidget> createState() => _NoticeParagraphWidgetState();
}

class _NoticeParagraphWidgetState extends State<_NoticeParagraphWidget> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    _clearRecognizers();
    super.dispose();
  }

  void _clearRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('无法打开链接')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    _clearRecognizers();
    final colorScheme = Theme.of(context).colorScheme;
    final bodyStyle = TextStyle(
      fontSize: 16,
      height: 1.7,
      color: colorScheme.onSurface.withValues(alpha: 0.88),
    );
    final linkStyle = bodyStyle.copyWith(
      color: colorScheme.primary,
      decoration: TextDecoration.underline,
      decorationColor: colorScheme.primary.withValues(alpha: 0.6),
    );

    final inlineSpans = <InlineSpan>[];
    for (final span in widget.spans) {
      if (span.isLink && span.url != null) {
        final recognizer = TapGestureRecognizer()
          ..onTap = () => _openUrl(span.url!);
        _recognizers.add(recognizer);
        inlineSpans.add(
          TextSpan(
            text: span.text,
            style: linkStyle,
            recognizer: recognizer,
          ),
        );
      } else {
        inlineSpans.add(TextSpan(text: span.text));
      }
    }

    return SelectableText.rich(
      TextSpan(style: bodyStyle, children: inlineSpans),
    );
  }
}

class _NoticeImageCard extends StatelessWidget {
  const _NoticeImageCard({
    required this.image,
    required this.headers,
    required this.onTap,
  });

  final NoticeImage image;
  final Map<String, String> headers;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final hasDimensions =
        (image.width ?? 0) > 0 && (image.height ?? 0) > 0;
    final aspectRatio = hasDimensions
        ? (image.width! / image.height!).clamp(0.4, 6.0)
        : null;

    Widget imageWidget = Image.network(
      image.url,
      headers: headers,
      fit: BoxFit.contain,
      width: double.infinity,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return Container(
          height: 140,
          width: double.infinity,
          alignment: Alignment.center,
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
          child: const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        return Container(
          height: 110,
          width: double.infinity,
          alignment: Alignment.center,
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.broken_image_outlined,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 6),
              Text(
                '图片加载失败',
                style: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      },
    );

    if (aspectRatio != null) {
      imageWidget = AspectRatio(
        aspectRatio: aspectRatio,
        child: imageWidget,
      );
    }

    final borderRadius = AppRadius.card;
    final borderColor = colorScheme.outlineVariant.withValues(alpha: 0.85);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: borderRadius,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            border: Border.all(color: borderColor, width: 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: imageWidget,
          ),
        ),
      ),
    );
  }
}

class _NoticeAttachmentCard extends StatelessWidget {
  const _NoticeAttachmentCard({required this.attachment});

  final NoticeAttachment attachment;

  IconData _iconForSuffix(String suffix) {
    return switch (suffix.toLowerCase()) {
      'pdf' => Icons.picture_as_pdf_outlined,
      'doc' || 'docx' => Icons.description_outlined,
      'xls' || 'xlsx' || 'csv' => Icons.table_chart_outlined,
      'ppt' || 'pptx' => Icons.slideshow_outlined,
      'zip' || 'rar' || '7z' || 'tar' || 'gz' => Icons.folder_zip_outlined,
      'jpg' || 'jpeg' || 'png' || 'gif' || 'webp' => Icons.image_outlined,
      'mp4' || 'mov' || 'avi' || 'mkv' => Icons.video_file_outlined,
      'mp3' || 'wav' || 'm4a' => Icons.audio_file_outlined,
      _ => Icons.insert_drive_file_outlined,
    };
  }

  String _subtitleText() {
    final parts = <String>[];
    if (attachment.suffix.isNotEmpty) {
      parts.add(attachment.suffix.toUpperCase());
    }
    if (attachment.fileSize.isNotEmpty) {
      parts.add(attachment.fileSize);
    }
    return parts.isEmpty ? '点击打开或下载' : parts.join(' · ');
  }

  Future<void> _openAttachment(BuildContext context) async {
    final url = attachment.downPath.isNotEmpty
        ? attachment.downPath
        : (attachment.previewUrl ?? '');
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('无法打开附件链接')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final borderRadius = AppRadius.card;
    return Material(
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
      borderRadius: borderRadius,
      child: InkWell(
        onTap: () => _openAttachment(context),
        borderRadius: borderRadius,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.85),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                alignment: Alignment.center,
                child: Icon(
                  _iconForSuffix(attachment.suffix),
                  color: colorScheme.onPrimaryContainer,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      attachment.name.isNotEmpty ? attachment.name : '未命名附件',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _subtitleText(),
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.download_outlined,
                color: colorScheme.primary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoticeImageGalleryDialog extends StatefulWidget {
  const _NoticeImageGalleryDialog({
    required this.images,
    required this.initialIndex,
    required this.headers,
  });

  final List<NoticeImage> images;
  final int initialIndex;
  final Map<String, String> headers;

  @override
  State<_NoticeImageGalleryDialog> createState() =>
      _NoticeImageGalleryDialogState();
}

class _NoticeImageGalleryDialogState extends State<_NoticeImageGalleryDialog> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Dialog.fullscreen(
      backgroundColor: colorScheme.scrim,
      child: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: widget.images.length,
            onPageChanged: (index) => setState(() => _currentIndex = index),
            itemBuilder: (context, index) {
              final img = widget.images[index];
              return InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Center(
                  child: Image.network(
                    img.url,
                    headers: widget.headers,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return Icon(
                        Icons.broken_image_outlined,
                        size: 48,
                        color: colorScheme.onInverseSurface,
                      );
                    },
                  ),
                ),
              );
            },
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (widget.images.length > 1)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colorScheme.inverseSurface.withValues(alpha: 0.65),
                        borderRadius: AppRadius.card,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Text(
                          '${_currentIndex + 1} / ${widget.images.length}',
                          style: TextStyle(
                            color: colorScheme.onInverseSurface,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                  else
                    const SizedBox.shrink(),
                  IconButton(
                    style: IconButton.styleFrom(
                      backgroundColor:
                          colorScheme.inverseSurface.withValues(alpha: 0.65),
                      foregroundColor: colorScheme.onInverseSurface,
                    ),
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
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
