import 'package:ChillEast/features/workspace/services/campus_card_service.dart';
import 'package:ChillEast/features/workspace/services/wanxiao_ble_bridge.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WanxiaoBleCodec', () {
    test('bytesToHex and hexToBytes round-trip', () {
      const sample = [0x00, 0x0a, 0x27, 0xff, 0x12];
      final hex = WanxiaoBleCodec.bytesToHex(sample);
      expect(hex, '000a27ff12');
      expect(WanxiaoBleCodec.hexToBytes(hex), sample);
      expect(WanxiaoBleCodec.hexToBytes('00 0A:27 ff 12'), sample);
    });

    test('hexToBytes returns empty list on odd-length or empty input', () {
      expect(WanxiaoBleCodec.hexToBytes(''), isEmpty);
      expect(WanxiaoBleCodec.hexToBytes('abc'), isEmpty);
    });

    test('uuidEquals matches 16-bit and 128-bit forms', () {
      expect(
        WanxiaoBleCodec.uuidEquals(
          'FF12',
          '0000ff12-0000-1000-8000-00805f9b34fb',
        ),
        isTrue,
      );
      expect(
        WanxiaoBleCodec.uuidEquals(
          '6E400002-B5A3-F393-E0A9-E50E24DCCA9E',
          '6e400002-b5a3-f393-e0a9-e50e24dcca9e',
        ),
        isTrue,
      );
      expect(WanxiaoBleCodec.uuidEquals('FF01', 'FF02'), isFalse);
    });

    test('formatGuidForPlatform shortens Bluetooth SIG UUID on iOS only', () {
      final guid = Guid('0000ff12-0000-1000-8000-00805f9b34fb');
      expect(WanxiaoBleCodec.formatGuidForPlatform(guid, isIos: true), 'FF12');
      expect(
        WanxiaoBleCodec.formatGuidForPlatform(guid, isIos: false),
        '0000FF12-0000-1000-8000-00805F9B34FB',
      );
    });

    test('matchesScanFilter matches by name substring or mac', () {
      expect(
        WanxiaoBleCodec.matchesScanFilter(
          deviceName: 'WanxiaoLock_01',
          remoteId: 'AA:BB:CC:DD:EE:FF',
          filter: 'wanxiaolock',
        ),
        isTrue,
      );
      expect(
        WanxiaoBleCodec.matchesScanFilter(
          deviceName: 'OtherDevice',
          remoteId: 'AA:BB:CC:DD:EE:FF',
          mac: 'aabbccddeeff',
        ),
        isTrue,
      );
      expect(
        WanxiaoBleCodec.matchesScanFilter(
          deviceName: 'OtherDevice',
          remoteId: '11:22:33:44:55:66',
          filter: 'WanxiaoLock',
          mac: 'AA:BB:CC:DD:EE:FF',
        ),
        isFalse,
      );
    });
  });

  group('CampusCardService.getKeychainUrl', () {
    test('returns null when openid is unavailable', () {
      final service = CampusCardService();
      expect(service.getKeychainUrl(), isNull);
    });
  });
}
