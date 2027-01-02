import 'dart:convert';

import '../../../core/plugins/plugin_manifest.dart';
import '../../../core/plugins/scan_router.dart';

/// Generates the JS bridge bootstrap script injected into a plugin WebView.
String buildPluginBridgeBootstrapScript({
  required InstalledPlugin plugin,
  required String appVersion,
  required bool isDark,
  required String locale,
  ScanPayload? initialScanPayload,
}) {
  final initialContext = jsonEncode({
    'pluginId': plugin.manifest.id,
    'pluginVersion': plugin.manifest.version,
    'appVersion': appVersion,
    'isDark': isDark,
    'locale': locale,
    'scanPayload': initialScanPayload?.toJson(),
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
