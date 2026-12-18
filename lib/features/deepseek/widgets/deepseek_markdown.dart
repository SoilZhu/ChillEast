import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:markdown/markdown.dart' as md;

import '../../../core/theme/app_tokens.dart';

/// Gemini-inspired Markdown renderer for DeepSeek assistant responses.
///
/// Uses `flutter_markdown` with GitHub-flavored extensions, neutral theme
/// tokens from [AppSemanticColors], and custom fenced code block cards with
/// a language header, copy button, and horizontal scrolling.
class DeepSeekMarkdownBody extends StatelessWidget {
  const DeepSeekMarkdownBody({
    super.key,
    required this.data,
  });

  final String data;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final inlineCodeBg = isDark ? colors.surfaceElevated : colors.surfaceSubtle;

    final styleSheet = MarkdownStyleSheet.fromTheme(
      Theme.of(context),
    ).copyWith(
      p: textTheme.bodyLarge?.copyWith(color: cs.onSurface, height: 1.55),
      pPadding: const EdgeInsets.only(bottom: AppSpacing.sm),
      h1: textTheme.headlineSmall?.copyWith(
        color: cs.onSurface,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      h1Padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
      h2: textTheme.titleLarge?.copyWith(
        color: cs.onSurface,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      h2Padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
      h3: textTheme.titleMedium?.copyWith(
        color: cs.onSurface,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      h3Padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
      h4: textTheme.titleSmall?.copyWith(
        color: cs.onSurface,
        fontWeight: FontWeight.w600,
      ),
      h5: textTheme.bodyLarge?.copyWith(
        color: cs.onSurface,
        fontWeight: FontWeight.w600,
      ),
      h6: textTheme.bodyMedium?.copyWith(
        color: colors.textMuted,
        fontWeight: FontWeight.w600,
      ),
      listBullet: textTheme.bodyLarge?.copyWith(color: cs.onSurface),
      listIndent: AppSpacing.xl,
      strong: textTheme.bodyLarge?.copyWith(
        color: cs.onSurface,
        fontWeight: FontWeight.w600,
      ),
      em: textTheme.bodyLarge?.copyWith(
        color: cs.onSurface,
        fontStyle: FontStyle.italic,
      ),
      del: textTheme.bodyLarge?.copyWith(
        color: colors.textMuted,
        decoration: TextDecoration.lineThrough,
      ),
      a: textTheme.bodyLarge?.copyWith(
        color: cs.primary,
        decoration: TextDecoration.underline,
      ),
      blockquote: textTheme.bodyMedium?.copyWith(
        color: cs.onSurface,
        height: 1.55,
      ),
      blockquotePadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      blockquoteDecoration: BoxDecoration(
        color: colors.surfaceElevated,
        border: Border(
          left: BorderSide(color: colors.borderSubtle, width: 3),
        ),
      ),
      code: textTheme.bodyMedium?.copyWith(
        color: cs.onSurface,
        fontFamily: 'monospace',
        backgroundColor: inlineCodeBg,
      ),
      codeblockPadding: EdgeInsets.zero,
      codeblockDecoration: const BoxDecoration(),
      tableHead: textTheme.bodyMedium?.copyWith(
        color: cs.onSurface,
        fontWeight: FontWeight.w600,
      ),
      tableBody: textTheme.bodyMedium?.copyWith(color: cs.onSurface),
      tableBorder: TableBorder(
        horizontalInside: BorderSide(color: colors.borderSubtle, width: 0.6),
        bottom: BorderSide(color: colors.borderSubtle, width: 0.6),
      ),
      tableCellsPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colors.borderSubtle, width: 0.8),
        ),
      ),
    );

    return MarkdownBody(
      data: data,
      selectable: true,
      extensionSet: md.ExtensionSet.gitHubFlavored,
      styleSheet: styleSheet,
      builders: {
        'pre': _CodeBlockBuilder(),
      },
    );
  }
}

class _CodeBlockBuilder extends MarkdownElementBuilder {
  @override
  bool isBlockElement() => true;

  @override
  Widget? visitText(md.Text text, TextStyle? preferredStyle) {
    // Work around flutter_markdown 0.7.7+1 leaving _inlines non-empty when a
    // custom block builder for <pre> returns null from visitText: returning a
    // placeholder lets _addAnonymousBlockIfNeeded clear _inlines before
    // visitElementAfterWithContext replaces the block with _CodeBlockCard.
    return const SizedBox.shrink();
  }

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    String language = '';
    String code = element.textContent;

    final children = element.children;
    if (children != null && children.isNotEmpty) {
      final first = children.first;
      if (first is md.Element && first.tag == 'code') {
        code = first.textContent;
        final cls = first.attributes['class'] ?? '';
        if (cls.startsWith('language-')) {
          language = cls.substring('language-'.length).trim();
        }
      }
    }
    if (code.endsWith('\n')) {
      code = code.substring(0, code.length - 1);
    }

    return _CodeBlockCard(language: language, code: code);
  }
}

class _CodeBlockCard extends StatelessWidget {
  const _CodeBlockCard({
    required this.language,
    required this.code,
  });

  final String language;
  final String code;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.lg)),
        border: Border.all(color: colors.borderSubtle, width: 0.6),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.xs,
              AppSpacing.xs,
            ),
            child: Row(
              children: [
                Text(
                  language.isNotEmpty ? language : 'code',
                  style: textTheme.labelMedium?.copyWith(
                    color: colors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: '复制代码',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  icon: Icon(
                    Icons.copy_rounded,
                    size: 16,
                    color: colors.textMuted,
                  ),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('代码已复制'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: SelectableText(
              code,
              style: textTheme.bodyMedium?.copyWith(
                color: cs.onSurface,
                fontFamily: 'monospace',
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
