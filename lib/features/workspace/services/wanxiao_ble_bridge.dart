import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:geolocator/geolocator.dart';
import 'package:logger/logger.dart';
import 'package:permission_handler/permission_handler.dart';

/// Pure-Dart helpers for BLE UUID normalization and hex encoding/decoding.
///
/// Exposed as top-level/static helpers so unit tests can verify them without
/// platform channels.
class WanxiaoBleCodec {
  WanxiaoBleCodec._();

  /// Encodes raw bytes to a lowercase hex string (e.g. `[0x0a, 0xff]` -> `"0aff"`).
  static String bytesToHex(List<int> bytes) {
    final buffer = StringBuffer();
    for (final b in bytes) {
      buffer.write((b & 0xff).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  /// Decodes a hex string into bytes, ignoring optional whitespace/colons.
  static List<int> hexToBytes(String hex) {
    final clean = hex.replaceAll(RegExp(r'[\s:]'), '');
    if (clean.isEmpty || clean.length.isOdd) {
      return const [];
    }
    final result = <int>[];
    for (var i = 0; i < clean.length; i += 2) {
      result.add(int.parse(clean.substring(i, i + 2), radix: 16));
    }
    return result;
  }

  /// Normalizes a 16-bit or 128-bit BLE UUID into lowercase 128-bit form for comparison.
  static String normalizeUuid(String uuid) {
    final lower = uuid.trim().toLowerCase();
    if (lower.length == 4) {
      return '0000$lower-0000-1000-8000-00805f9b34fb';
    }
    if (lower.length == 8) {
      return '$lower-0000-1000-8000-00805f9b34fb';
    }
    return lower;
  }

  /// Returns whether two BLE UUIDs match (supporting 16-bit short vs 128-bit full form).
  static bool uuidEquals(String a, String b) =>
      normalizeUuid(a) == normalizeUuid(b);

  /// Formats a [Guid] to uppercase string matching `config.js` expectations.
  ///
  /// On iOS, the keychain frontend's `config.js` uses 16-bit UUIDs (`FF12`,
  /// `FF01`, `FF02`) while Android uses full 128-bit UUIDs.
  static String formatGuidForPlatform(Guid guid, {required bool isIos}) {
    final fullUpper = normalizeUuid(guid.str).toUpperCase();
    if (isIos &&
        fullUpper.startsWith('0000') &&
        fullUpper.endsWith('-0000-1000-8000-00805F9B34FB') &&
        fullUpper.length == 36) {
      return fullUpper.substring(4, 8);
    }
    return fullUpper;
  }

  /// Checks whether a scanned device matches the keychain `filter` / `mac`.
  static bool matchesScanFilter({
    required String deviceName,
    required String remoteId,
    String? filter,
    String? mac,
  }) {
    final normalizedFilter = (filter ?? '').trim().toLowerCase();
    final normalizedMac =
        (mac ?? '').replaceAll(RegExp(r'[:-]'), '').trim().toLowerCase();
    final normalizedRemote =
        remoteId.replaceAll(RegExp(r'[:-]'), '').trim().toLowerCase();

    if (normalizedFilter.isNotEmpty &&
        deviceName.toLowerCase().contains(normalizedFilter)) {
      return true;
    }
    if (normalizedMac.isNotEmpty && normalizedRemote == normalizedMac) {
      return true;
    }
    return normalizedFilter.isEmpty && normalizedMac.isEmpty;
  }
}

/// JSBridge shim implementing the `window.wanxiao` BLE and utility interface
/// expected by `xqh5.17wanxiao.com/keychainService2019/keychainV4/`.
class WanxiaoBleBridge {
  WanxiaoBleBridge({
    required InAppWebViewController controller,
    required VoidCallback onClose,
    Logger? logger,
  })  : _controller = controller,
        _onClose = onClose,
        _logger = logger ?? Logger();

  static const String handlerName = 'wanxiaoBridge';
  static const String androidUserAgent =
      'Mozilla/5.0 (Linux; Android 13; Build/TP1A.220624.014; wv) '
      'AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 '
      'Chrome/121.0.6167.178 Mobile Safari/537.36 Wanxiao/6.0.2';

  static const String iosUserAgent =
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 Wanxiao/6.0.2';

  /// Returns a platform-matched Wanxiao UA so `config.js` selects the same
  /// UUID format (`FF12` on iOS, full 128-bit on Android) that
  /// [WanxiaoBleCodec.formatGuidForPlatform] emits.
  static String get platformUserAgent =>
      (!kIsWeb && Platform.isIOS) ? iosUserAgent : androidUserAgent;

  final InAppWebViewController _controller;
  final VoidCallback _onClose;
  final Logger _logger;

  bool _disposed = false;
  StreamSubscription<BluetoothAdapterState>? _adapterStateSub;
  StreamSubscription<List<ScanResult>>? _scanResultsSub;
  final Map<String, BluetoothDevice> _connectedDevices = {};
  final Map<String, StreamSubscription<List<int>>> _notifySubs = {};
  String? _stateCallbackId;
  String? _scanCallbackId;

  /// Builds the `AT_DOCUMENT_START` script injecting `window.wanxiao`.
  static UserScript buildUserScript() {
    return UserScript(
      source: '''
(function() {
  if (window.__chilleastWanxiaoBridgeInstalled) return;
  window.__chilleastWanxiaoBridgeInstalled = true;

  var seq = 0;
  var callbacks = {};

  window.__chilleastWanxiaoDispatch = function(cbId, payloadStr, keepAlive) {
    var cb = callbacks[cbId];
    if (typeof cb !== 'function') return;
    if (!keepAlive) {
      delete callbacks[cbId];
    }
    try {
      cb(payloadStr);
    } catch (e) {
      console.error('[wanxiaoBridge] callback error:', e);
    }
  };

  function callNative(method, params, cb, keepAlive) {
    var cbId = '';
    if (typeof cb === 'function') {
      seq += 1;
      cbId = 'wx_cb_' + seq;
      callbacks[cbId] = cb;
    }
    if (!window.flutter_inappwebview || !window.flutter_inappwebview.callHandler) {
      if (cbId) {
        setTimeout(function() {
          window.__chilleastWanxiaoDispatch(cbId, JSON.stringify({ result: 0, error: 'bridge_unavailable' }), false);
        }, 0);
      }
      return;
    }
    window.flutter_inappwebview.callHandler('$handlerName', {
      method: method,
      params: params || {},
      callbackId: cbId,
      keepAlive: !!keepAlive
    }).catch(function(err) {
      console.error('[wanxiaoBridge] callHandler error:', method, err);
    });
  }

  window.wanxiao = window.wanxiao || {};
  window.wanxiao.BLEInitBluetooth = function(cb) {
    callNative('BLEInitBluetooth', {}, cb, false);
  };
  window.wanxiao.BLEIsBluetoothPowerOn = function(cb) {
    callNative('BLEIsBluetoothPowerOn', {}, cb, false);
  };
  window.wanxiao.BLEDidUpdateState = function(cb) {
    callNative('BLEDidUpdateState', {}, cb, true);
  };
  window.wanxiao.BLEStartScan = function(params, cb) {
    if (typeof params === 'function') {
      cb = params;
      params = {};
    }
    callNative('BLEStartScan', params || {}, cb, true);
  };
  window.wanxiao.BLEStopScan = function(cb) {
    callNative('BLEStopScan', {}, cb, false);
  };
  window.wanxiao.BLEConnectPeripheral = function(params, cb) {
    callNative('BLEConnectPeripheral', params || {}, cb, false);
  };
  window.wanxiao.BLECancelPeripheralConnection = function(params, cb) {
    callNative('BLECancelPeripheralConnection', params || {}, cb, false);
  };
  window.wanxiao.BLENotiCharacteristic = function(params, cb) {
    callNative('BLENotiCharacteristic', params || {}, cb, true);
  };
  window.wanxiao.BLEWriteToCharacteristic = function(params, cb) {
    callNative('BLEWriteToCharacteristic', params || {}, cb, false);
  };
  window.wanxiao.getLocation = function(cb) {
    callNative('getLocation', {}, cb, false);
  };
  window.wanxiao.getDeviceInfo = function(cb) {
    callNative('getDeviceInfo', {}, cb, false);
  };
  window.wanxiao.closeAppWeb = function() {
    callNative('closeAppWeb', {}, null, false);
  };
})();
''',
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
    );
  }

  /// Registers the Flutter JS handler on [_controller].
  void register() {
    _controller.addJavaScriptHandler(
      handlerName: handlerName,
      callback: (args) async {
        if (_disposed || args.isEmpty || args.first is! Map) return null;
        final raw = Map<String, dynamic>.from(args.first as Map);
        final method = raw['method']?.toString() ?? '';
        final params = raw['params'] is Map
            ? Map<String, dynamic>.from(raw['params'] as Map)
            : const <String, dynamic>{};
        final callbackId = raw['callbackId']?.toString() ?? '';
        await _handleMethod(method, params, callbackId);
        return null;
      },
    );
  }

  Future<void> _dispatch(
    String callbackId,
    Map<String, dynamic> payload, {
    bool keepAlive = false,
  }) async {
    if (_disposed || callbackId.isEmpty) return;
    final jsonPayload = jsonEncode(payload);
    final escapedCbId = jsonEncode(callbackId);
    final escapedJson = jsonEncode(jsonPayload);
    try {
      await _controller.evaluateJavascript(
        source:
            'window.__chilleastWanxiaoDispatch && window.__chilleastWanxiaoDispatch($escapedCbId, $escapedJson, $keepAlive);',
      );
    } catch (e) {
      _logger.w('wanxiaoBridge dispatch failed ($callbackId): $e');
    }
  }

  Future<void> _handleMethod(
    String method,
    Map<String, dynamic> params,
    String callbackId,
  ) async {
    _logger.d('wanxiaoBridge -> $method($params)');
    switch (method) {
      case 'BLEInitBluetooth':
        await _ensureBluetoothPermissions();
        final isOn = await _isBluetoothOn();
        await _dispatch(callbackId, {'result': 1, 'isPowerOn': isOn});
        break;
      case 'BLEIsBluetoothPowerOn':
        final isOn = await _isBluetoothOn();
        await _dispatch(callbackId, {'isPowerOn': isOn});
        break;
      case 'BLEDidUpdateState':
        await _handleDidUpdateState(callbackId);
        break;
      case 'BLEStartScan':
        await _handleStartScan(params, callbackId);
        break;
      case 'BLEStopScan':
        await _handleStopScan(callbackId);
        break;
      case 'BLEConnectPeripheral':
        await _handleConnect(params, callbackId);
        break;
      case 'BLECancelPeripheralConnection':
        await _handleCancelConnection(params, callbackId);
        break;
      case 'BLENotiCharacteristic':
        await _handleNotifyCharacteristic(params, callbackId);
        break;
      case 'BLEWriteToCharacteristic':
        await _handleWriteCharacteristic(params, callbackId);
        break;
      case 'getLocation':
        await _handleGetLocation(callbackId);
        break;
      case 'getDeviceInfo':
        await _dispatch(callbackId, {'imei': ''});
        break;
      case 'closeAppWeb':
        _onClose();
        break;
      default:
        _logger.w('wanxiaoBridge unsupported method: $method');
        if (callbackId.isNotEmpty) {
          await _dispatch(callbackId, {'result': 0, 'error': 'unsupported'});
        }
    }
  }

  Future<bool> _ensureBluetoothPermissions() async {
    if (kIsWeb) return false;
    try {
      if (Platform.isAndroid) {
        final statuses = await [
          Permission.bluetoothScan,
          Permission.bluetoothConnect,
          Permission.locationWhenInUse,
        ].request();
        final scanGranted = statuses[Permission.bluetoothScan]?.isGranted ?? false;
        final connectGranted =
            statuses[Permission.bluetoothConnect]?.isGranted ?? false;
        final locGranted =
            statuses[Permission.locationWhenInUse]?.isGranted ?? false;
        return (scanGranted && connectGranted) || locGranted;
      }
      if (Platform.isIOS) {
        final status = await Permission.bluetooth.request();
        return status.isGranted;
      }
      return true;
    } catch (e) {
      _logger.w('wanxiaoBridge permission request failed: $e');
      return false;
    }
  }

  Future<bool> _isBluetoothOn() async {
    if (kIsWeb) return false;
    try {
      if (!await FlutterBluePlus.isSupported) return false;
      final state = await FlutterBluePlus.adapterState.first
          .timeout(const Duration(seconds: 2), onTimeout: () => BluetoothAdapterState.unknown);
      return state == BluetoothAdapterState.on;
    } catch (e) {
      _logger.w('wanxiaoBridge adapterState check failed: $e');
      return false;
    }
  }

  Future<void> _handleDidUpdateState(String callbackId) async {
    _stateCallbackId = callbackId;
    await _adapterStateSub?.cancel();
    if (kIsWeb) {
      await _dispatch(callbackId, {'code': 3}, keepAlive: true);
      return;
    }
    try {
      _adapterStateSub = FlutterBluePlus.adapterState.listen((state) {
        final cbId = _stateCallbackId;
        if (cbId == null || cbId.isEmpty) return;
        // Per app.js: 0 = powered on, 3 = powered off / unavailable.
        final code = state == BluetoothAdapterState.on ? 0 : 3;
        unawaited(_dispatch(cbId, {'code': code}, keepAlive: true));
      });
    } catch (e) {
      _logger.w('wanxiaoBridge adapterState listen failed: $e');
      await _dispatch(callbackId, {'code': 3}, keepAlive: true);
    }
  }

  Future<void> _handleStartScan(
    Map<String, dynamic> params,
    String callbackId,
  ) async {
    final granted = await _ensureBluetoothPermissions();
    if (!granted || !await _isBluetoothOn()) {
      _logger.w('wanxiaoBridge BLE scan skipped: permission or adapter off');
      return;
    }

    final stopTimeRaw = params['stopTime'];
    final stopSeconds = stopTimeRaw is num
        ? stopTimeRaw.toInt().clamp(1, 30)
        : int.tryParse(stopTimeRaw?.toString() ?? '')?.clamp(1, 30) ?? 10;
    final filter = params['filter']?.toString() ?? '';
    final mac = params['mac']?.toString() ?? '';

    _scanCallbackId = callbackId;
    await _scanResultsSub?.cancel();

    final seenIds = <String>{};
    _scanResultsSub = FlutterBluePlus.onScanResults.listen((results) {
      final cbId = _scanCallbackId;
      if (cbId == null || cbId.isEmpty) return;
      for (final r in results) {
        final remoteId = r.device.remoteId.str;
        final name = r.advertisementData.advName.isNotEmpty
            ? r.advertisementData.advName
            : r.device.platformName;
        if (seenIds.contains(remoteId)) continue;
        if (WanxiaoBleCodec.matchesScanFilter(
          deviceName: name,
          remoteId: remoteId,
          filter: filter,
          mac: mac,
        )) {
          seenIds.add(remoteId);
          unawaited(
            _dispatch(
              cbId,
              {
                'peripheralUUID': remoteId,
                'peripheralName': name,
                'rssi': r.rssi,
              },
              keepAlive: true,
            ),
          );
        }
      }
    }, onError: (Object e) {
      _logger.w('wanxiaoBridge scan stream error: $e');
    });

    try {
      await FlutterBluePlus.stopScan();
      await FlutterBluePlus.startScan(timeout: Duration(seconds: stopSeconds));
    } catch (e) {
      _logger.w('wanxiaoBridge startScan failed: $e');
    }
  }

  Future<void> _handleStopScan(String callbackId) async {
    _scanCallbackId = null;
    await _scanResultsSub?.cancel();
    _scanResultsSub = null;
    if (!kIsWeb) {
      try {
        await FlutterBluePlus.stopScan();
      } catch (e) {
        _logger.w('wanxiaoBridge stopScan failed: $e');
      }
    }
    await _dispatch(callbackId, {'result': 1});
  }

  Future<void> _handleConnect(
    Map<String, dynamic> params,
    String callbackId,
  ) async {
    final peripheralUuid = params['peripheralUUID']?.toString() ?? '';
    if (peripheralUuid.isEmpty || kIsWeb) {
      await _dispatch(callbackId, {'result': 0});
      return;
    }

    try {
      final device = BluetoothDevice.fromId(peripheralUuid);
      await device.connect(
        license: License.nonprofit,
        timeout: const Duration(seconds: 12),
      );
      _connectedDevices[peripheralUuid] = device;
      final services = await device.discoverServices();
      final isIos = !kIsWeb && Platform.isIOS;
      final data = <Map<String, String>>[];
      for (final service in services) {
        final sUuid =
            WanxiaoBleCodec.formatGuidForPlatform(service.uuid, isIos: isIos);
        for (final ch in service.characteristics) {
          final cUuid =
              WanxiaoBleCodec.formatGuidForPlatform(ch.uuid, isIos: isIos);
          data.add({
            'serviceUUID': sUuid,
            'characteristicUUID': cUuid,
          });
        }
      }
      // app.js requires `result == 1` and `parseInt(type) > 2` with matching service/write/notify UUIDs.
      await _dispatch(callbackId, {
        'result': 1,
        'type': 3,
        'peripheralUUID': peripheralUuid,
        'data': data,
      });
    } catch (e) {
      _logger.w('wanxiaoBridge connect failed ($peripheralUuid): $e');
      await _dispatch(callbackId, {'result': 0});
    }
  }

  Future<void> _handleCancelConnection(
    Map<String, dynamic> params,
    String callbackId,
  ) async {
    final peripheralUuid = params['peripheralUUID']?.toString() ?? '';
    await _cleanupDeviceNotifications(peripheralUuid);
    final device = _connectedDevices.remove(peripheralUuid) ??
        (peripheralUuid.isNotEmpty && !kIsWeb
            ? BluetoothDevice.fromId(peripheralUuid)
            : null);
    if (device != null) {
      try {
        await device.disconnect();
      } catch (e) {
        _logger.w('wanxiaoBridge disconnect failed ($peripheralUuid): $e');
      }
    }
    await _dispatch(callbackId, {
      'result': 1,
      'peripheralUUID': peripheralUuid,
    });
  }

  Future<BluetoothCharacteristic?> _findCharacteristic(
    String peripheralUuid,
    String serviceUuid,
    String characteristicUuid,
  ) async {
    final device = _connectedDevices[peripheralUuid] ??
        BluetoothDevice.fromId(peripheralUuid);
    final services = device.servicesList.isNotEmpty
        ? device.servicesList
        : await device.discoverServices();
    for (final service in services) {
      if (serviceUuid.isNotEmpty &&
          !WanxiaoBleCodec.uuidEquals(service.uuid.str, serviceUuid)) {
        continue;
      }
      for (final ch in service.characteristics) {
        if (WanxiaoBleCodec.uuidEquals(ch.uuid.str, characteristicUuid)) {
          return ch;
        }
      }
    }
    return null;
  }

  Future<void> _handleNotifyCharacteristic(
    Map<String, dynamic> params,
    String callbackId,
  ) async {
    final peripheralUuid = params['peripheralUUID']?.toString() ?? '';
    final serviceUuid = params['serviceUUID']?.toString() ?? '';
    final characteristicUuid = params['characteristicUUID']?.toString() ?? '';
    if (peripheralUuid.isEmpty || characteristicUuid.isEmpty || kIsWeb) {
      return;
    }

    try {
      final ch = await _findCharacteristic(
        peripheralUuid,
        serviceUuid,
        characteristicUuid,
      );
      if (ch == null) {
        _logger.w(
          'wanxiaoBridge notify characteristic not found: $serviceUuid / $characteristicUuid',
        );
        return;
      }
      final subKey =
          '$peripheralUuid::${WanxiaoBleCodec.normalizeUuid(characteristicUuid)}';
      await _notifySubs.remove(subKey)?.cancel();
      await ch.setNotifyValue(true);
      _notifySubs[subKey] = ch.onValueReceived.listen((bytes) {
        final hex = WanxiaoBleCodec.bytesToHex(bytes);
        unawaited(
          _dispatch(
            callbackId,
            {
              'characteristicUUID': characteristicUuid,
              'data': hex,
            },
            keepAlive: true,
          ),
        );
      });
    } catch (e) {
      _logger.w('wanxiaoBridge notify failed: $e');
    }
  }

  Future<void> _handleWriteCharacteristic(
    Map<String, dynamic> params,
    String callbackId,
  ) async {
    final peripheralUuid = params['peripheralUUID']?.toString() ?? '';
    final serviceUuid = params['serviceUUID']?.toString() ?? '';
    final characteristicUuid = params['characteristicUUID']?.toString() ?? '';
    final dataHex = params['data']?.toString() ?? '';
    if (peripheralUuid.isEmpty ||
        characteristicUuid.isEmpty ||
        dataHex.isEmpty ||
        kIsWeb) {
      await _dispatch(callbackId, {
        'result': 0,
        'characteristicUUID': characteristicUuid,
      });
      return;
    }

    try {
      final ch = await _findCharacteristic(
        peripheralUuid,
        serviceUuid,
        characteristicUuid,
      );
      if (ch == null) {
        await _dispatch(callbackId, {
          'result': 0,
          'characteristicUUID': characteristicUuid,
        });
        return;
      }
      final bytes = WanxiaoBleCodec.hexToBytes(dataHex);
      if (bytes.isEmpty) {
        await _dispatch(callbackId, {
          'result': 0,
          'characteristicUUID': characteristicUuid,
        });
        return;
      }
      final useWithoutResponse =
          ch.properties.writeWithoutResponse && !ch.properties.write;
      try {
        await ch.write(
          bytes,
          withoutResponse: useWithoutResponse,
          allowLongWrite: !useWithoutResponse && bytes.length > 20,
        );
      } catch (e) {
        if (!useWithoutResponse && ch.properties.writeWithoutResponse) {
          _logger.w(
            'wanxiaoBridge writeWithResponse failed, retrying withoutResponse: $e',
          );
          await ch.write(bytes, withoutResponse: true);
        } else {
          rethrow;
        }
      }
      await _dispatch(callbackId, {
        'result': 1,
        'characteristicUUID': characteristicUuid,
      });
    } catch (e) {
      _logger.w('wanxiaoBridge write failed: $e');
      await _dispatch(callbackId, {
        'result': 0,
        'characteristicUUID': characteristicUuid,
      });
    }
  }

  Future<void> _handleGetLocation(String callbackId) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        await _dispatch(callbackId, {'lng': 0, 'lat': 0});
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        await _dispatch(callbackId, {'lng': 0, 'lat': 0});
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      await _dispatch(callbackId, {
        'lng': pos.longitude,
        'lat': pos.latitude,
      });
    } catch (e) {
      _logger.w('wanxiaoBridge getLocation failed: $e');
      await _dispatch(callbackId, {'lng': 0, 'lat': 0});
    }
  }

  Future<void> _cleanupDeviceNotifications(String peripheralUuid) async {
    final prefix = '$peripheralUuid::';
    final keysToRemove =
        _notifySubs.keys.where((k) => k.startsWith(prefix)).toList();
    for (final key in keysToRemove) {
      await _notifySubs.remove(key)?.cancel();
    }
  }

  /// Releases BLE subscriptions and disconnects peripherals opened by this page.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _stateCallbackId = null;
    _scanCallbackId = null;
    unawaited(_adapterStateSub?.cancel());
    unawaited(_scanResultsSub?.cancel());
    for (final sub in _notifySubs.values) {
      unawaited(sub.cancel());
    }
    _notifySubs.clear();
    if (!kIsWeb) {
      unawaited(FlutterBluePlus.stopScan().catchError((_) {}));
      for (final device in _connectedDevices.values) {
        unawaited(device.disconnect().catchError((_) {}));
      }
    }
    _connectedDevices.clear();
  }
}
