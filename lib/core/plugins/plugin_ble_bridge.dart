import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import 'plugin_manifest.dart';

/// Callback invoked when a subscribed BLE characteristic pushes a notification.
typedef PluginBleNotifyCallback = void Function({
  required String deviceId,
  required String serviceUuid,
  required String characteristicUuid,
  required String hex,
});

/// Exception thrown when a plugin BLE request violates policy or fails.
class PluginBleException implements Exception {
  final String message;
  const PluginBleException(this.message);

  @override
  String toString() => 'PluginBleException: $message';
}

/// Scoped, permission-checked BLE bridge for a single running plugin instance.
///
/// Automatically stops scanning, cancels characteristic subscriptions, and
/// disconnects any devices opened by this plugin on [dispose].
class PluginBleBridge {
  static const int _maxScanTimeoutMs = 15000;
  static const int _defaultScanTimeoutMs = 5000;
  static const int _defaultConnectTimeoutMs = 10000;

  final PluginManifest manifest;
  final PluginBleNotifyCallback? onNotify;

  final Map<String, BluetoothDevice> _connectedDevices = {};
  final Map<String, StreamSubscription<List<int>>> _notifySubscriptions = {};
  bool _disposed = false;

  PluginBleBridge({
    required this.manifest,
    this.onNotify,
  });

