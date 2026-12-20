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

/// Requests platform BLE permissions required for scanning/connecting.
Future<bool> ensureWanxiaoBluetoothPermissions(Logger logger) async {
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
    logger.w('wanxiaoBridge permission request failed: $e');
    return false;
  }
}

/// Resolves current GPS coordinates formatted for `window.wanxiao.getLocation`.
Future<Map<String, dynamic>> resolveWanxiaoLocation(Logger logger) async {
  try {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return const {'lng': 0, 'lat': 0};
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return const {'lng': 0, 'lat': 0};
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 8),
      ),
    );
    return {'lng': pos.longitude, 'lat': pos.latitude};
  } catch (e) {
    logger.w('wanxiaoBridge getLocation failed: $e');
    return const {'lng': 0, 'lat': 0};
  }
}

/// Builds the `AT_DOCUMENT_START` script injecting `window.wanxiao`.
UserScript buildWanxiaoBridgeUserScript(String handlerName) {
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
