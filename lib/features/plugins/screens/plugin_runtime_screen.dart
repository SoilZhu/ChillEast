import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/plugins/plugin_ble_bridge.dart';
import '../../../core/plugins/plugin_manifest.dart';
import '../../../core/plugins/plugin_manager.dart';
import '../../../core/plugins/plugin_notification_bridge.dart';
import '../../../core/plugins/plugin_security.dart';
import '../../../core/plugins/scan_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';
import '../widgets/plugin_xml_renderer.dart';

/// Sandboxed WebView container that runs a hot-pluggable plugin package and
/// exposes the controlled `window.chilleast` JS Bridge.
class PluginRuntimeScreen extends ConsumerStatefulWidget {
  final String pluginId;
  final ScanPayload? initialScanPayload;

  const PluginRuntimeScreen({
    super.key,
    required this.pluginId,
    this.initialScanPayload,
  });

  @override
  ConsumerState<PluginRuntimeScreen> createState() =>
      _PluginRuntimeScreenState();
}

class _PluginRuntimeScreenState extends ConsumerState<PluginRuntimeScreen> {
  String _appVersion = '';
  bool _loadError = false;
  String _xmlMarkup = '';
  bool _showWebOverlay = false;
  String _webOverlayTitle = '';
  InAppWebViewController? _webViewController;
  PluginBleBridge? _bleBridge;
  final PluginNotificationBridge _notifyBridge = PluginNotificationBridge();

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) {
        setState(() => _appVersion = info.version);
      }
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _bleBridge?.dispose();
    _bleBridge = null;
    _webViewController = null;
    super.dispose();
  }

  PluginBleBridge _ensureBleBridge(PluginManifest manifest) {
    final existing = _bleBridge;
    if (existing != null && existing.manifest.id == manifest.id) {
      return existing;
    }
    existing?.dispose();
    final created = PluginBleBridge(
      manifest: manifest,
      onNotify: ({
        required String deviceId,
        required String serviceUuid,
        required String characteristicUuid,
        required String hex,
      }) {
        final controller = _webViewController;
        if (!mounted || controller == null) return;
        final detail = jsonEncode({
          'deviceId': deviceId,
          'serviceUuid': serviceUuid,
          'characteristicUuid': characteristicUuid,
          'hex': hex,
        });
        controller.evaluateJavascript(
          source:
              "window.dispatchEvent(new CustomEvent('chilleast-ble-notify',{detail:$detail}));",
        );
      },
    );
    _bleBridge = created;
    return created;
  }

  String _bridgeBootstrapScript(InstalledPlugin plugin) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final locale = Localizations.localeOf(context).languageCode;
    final initialContext = jsonEncode({
      'pluginId': plugin.manifest.id,
      'pluginVersion': plugin.manifest.version,
      'appVersion': _appVersion,
      'isDark': isDark,
      'locale': locale,
      'scanPayload': widget.initialScanPayload?.toJson(),
    });

    return '''
(function () {
  if (window.chilleast) return;
  const invoke = (name, payload) =>
    window.flutter_inappwebview.callHandler('chilleastBridge', {
      action: name,
      payload: payload || {}
    });

  window.chilleast = {
    getContext: () => invoke('getContext', $initialContext),
    storage: {
      get: (key) => invoke('storage.get', { key: String(key) }),
      set: (key, value) => invoke('storage.set', { key: String(key), value: String(value) }),
      remove: (key) => invoke('storage.remove', { key: String(key) }),
    },
    http: {
      request: (options) => invoke('http.request', options || {}),
    },
    ble: {
      isSupported: () => invoke('ble.isSupported', {}),
      scan: (options) => invoke('ble.scan', options || {}),
      stopScan: () => invoke('ble.stopScan', {}),
      connect: (options) => invoke('ble.connect', options || {}),
      read: (options) => invoke('ble.read', options || {}),
      write: (options) => invoke('ble.write', options || {}),
      subscribe: (options) => invoke('ble.subscribe', options || {}),
      unsubscribe: (options) => invoke('ble.unsubscribe', options || {}),
      disconnect: (options) => invoke('ble.disconnect', options || {}),
    },
    notify: {
      show: (options) => invoke('notify.show', options || {}),
      dismiss: (id) => invoke('notify.dismiss', { id: String(id || 'default') }),
    },
    render: (xml) => invoke('ui.render', { xml: String(xml || '') }),
    onEvent: (handler) => { window.__chilleastEventHandler = handler; },
    scan: () => invoke('scan', {}),
    externalLaunch: (url) => invoke('externalLaunch', { url: String(url) }),
    ui: {
      toast: (message) => invoke('ui.toast', { message: String(message) }),
      render: (xml) => invoke('ui.render', { xml: String(xml || '') }),
      showWebOverlay: (title) => invoke('ui.showWebOverlay', { title: String(title || '') }),
      hideWebOverlay: () => invoke('ui.hideWebOverlay', {}),
    },
    close: () => invoke('close', {}),
  };

  window.__chilleastEmitEvent = function (evt) {
    if (typeof window.__chilleastEventHandler === 'function') {
      window.__chilleastEventHandler(evt);
    }
  };

  window.dispatchEvent(new CustomEvent('chilleast-ready'));
})();
''';
  }

  Future<dynamic> _handleBridgeCall(
    InstalledPlugin plugin,
    List<dynamic> args,
  ) async {
    if (args.isEmpty || args.first is! Map) {
      throw ArgumentError('Invalid bridge payload');
    }
    final request = Map<String, dynamic>.from(args.first as Map);
    final action = request['action'] as String? ?? '';
    final payload = request['payload'] is Map
        ? Map<String, dynamic>.from(request['payload'] as Map)
        : const <String, dynamic>{};

    final manager = ref.read(pluginManagerProvider.notifier);
    final manifest = plugin.manifest;

    switch (action) {
      case 'getContext':
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final locale = Localizations.localeOf(context).languageCode;
        return {
          'pluginId': manifest.id,
          'pluginVersion': manifest.version,
          'appVersion': _appVersion,
          'isDark': isDark,
          'locale': locale,
          'scanPayload': widget.initialScanPayload?.toJson(),
        };

      case 'storage.get':
        _requirePermission(manifest, PluginPermission.storage);
        final key = payload['key'] as String? ?? '';
        return manager.storage.get(manifest.id, key);

      case 'storage.set':
        _requirePermission(manifest, PluginPermission.storage);
        final key = payload['key'] as String? ?? '';
        final value = payload['value'] as String? ?? '';
        await manager.storage.set(manifest.id, key, value);
        return true;

      case 'storage.remove':
        _requirePermission(manifest, PluginPermission.storage);
        final key = payload['key'] as String? ?? '';
        await manager.storage.remove(manifest.id, key);
        return true;

      case 'http.request':
        return manager.httpProxy.execute(
          manifest: manifest,
          request: payload,
        );

      case 'ble.isSupported':
      case 'ble.scan':
      case 'ble.stopScan':
      case 'ble.connect':
      case 'ble.read':
      case 'ble.write':
      case 'ble.subscribe':
      case 'ble.unsubscribe':
      case 'ble.disconnect':
        return _ensureBleBridge(manifest).handle(action, payload);

      case 'notify.show':
        return _notifyBridge.show(manifest: manifest, payload: payload);

      case 'notify.dismiss':
        return _notifyBridge.dismiss(
          manifest: manifest,
          logicalId: payload['id'] as String? ?? 'default',
        );

      case 'externalLaunch':
        return _handleExternalLaunch(manifest, payload['url'] as String? ?? '');

      case 'scan':
        if (!mounted) return null;
        return context.push<String>('/scanner');

      case 'ui.render':
        final xml = payload['xml'] as String? ?? '';
        if (mounted) {
          setState(() => _xmlMarkup = xml);
        }
        return true;

      case 'ui.showWebOverlay':
        if (mounted) {
          setState(() {
            _showWebOverlay = true;
            _webOverlayTitle = (payload['title'] as String? ?? '').trim();
          });
        }
        return true;

      case 'ui.hideWebOverlay':
        if (mounted) {
          setState(() => _showWebOverlay = false);
        }
        return true;

      case 'ui.toast':
        final message = payload['message'] as String? ?? '';
        if (mounted && message.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(message)),
          );
        }
        return true;

      case 'close':
        if (mounted) Navigator.of(context).maybePop();
        return true;

      default:
        throw UnsupportedError('Unknown bridge action: $action');
    }
  }

  void _requirePermission(
    PluginManifest manifest,
    PluginPermission permission,
  ) {
    if (!manifest.hasPermission(permission)) {
      throw StateError(
        'Plugin "${manifest.id}" did not declare "${permission.value}" permission',
      );
    }
  }

  Future<bool> _handleExternalLaunch(
    PluginManifest manifest,
    String rawUrl,
  ) async {
    _requirePermission(manifest, PluginPermission.externalLaunch);
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null ||
        !PluginSecurity.isSchemeAllowed(uri, manifest.allowedSchemes)) {
      throw StateError('Scheme not allowed by manifest: $rawUrl');
    }
    if (!mounted) return false;

    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.pluginExternalLaunchTitle),
        content: Text(
          l10n.pluginExternalLaunchMessage(manifest.name, uri.toString()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.pluginExternalLaunchAllow),
          ),
        ],
      ),
    );
    if (confirmed != true) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final plugin = ref.watch(
      pluginManagerProvider.select(
        (s) => s.plugins.where((p) => p.manifest.id == widget.pluginId).firstOrNull,
      ),
    );
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;

    if (plugin == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.pluginManagerTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Text(
              l10n.pluginRuntimeLoadError,
              style: TextStyle(color: colorScheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    String? entryPath;
    var entryExists = false;
    try {
      entryPath = PluginSecurity.resolveSafeFilePath(
        plugin.installDir,
        plugin.manifest.entry,
      );
      entryExists = File(entryPath).existsSync();
    } catch (_) {
      entryExists = false;
    }

    final isXmlMode = plugin.manifest.ui == 'xml';
    final isJsEntry = entryPath != null && entryPath.toLowerCase().endsWith('.js');
    String? headlessHtml;
    if (isXmlMode && isJsEntry && entryExists) {
      final jsSource = File(entryPath).readAsStringSync();
      headlessHtml = '<!doctype html><html><head><meta charset="utf-8">'
          '<meta name="viewport" content="width=device-width,initial-scale=1">'
          '</head><body style="margin:0;padding:24px;font-family:sans-serif;">'
          '<script>$jsSource</script></body></html>';
    }

    final webView = InAppWebView(
      initialData: headlessHtml != null
          ? InAppWebViewInitialData(
              data: headlessHtml,
              baseUrl: WebUri.uri(Directory(plugin.installDir).uri),
            )
          : null,
      initialUrlRequest: headlessHtml == null
          ? URLRequest(url: WebUri.uri(Uri.file(entryPath!)))
          : null,
      initialSettings: InAppWebViewSettings(
        allowFileAccess: true,
        allowContentAccess: false,
        javaScriptEnabled: true,
        useShouldOverrideUrlLoading: true,
      ),
      onWebViewCreated: (controller) {
        _webViewController = controller;
        controller.addJavaScriptHandler(
          handlerName: 'chilleastBridge',
          callback: (args) => _handleBridgeCall(plugin, args),
        );
      },
      onLoadStop: (controller, _) async {
        await controller.evaluateJavascript(
          source: _bridgeBootstrapScript(plugin),
        );
      },
      onReceivedError: (_, __, ___) {
        if (mounted) {
          setState(() => _loadError = true);
        }
      },
      shouldOverrideUrlLoading: (controller, action) async {
        final uri = action.request.url;
        if (uri == null) return NavigationActionPolicy.CANCEL;
        if (uri.scheme == 'file') {
          final filePath = uri.toFilePath();
          final normalizedRoot = Directory(plugin.installDir).path;
          if (filePath.startsWith(normalizedRoot)) {
            return NavigationActionPolicy.ALLOW;
          }
          return NavigationActionPolicy.CANCEL;
        }
        if (PluginSecurity.isSchemeAllowed(
          uri,
          plugin.manifest.allowedSchemes,
        )) {
          await _handleExternalLaunch(plugin.manifest, uri.toString());
        }
        return NavigationActionPolicy.CANCEL;
      },
    );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(plugin.manifest.name),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        surfaceTintColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        elevation: 0,
      ),
      body: (!entryExists || entryPath == null || _loadError)
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Text(
                  l10n.pluginRuntimeLoadError,
                  style: TextStyle(color: colorScheme.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : isXmlMode
              ? Stack(
                  children: [
                    _xmlMarkup.isEmpty
                        ? const Center(child: CircularProgressIndicator())
                        : SingleChildScrollView(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: PluginXmlRenderer(
                              xmlSource: _xmlMarkup,
                              onEvent: (event) {
                                final encoded = jsonEncode(event);
                                _webViewController?.evaluateJavascript(
                                  source:
                                      'if (window.__chilleastEmitEvent) window.__chilleastEmitEvent($encoded);',
                                );
                              },
                            ),
                          ),
                    Positioned.fill(
                      child: Offstage(
                        offstage: !_showWebOverlay,
                        child: ColoredBox(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          child: Column(
                            children: [
                              if (_showWebOverlay)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.lg,
                                    vertical: AppSpacing.sm,
                                  ),
                                  decoration: BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                        color: context.appColors.borderSubtle,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        _webOverlayTitle.isNotEmpty
                                            ? _webOverlayTitle
                                            : plugin.manifest.name,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          setState(
                                            () => _showWebOverlay = false,
                                          );
                                          _webViewController
                                              ?.evaluateJavascript(
                                            source:
                                                "window.dispatchEvent(new CustomEvent('chilleast-overlay-closed'));",
                                          );
                                        },
                                        child: Text(l10n.cancel),
                                      ),
                                    ],
                                  ),
                                ),
                              Expanded(child: webView),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : webView,
    );
  }
}
