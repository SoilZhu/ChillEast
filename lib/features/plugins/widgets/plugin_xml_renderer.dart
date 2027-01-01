import 'package:flutter/material.dart';
import 'package:xml/xml.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/brand_switch.dart';

/// Callback emitted when the user interacts with a declarative XML UI control.
typedef PluginXmlEventCallback = void Function(Map<String, dynamic> event);

/// Renders a plugin's declarative XML markup using native Flutter widgets
/// styled with ChillEast theme and design tokens.
class PluginXmlRenderer extends StatefulWidget {
  final String xmlSource;
  final PluginXmlEventCallback onEvent;

  const PluginXmlRenderer({
    super.key,
    required this.xmlSource,
    required this.onEvent,
  });

  @override
  State<PluginXmlRenderer> createState() => _PluginXmlRendererState();
}

class _PluginXmlRendererState extends State<PluginXmlRenderer> {
  final Map<String, TextEditingController> _controllers = {};

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _controllers.clear();
    super.dispose();
  }

  TextEditingController _controllerFor(String bindKey, String initialValue) {
    final existing = _controllers[bindKey];
    if (existing != null) {
      return existing;
    }
    final created = TextEditingController(text: initialValue);
    _controllers[bindKey] = created;
    return created;
  }

  Map<String, String> _collectInputs() => {
        for (final entry in _controllers.entries) entry.key: entry.value.text,
      };

  void _emit(
    String type, {
    String? action,
    String? value,
    String? data,
  }) {
    widget.onEvent({
      'type': type,
      if (action != null && action.isNotEmpty) 'action': action,
      if (value != null) 'value': value,
      if (data != null) 'data': data,
      'inputs': _collectInputs(),
    });
  }

  double _parseDouble(String? raw, double fallback) =>
      raw == null ? fallback : (double.tryParse(raw.trim()) ?? fallback);

  bool _parseBool(String? raw) =>
      raw != null && (raw.trim().toLowerCase() == 'true' || raw.trim() == '1');

  @override
  Widget build(BuildContext context) {
    final trimmed = widget.xmlSource.trim();
    if (trimmed.isEmpty) {
      return const SizedBox.shrink();
    }

    XmlDocument document;
    try {
      document = XmlDocument.parse(trimmed);
    } on XmlException catch (e) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Text(
          'XML 解析失败: ${e.message}',
          style: TextStyle(color: context.appColors.danger),
        ),
      );
    }

    return _buildElement(context, document.rootElement);
  }

  List<XmlElement> _childElements(XmlElement parent) =>
      parent.children.whereType<XmlElement>().toList(growable: false);

  Widget _buildElement(
    BuildContext context,
    XmlElement el, {
    bool inRow = false,
  }) {
    final tag = el.name.local.toLowerCase();
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    switch (tag) {
      case 'page':
      case 'column':
        final gap = _parseDouble(el.getAttribute('gap'), AppSpacing.md);
        final children = _childElements(el);
        return Column(
          crossAxisAlignment:
              inRow ? CrossAxisAlignment.start : CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) SizedBox(height: gap),
              _buildElement(context, children[i]),
            ],
          ],
        );

      case 'row':
        final gap = _parseDouble(el.getAttribute('gap'), AppSpacing.sm);
        final justify = (el.getAttribute('justify') ?? 'start').toLowerCase();
        final children = _childElements(el);
        final hasInput =
            children.any((c) => c.name.local.toLowerCase() == 'input');
        final mainAxis = switch (justify) {
          'between' => MainAxisAlignment.spaceBetween,
          'center' => MainAxisAlignment.center,
          'end' => MainAxisAlignment.end,
          _ => MainAxisAlignment.start,
        };
        return Row(
          mainAxisAlignment: mainAxis,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              () {
                final child = children[i];
                final childTag = child.name.local.toLowerCase();
                final flexAttr =
                    int.tryParse((child.getAttribute('flex') ?? '').trim());
                final explicitExpand = child.getAttribute('expand') == 'true';
                final built = _buildElement(
                  context,
                  child,
                  inRow: childTag == 'column',
                );
                if (flexAttr != null && flexAttr > 0) {
                  return Expanded(flex: flexAttr, child: built);
                }
                if (explicitExpand) {
                  return Expanded(child: built);
                }
                if (justify == 'between' && childTag == 'column') {
                  return Expanded(child: built);
                }
                if (justify != 'between' && childTag == 'input') {
                  return Expanded(child: built);
                }
                if (justify != 'between' && !hasInput && childTag == 'button') {
                  return Expanded(child: built);
                }
                return built;
              }(),
            ],
          ],
        );

      case 'card':
        final gap = _parseDouble(el.getAttribute('gap'), AppSpacing.sm);
        final children = _childElements(el);
        return Container(
          decoration: BoxDecoration(
            color: appColors.surfaceElevated,
            borderRadius: AppRadius.card,
            border: Border.all(color: appColors.borderSubtle, width: 1),
          ),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(height: gap),
                _buildElement(context, children[i]),
              ],
            ],
          ),
        );

      case 'text':
        final styleName = (el.getAttribute('style') ?? 'body').toLowerCase();
        final textTheme = Theme.of(context).textTheme;
        final style = switch (styleName) {
          'title' => textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          'subtitle' => textTheme.bodySmall?.copyWith(color: appColors.textMuted),
          'muted' => textTheme.bodySmall?.copyWith(color: appColors.textMuted),
          'big' => textTheme.headlineMedium?.copyWith(
              color: appColors.brandPrimary,
              fontWeight: FontWeight.w700,
            ),
          'error' => textTheme.bodyMedium?.copyWith(color: appColors.danger),
          _ => textTheme.bodyMedium,
        };
        return Text(el.innerText.trim(), style: style);

      case 'badge':
        final tone = (el.getAttribute('tone') ?? 'brand').toLowerCase();
        final fg = switch (tone) {
          'success' => appColors.success,
          'warn' => appColors.warning,
          'danger' => appColors.danger,
          'info' => appColors.info,
          _ => appColors.brandPrimary,
        };
        return Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 3,
          ),
          decoration: BoxDecoration(
            color: fg.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Text(
            el.innerText.trim(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w600,
                ),
          ),
        );

      case 'progress':
        final raw = _parseDouble(el.getAttribute('value'), 0.0).clamp(0.0, 1.0);
        return ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: LinearProgressIndicator(
            value: raw,
            minHeight: 8,
            backgroundColor: appColors.borderSubtle,
            valueColor: AlwaysStoppedAnimation<Color>(appColors.brandPrimary),
          ),
        );

      case 'divider':
        return Divider(height: 1, color: appColors.borderSubtle);

      case 'spacer':
        return SizedBox(height: _parseDouble(el.getAttribute('size'), AppSpacing.sm));

      case 'empty':
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Text(
            el.innerText.trim(),
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: appColors.textMuted),
          ),
        );

      case 'button':
        final variant = (el.getAttribute('variant') ?? 'primary').toLowerCase();
        final disabled = _parseBool(el.getAttribute('disabled'));
        final action = el.getAttribute('on-tap');
        final data = el.getAttribute('data');
        final label = el.innerText.trim();
        final onPressed =
            disabled ? null : () => _emit('tap', action: action, data: data);
        return switch (variant) {
          'outline' => OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                backgroundColor: appColors.surfaceElevated,
                foregroundColor: colorScheme.onSurface,
                side: BorderSide(color: appColors.borderSubtle, width: 1),
                shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
              ),
              child: Text(label),
            ),
          'danger' => FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                elevation: 0,
                backgroundColor: appColors.danger,
                foregroundColor: colorScheme.onError,
                shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
              ),
              child: Text(label),
            ),
          'text' => TextButton(
              onPressed: onPressed,
              style: TextButton.styleFrom(
                foregroundColor: appColors.brandPrimary,
              ),
              child: Text(label),
            ),
          _ => FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                elevation: 0,
                backgroundColor: appColors.brandPrimary,
                foregroundColor: colorScheme.onPrimary,
                shape: const RoundedRectangleBorder(borderRadius: AppRadius.button),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
              ),
              child: Text(label),
            ),
        };

      case 'input':
        final bindKey = el.getAttribute('bind') ?? el.getAttribute('id') ?? 'input';
        final placeholder = el.getAttribute('placeholder') ?? '';
        final initialValue = el.getAttribute('value') ?? '';
        final inputType = (el.getAttribute('type') ?? 'text').toLowerCase();
        final controller = _controllerFor(bindKey, initialValue);
        final keyboardType = switch (inputType) {
          'number' || 'tel' => TextInputType.number,
          'url' => TextInputType.url,
          _ => TextInputType.text,
        };
        return TextField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: inputType == 'password',
          onChanged: (v) => _emit(
            'input',
            action: el.getAttribute('on-change'),
            value: v,
            data: bindKey,
          ),
          decoration: InputDecoration(
            hintText: placeholder,
            isDense: true,
            filled: true,
            fillColor: appColors.surfaceElevated,
            border: OutlineInputBorder(
              borderRadius: AppRadius.button,
              borderSide: BorderSide(color: appColors.borderSubtle, width: 1),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: AppRadius.button,
              borderSide: BorderSide(color: appColors.borderSubtle, width: 1),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: AppRadius.button,
              borderSide: BorderSide(color: appColors.brandPrimary, width: 1.5),
            ),
          ),
        );

      case 'switch':
        final label = el.getAttribute('label') ?? el.innerText.trim();
        final checked = _parseBool(el.getAttribute('value'));
        final action = el.getAttribute('on-change');
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text(label)),
            BrandSwitch(
              value: checked,
              semanticLabel: label,
              onChanged: (v) =>
                  _emit('change', action: action, value: v ? 'true' : 'false'),
            ),
          ],
        );

      case 'tabs':
        final active = el.getAttribute('active') ?? '';
        final action = el.getAttribute('on-change');
        final tabItems = _childElements(el)
            .where((c) => c.name.local.toLowerCase() == 'tab')
            .toList();
        return Row(
          children: [
            for (var i = 0; i < tabItems.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _buildTabChip(
                  context,
                  label: tabItems[i].getAttribute('label') ??
                      tabItems[i].innerText.trim(),
                  selected: tabItems[i].getAttribute('id') == active,
                  onTap: () => _emit(
                    'tab',
                    action: action,
                    value: tabItems[i].getAttribute('id') ?? '',
                  ),
                ),
              ),
            ],
          ],
        );

      case 'select-list':
        final selectedValue = el.getAttribute('value') ?? '';
        final action = el.getAttribute('on-select');
        final items = _childElements(el)
            .where((c) => c.name.local.toLowerCase() == 'item')
            .toList();
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              _buildSelectItem(
                context,
                item: items[i],
                selected: items[i].getAttribute('value') == selectedValue,
                onTap: () => _emit(
                  'select',
                  action: action,
                  value: items[i].getAttribute('value') ?? '',
                ),
              ),
            ],
          ],
        );

      case 'list-item':
        final title = el.getAttribute('title') ?? '';
        final subtitle = el.getAttribute('subtitle');
        final trailing = el.getAttribute('trailing');
        final action = el.getAttribute('on-tap');
        final data = el.getAttribute('data');
        return InkWell(
          borderRadius: AppRadius.card,
          onTap: action != null && action.isNotEmpty
              ? () => _emit('tap', action: action, data: data)
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: Theme.of(context).textTheme.bodyMedium),
                      if (subtitle != null && subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: appColors.textMuted),
                        ),
                    ],
                  ),
                ),
                if (trailing != null && trailing.isNotEmpty)
                  Text(
                    trailing,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: appColors.brandPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
              ],
            ),
          ),
        );

      default:
        final children = _childElements(el);
        if (children.isEmpty) {
          return Text(el.innerText.trim());
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [for (final c in children) _buildElement(context, c)],
        );
    }
  }

  Widget _buildTabChip(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final appColors = context.appColors;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: AppRadius.button,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? appColors.brandPrimary.withValues(alpha: 0.12)
                : appColors.surfaceElevated,
            borderRadius: AppRadius.button,
            border: Border.all(
              color: selected ? appColors.brandPrimary : appColors.borderSubtle,
              width: 1,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: selected ? appColors.brandPrimary : onSurface,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                  ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectItem(
    BuildContext context, {
    required XmlElement item,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final appColors = context.appColors;
    final title = item.getAttribute('title') ?? '';
    final subtitle = item.getAttribute('subtitle');
    final trailing = item.getAttribute('trailing');
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: AppRadius.card,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: selected
                ? appColors.brandPrimary.withValues(alpha: 0.12)
                : appColors.surfaceSubtle,
            borderRadius: AppRadius.card,
            border: Border.all(
              color: selected ? appColors.brandPrimary : appColors.borderSubtle,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    if (subtitle != null && subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: appColors.textMuted),
                      ),
                  ],
                ),
              ),
              if (trailing != null && trailing.isNotEmpty)
                Text(
                  trailing,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: appColors.brandPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