  /// Encodes raw bytes to lowercase hexadecimal string.
  static String bytesToHex(List<int> bytes) {
    final buffer = StringBuffer();
    for (final b in bytes) {
      buffer.write((b & 0xFF).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  /// Decodes a hexadecimal string (whitespace and `:` ignored) into bytes.
  static List<int> hexToBytes(String hex) {
    final cleaned = hex.replaceAll(RegExp(r'[\s:\-]'), '');
    if (cleaned.isEmpty || cleaned.length.isOdd) {
      throw const PluginBleException('Hex payload must have an even number of digits');
    }
    final bytes = <int>[];
    for (var i = 0; i < cleaned.length; i += 2) {
      final value = int.tryParse(cleaned.substring(i, i + 2), radix: 16);
      if (value == null) {
        throw PluginBleException('Invalid hex byte at index $i');
      }
      bytes.add(value);
    }
    return bytes;
  }

  /// Checks whether [serviceUuid] is permitted by [allowedServices].
  /// An empty [allowedServices] list means all services are allowed.
  static bool isServiceAllowed(
    String serviceUuid,
    List<String> allowedServices,
  ) {
    if (allowedServices.isEmpty) return true;
    final normalized = serviceUuid.trim().toLowerCase();
    return allowedServices.any((s) => s.trim().toLowerCase() == normalized);
  }

  void _requireBlePermission() {
    if (!manifest.hasPermission(PluginPermission.ble)) {
      throw PluginBleException(
        'Plugin "${manifest.id}" did not declare the "ble" permission',
      );
    }
  }

  void _requireServiceAllowed(String serviceUuid) {
    if (!isServiceAllowed(serviceUuid, manifest.allowedBleServices)) {
      throw PluginBleException(
        'BLE service "$serviceUuid" is not allowed by manifest',
      );
    }
  }

  Future<void> _ensurePermissions() async {
    if (kIsWeb) return;
    if (Platform.isAndroid) {
      final statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
      ].request();
      final scanGranted = statuses[Permission.bluetoothScan]?.isGranted ?? false;
      final connectGranted =
          statuses[Permission.bluetoothConnect]?.isGranted ?? false;
      if (!scanGranted || !connectGranted) {
        throw const PluginBleException('Bluetooth permissions denied');
      }
    }
  }

  Future<dynamic> handle(String action, Map<String, dynamic> payload) async {
    _requireBlePermission();
    switch (action) {
      case 'ble.isSupported':
        return isSupported();
      case 'ble.scan':
        return scan(payload);
      case 'ble.stopScan':
        return stopScan();
      case 'ble.connect':
        return connect(payload);
      case 'ble.read':
        return read(payload);
      case 'ble.write':
        return write(payload);
      case 'ble.subscribe':
        return subscribe(payload);
      case 'ble.unsubscribe':
        return unsubscribe(payload);
      case 'ble.disconnect':
        return disconnect(payload);
      default:
        throw UnsupportedError('Unknown BLE action: $action');
    }
  }

  Future<bool> isSupported() async {
    if (kIsWeb) return false;
    return FlutterBluePlus.isSupported;
  }

  Future<List<Map<String, dynamic>>> scan(Map<String, dynamic> payload) async {
    await _ensurePermissions();
    final supported = await isSupported();
    if (!supported) {
      throw const PluginBleException('Bluetooth LE is not supported on this device');
    }

    final rawTimeout = payload['timeoutMs'];
    final timeoutMs = rawTimeout is int
        ? rawTimeout.clamp(1000, _maxScanTimeoutMs)
        : _defaultScanTimeoutMs;

    final requestedUuids = <Guid>[];
    final rawServices = payload['serviceUuids'];
    if (rawServices is List) {
      for (final item in rawServices) {
        if (item is! String) continue;
        final uuid = item.trim().toLowerCase();
        if (uuid.isEmpty) continue;
        _requireServiceAllowed(uuid);
        requestedUuids.add(Guid(uuid));
      }
    } else if (manifest.allowedBleServices.isNotEmpty) {
      for (final uuid in manifest.allowedBleServices) {
        requestedUuids.add(Guid(uuid));
      }
    }

    final found = <String, Map<String, dynamic>>{};
    final sub = FlutterBluePlus.onScanResults.listen((results) {
      for (final r in results) {
        final id = r.device.remoteId.str;
        final name = r.advertisementData.advName.isNotEmpty
            ? r.advertisementData.advName
            : r.device.platformName;
        found[id] = {
          'id': id,
          'name': name,
          'rssi': r.rssi,
          'serviceUuids': r.advertisementData.serviceUuids
              .map((g) => g.str.toLowerCase())
              .toList(),
        };
      }
    });

    try {
      await FlutterBluePlus.startScan(
        withServices: requestedUuids,
        timeout: Duration(milliseconds: timeoutMs),
      );
      await FlutterBluePlus.isScanning
          .firstWhere((scanning) => !scanning)
          .timeout(
            Duration(milliseconds: timeoutMs + 2000),
            onTimeout: () => false,
          );
    } finally {
      await sub.cancel();
    }
    return found.values.toList();
  }

  Future<bool> stopScan() async {
    await FlutterBluePlus.stopScan();
    return true;
  }

  Future<List<Map<String, dynamic>>> connect(
    Map<String, dynamic> payload,
  ) async {
    await _ensurePermissions();
    final deviceId = (payload['deviceId'] as String? ?? '').trim();
    if (deviceId.isEmpty) {
      throw const PluginBleException('deviceId is required');
    }
    final rawTimeout = payload['timeoutMs'];
    final timeoutMs = rawTimeout is int
        ? rawTimeout.clamp(2000, 30000)
        : _defaultConnectTimeoutMs;

    final device = BluetoothDevice.fromId(deviceId);
    await device.connect(
      timeout: Duration(milliseconds: timeoutMs),
      license: License.free,
    );
    _connectedDevices[deviceId] = device;

    final services = await device.discoverServices();
    final summary = <Map<String, dynamic>>[];
    for (final svc in services) {
      final svcUuid = svc.uuid.str.toLowerCase();
      if (!isServiceAllowed(svcUuid, manifest.allowedBleServices)) continue;
      summary.add({
        'uuid': svcUuid,
        'characteristics': svc.characteristics
            .map((c) => {
                  'uuid': c.uuid.str.toLowerCase(),
                  'read': c.properties.read,
                  'write': c.properties.write,
                  'writeWithoutResponse': c.properties.writeWithoutResponse,
                  'notify': c.properties.notify,
                  'indicate': c.properties.indicate,
                })
            .toList(),
      });
    }
    return summary;
  }

  Future<BluetoothCharacteristic> _findCharacteristic(
    String deviceId,
    String serviceUuid,
    String characteristicUuid,
  ) async {
    _requireServiceAllowed(serviceUuid);
    final device = _connectedDevices[deviceId];
    if (device == null) {
      throw PluginBleException('Device "$deviceId" is not connected');
    }
    final targetSvc = serviceUuid.trim().toLowerCase();
    final targetChar = characteristicUuid.trim().toLowerCase();
    final services = await device.discoverServices();
    for (final svc in services) {
      if (svc.uuid.str.toLowerCase() != targetSvc) continue;
      for (final ch in svc.characteristics) {
        if (ch.uuid.str.toLowerCase() == targetChar) return ch;
      }
    }
    throw PluginBleException(
      'Characteristic "$characteristicUuid" not found in service "$serviceUuid"',
    );
  }

  Future<Map<String, dynamic>> read(Map<String, dynamic> payload) async {
    final deviceId = (payload['deviceId'] as String? ?? '').trim();
    final serviceUuid = (payload['serviceUuid'] as String? ?? '').trim();
    final charUuid = (payload['characteristicUuid'] as String? ?? '').trim();
    final ch = await _findCharacteristic(deviceId, serviceUuid, charUuid);
    final bytes = await ch.read();
    return {'hex': bytesToHex(bytes)};
  }

  Future<bool> write(Map<String, dynamic> payload) async {
    final deviceId = (payload['deviceId'] as String? ?? '').trim();
    final serviceUuid = (payload['serviceUuid'] as String? ?? '').trim();
    final charUuid = (payload['characteristicUuid'] as String? ?? '').trim();
    final hex = payload['hex'] as String? ?? '';
    final withoutResponse = (payload['withoutResponse'] as bool?) ?? false;
    final ch = await _findCharacteristic(deviceId, serviceUuid, charUuid);
    await ch.write(hexToBytes(hex), withoutResponse: withoutResponse);
    return true;
  }

  String _subKey(String deviceId, String serviceUuid, String charUuid) =>
      '$deviceId|${serviceUuid.toLowerCase()}|${charUuid.toLowerCase()}';

  Future<bool> subscribe(Map<String, dynamic> payload) async {
    final deviceId = (payload['deviceId'] as String? ?? '').trim();
    final serviceUuid = (payload['serviceUuid'] as String? ?? '').trim();
    final charUuid = (payload['characteristicUuid'] as String? ?? '').trim();
    final ch = await _findCharacteristic(deviceId, serviceUuid, charUuid);
    final key = _subKey(deviceId, serviceUuid, charUuid);
    await _notifySubscriptions.remove(key)?.cancel();
    await ch.setNotifyValue(true);
    _notifySubscriptions[key] = ch.onValueReceived.listen((bytes) {
      if (_disposed) return;
      onNotify?.call(
        deviceId: deviceId,
        serviceUuid: serviceUuid.toLowerCase(),
        characteristicUuid: charUuid.toLowerCase(),
        hex: bytesToHex(bytes),
      );
    });
    return true;
  }

  Future<bool> unsubscribe(Map<String, dynamic> payload) async {
    final deviceId = (payload['deviceId'] as String? ?? '').trim();
    final serviceUuid = (payload['serviceUuid'] as String? ?? '').trim();
    final charUuid = (payload['characteristicUuid'] as String? ?? '').trim();
    final key = _subKey(deviceId, serviceUuid, charUuid);
    await _notifySubscriptions.remove(key)?.cancel();
    try {
      final ch = await _findCharacteristic(deviceId, serviceUuid, charUuid);
      await ch.setNotifyValue(false);
    } catch (_) {}
    return true;
  }

  Future<bool> disconnect(Map<String, dynamic> payload) async {
    final deviceId = (payload['deviceId'] as String? ?? '').trim();
    final device = _connectedDevices.remove(deviceId);
    final keysToCancel = _notifySubscriptions.keys
        .where((k) => k.startsWith('$deviceId|'))
        .toList();
    for (final k in keysToCancel) {
      await _notifySubscriptions.remove(k)?.cancel();
    }
    if (device != null) {
      await device.disconnect();
    }
    return true;
  }

  Future<void> dispose() async {
    _disposed = true;
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}
    for (final sub in _notifySubscriptions.values) {
      try {
        await sub.cancel();
      } catch (_) {}
    }
    _notifySubscriptions.clear();
    for (final device in _connectedDevices.values) {
      try {
        await device.disconnect();
      } catch (_) {}
    }
    _connectedDevices.clear();
  }
}
