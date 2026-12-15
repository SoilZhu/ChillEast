import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:url_launcher/url_launcher.dart';

/// 将清洗后的公告 HTML 片段渲染为原生 Flutter 组件。
class ArticleHtmlView extends StatelessWidget {
  final String htmlContent;

  const ArticleHtmlView({super.key, required this.htmlContent});

  @override
  Widget build(BuildContext context) {
    final doc = html_parser.parseFragment(htmlContent);
    final widgets = _buildBlockNodes(context, doc.nodes);
    if (widgets.isEmpty) {
      return Text(
        '暂无正文内容，请点击右上角在浏览器中查看原文。',
        style: TextStyle(
          fontSize: 16,
          height: 1.7,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      );
    }
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: widgets,
      ),
    );
  }

  List<Widget> _buildBlockNodes(BuildContext context, List<dom.Node> nodes) {
    final result = <Widget>[];
    final inlineBuffer = <dom.Node>[];

    void flushInline() {
      if (inlineBuffer.isEmpty) return;
      final spans = _buildInlineSpans(context, inlineBuffer);
      inlineBuffer.clear();
      if (_hasVisibleText(spans)) {
        result.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text.rich(
              TextSpan(children: spans),
              style: _bodyStyle(context),
            ),
          ),
        );
      }
    }

    for (final node in nodes) {
      if (node is dom.Element) {
        final tag = node.localName?.toLowerCase();
        if (tag == 'img') {
          flushInline();
          result.add(_buildImage(context, node.attributes['src'] ?? ''));
          continue;
        }
        if (tag == 'br') {
          inlineBuffer.add(node);
          continue;
        }
        if (_isBlockTag(tag)) {
          flushInline();
          result.addAll(_buildElement(context, node, tag!));
          continue;
        }
      }
      inlineBuffer.add(node);
    }
    flushInline();
    return result;
  }

  List<Widget> _buildElement(
    BuildContext context,
    dom.Element el,
    String tag,
  ) {
    switch (tag) {
      case 'h1':
      case 'h2':
      case 'h3':
      case 'h4':
        final size = tag == 'h1'
            ? 20.0
            : tag == 'h2'
                ? 18.5
                : 17.5;
        final spans = _buildInlineSpans(context, el.nodes);
        if (!_hasVisibleText(spans)) return const [];
        return [
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 10),
            child: Text.rich(
              TextSpan(children: spans),
              style: _bodyStyle(context).copyWith(
                fontSize: size,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ];
      case 'ul':
      case 'ol':
        final items = el.children.where((c) => c.localName == 'li').toList();
        return [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int i = 0; i < items.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 22,
                          child: Text(
                            tag == 'ol' ? '${i + 1}.' : '•',
                            style: _bodyStyle(context).copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children:
                                  _buildInlineSpans(context, items[i].nodes),
                            ),
                            style: _bodyStyle(context),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ];
      case 'table':
        return [_buildTable(context, el)];
      case 'hr':
        return const [
          Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1),
          ),
        ];
      case 'p':
      case 'div':
      case 'section':
      case 'blockquote':
      default:
        final hasNestedBlock = el.children.any(
          (c) => _isBlockTag(c.localName?.toLowerCase()) || c.localName == 'img',
        );
        if (hasNestedBlock) {
          return _buildBlockNodes(context, el.nodes);
        }
        final spans = _buildInlineSpans(context, el.nodes);
        if (!_hasVisibleText(spans)) return const [];
        return [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text.rich(
              TextSpan(children: spans),
              style: _bodyStyle(context),
            ),
          ),
        ];
    }
  }

  Widget _buildImage(BuildContext context, String src) {
    if (src.isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          src,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return Container(
              height: 160,
              alignment: Alignment.center,
              color: isDark ? Colors.white10 : const Color(0xFFF5F6F8),
              child: const CircularProgressIndicator(strokeWidth: 2),
            );
          },
          errorBuilder: (context, _, __) {
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? Colors.white10 : const Color(0xFFF5F6F8),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.broken_image_outlined, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '图片加载失败，可点右上角查看原文',
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTable(BuildContext context, dom.Element table) {
    final rows = table.querySelectorAll('tr');
    if (rows.isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? Colors.white24 : const Color(0xFFE0E0E0);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.all(color: borderColor, width: 0.8),
          children: [
            for (final row in rows)
              TableRow(
                children: [
                  for (final cell in row.children.where(
                    (c) => c.localName == 'td' || c.localName == 'th',
                  ))
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Text(
                        cell.text.replaceAll(RegExp(r'\s+'), ' ').trim(),
                        style: _bodyStyle(context).copyWith(
                          fontSize: 14,
                          fontWeight: cell.localName == 'th'
                              ? FontWeight.w600
                              : FontWeight.normal,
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

  List<InlineSpan> _buildInlineSpans(
    BuildContext context,
    List<dom.Node> nodes, {
    TextStyle? inheritedStyle,
  }) {
    final spans = <InlineSpan>[];
    final primaryColor = Theme.of(context).colorScheme.primary;

    for (final node in nodes) {
      if (node is dom.Text) {
        final text = node.text.replaceAll(RegExp(r'[ \t\r\n]+'), ' ');
        if (text.isNotEmpty) {
          spans.add(TextSpan(text: text, style: inheritedStyle));
        }
      } else if (node is dom.Element) {
        final tag = node.localName?.toLowerCase();
        if (tag == 'br') {
          spans.add(const TextSpan(text: '\n'));
          continue;
        }
        if (tag == 'a') {
          final href = node.attributes['href'] ?? '';
          final linkStyle = (inheritedStyle ?? const TextStyle()).copyWith(
            color: primaryColor,
            decoration: TextDecoration.underline,
            decorationColor: primaryColor,
          );
          final label = node.text.trim();
          if (label.isNotEmpty) {
            spans.add(
              TextSpan(
                text: label,
                style: linkStyle,
                recognizer: href.isNotEmpty
                    ? (TapGestureRecognizer()..onTap = () => _openUrl(href))
                    : null,
              ),
            );
          }
          continue;
        }
        var nextStyle = inheritedStyle ?? const TextStyle();
        if (tag == 'strong' || tag == 'b') {
          nextStyle = nextStyle.copyWith(fontWeight: FontWeight.w700);
        } else if (tag == 'em' || tag == 'i') {
          nextStyle = nextStyle.copyWith(fontStyle: FontStyle.italic);
        }
        spans.addAll(
          _buildInlineSpans(context, node.nodes, inheritedStyle: nextStyle),
        );
      }
    }
    return spans;
  }

  bool _hasVisibleText(List<InlineSpan> spans) {
    return spans.any((s) => s is TextSpan && (s.text?.trim().isNotEmpty ?? false));
  }

  bool _isBlockTag(String? tag) {
    return const {
      'p',
      'div',
      'section',
      'article',
      'blockquote',
      'h1',
      'h2',
      'h3',
      'h4',
      'h5',
      'h6',
      'ul',
      'ol',
      'table',
      'hr',
    }.contains(tag);
  }

  TextStyle _bodyStyle(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TextStyle(
      fontSize: 17,
      height: 1.7,
      color: isDark ? Colors.white70 : const Color(0xFF2C3E50),
    );
  }

  Future<void> _openUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
