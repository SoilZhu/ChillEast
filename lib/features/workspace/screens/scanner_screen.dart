import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/plugins/plugin_manager.dart';
import '../../../core/plugins/scan_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';

class ScannerScreen extends ConsumerStatefulWidget {
  /// When true, scanned codes are dispatched via [scanRouterProvider] to
  /// enabled plugins (or a fallback sheet). When false, the raw string is
  /// popped back to the caller for backward compatibility.
  final bool dispatchMode;

  const ScannerScreen({super.key, this.dispatchMode = false});

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  bool _isFinished = false;

  Future<void> _handleDispatch(String raw) async {
    final router = ref.read(scanRouterProvider);
    final matches = router.resolve(raw);
    if (!mounted) return;

    if (matches.length == 1) {
      await _openMatch(matches.first);
      return;
    }

    if (matches.length > 1) {
      final selected = await showModalBottomSheet<ScanMatch>(
        context: context,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
        builder: (sheetContext) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  sheetContext.l10n.pluginScanChooseTitle,
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
              ),
              ...matches.map(
                (match) => ListTile(
                  leading: const Icon(Icons.extension_outlined),
                  title: Text(match.pluginName ?? match.label),
                  subtitle: Text(match.label),
                  onTap: () => Navigator.of(sheetContext).pop(match),
                ),
              ),
            ],
          ),
        ),
      );
      if (selected != null && mounted) {
        await _openMatch(selected);
      } else if (mounted) {
        setState(() => _isFinished = false);
      }
      return;
    }

    await _showFallbackSheet(raw);
    if (mounted) {
      setState(() => _isFinished = false);
    }
  }

  Future<void> _openMatch(ScanMatch match) async {
    if (match.isPlugin && match.pluginId != null) {
      context.pushReplacement(
        '/plugin_runtime',
        extra: {
          'pluginId': match.pluginId,
          'scanPayload': match.payload,
        },
      );
      return;
    }
    if (match.targetId == HotWaterScanHandler.targetId &&
        match.payload.groups.isNotEmpty) {
      context.pushReplacement(
        '/hot_water',
        extra: {'poscode': match.payload.groups.first},
      );
      return;
    }
    Navigator.pop(context, match.payload.raw);
  }

  Future<void> _showFallbackSheet(String raw) async {
    final uri = Uri.tryParse(raw.trim());
    final isWebUrl =
        uri != null && (uri.scheme == 'http' || uri.scheme == 'https');

    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                sheetContext.l10n.pluginScanFallbackTitle,
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              SelectableText(
                raw,
                style: Theme.of(sheetContext).textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: raw));
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(context.l10n.pluginScanCopied)),
                        );
                      }
                    },
                    child: Text(sheetContext.l10n.pluginScanCopy),
                  ),
                  if (isWebUrl) ...[
                    const SizedBox(width: AppSpacing.sm),
                    FilledButton(
                      onPressed: () async {
                        Navigator.of(sheetContext).pop();
                        await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                      },
                      child: Text(sheetContext.l10n.pluginScanOpenLink),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.scanQrCode),
        backgroundColor: colorScheme.scrim,
        foregroundColor: colorScheme.onInverseSurface,
      ),
      backgroundColor: colorScheme.scrim,
      body: Stack(
        children: [
          MobileScanner(
            onDetect: (capture) {
              if (_isFinished) return;
              final List<Barcode> barcodes = capture.barcodes;
              for (final barcode in barcodes) {
                final raw = barcode.rawValue;
                if (raw != null) {
                  _isFinished = true;
                  if (widget.dispatchMode) {
                    _handleDispatch(raw);
                  } else {
                    Navigator.pop(context, raw);
                  }
                  break;
                }
              }
            },
          ),
          // 扫描框装饰
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(color: Theme.of(context).primaryColor, width: 2),
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
            ),
          ),
          Positioned(
            bottom: 80,
            left: 0,
            right: 0,
            child: Text(
              context.l10n.scanQrCodeHint,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colorScheme.onInverseSurface.withValues(alpha: 0.7),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
