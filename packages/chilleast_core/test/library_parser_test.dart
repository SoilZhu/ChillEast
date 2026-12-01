import 'package:chilleast_core/chilleast_core.dart';
import 'package:test/test.dart';

void main() {
  group('LibraryParser', () {
    test('parseResponseMap handles Map, JSON string, HTML error, and failure flags', () {
      final fromStr = LibraryParser.parseResponseMap('{"success":true,"data":{"ok":1}}');
      expect(fromStr['data']['ok'], 1);

      expect(
        () => LibraryParser.parseResponseMap('<html><body>Login</body></html>'),
        throwsA(isA<CampusException>()),
      );
      expect(
        () => LibraryParser.parseResponseMap({'success': false, 'msg': '座位已被占用'}),
        throwsA(isA<CampusException>()),
      );
    });

    test('extractSubmitEncFromHtml supports both attribute orders', () {
      expect(
        LibraryParser.extractSubmitEncFromHtml(
          '<input type="hidden" id="submit_enc" value="enc123" />',
        ),
        'enc123',
      );
      expect(
        LibraryParser.extractSubmitEncFromHtml(
          '<input value="enc456" id="submit_enc" />',
        ),
        'enc456',
      );
      expect(LibraryParser.extractSubmitEncFromHtml('<div>none</div>'), isNull);
    });

    test('buildReserveSignatureRaw sorts keys and appends submitEnc', () {
      final raw = LibraryParser.buildReserveSignatureRaw(
        {'seatNum': '001', 'day': '2026-12-01', 'roomId': 12},
        'secret',
      );
      expect(raw, '[day=2026-12-01][roomId=12][seatNum=001][secret]');
    });

    test('parseUsedSeats and parseLevelNames extract clean sets and deduplicated lists', () {
      final used = LibraryParser.parseUsedSeats({
        'seatReserves': [
          '001',
          {'seatNum': '002'},
        ],
      });
      expect(used, {'001', '002'});

      final levels = LibraryParser.parseLevelNames({
        'levels': [
          {'secondLevelName': '二楼'},
          {'secondLevelName': '二楼'},
          {'secondLevelName': '三楼'},
        ],
      }, 1);
      expect(levels, ['二楼', '三楼']);
    });

    test('normalizeSeatNum and buildSeatCodePageUrl format seat parameters', () {
      expect(LibraryParser.normalizeSeatNum('007'), '7');
      expect(LibraryParser.normalizeSeatNum('A12'), 'A12');

      final url = LibraryParser.buildSeatCodePageUrl(
        officeBase: 'https://office.chaoxing.com',
        roomId: 42,
        seatNum: '007',
        reserveId: 999,
      );
      final uri = Uri.parse(url);
      expect(uri.queryParameters['id'], '42');
      expect(uri.queryParameters['seatNum'], '7');
      expect(uri.queryParameters['num'], '007');
      expect(uri.queryParameters['reserveId'], '999');
      expect(uri.queryParameters['signType'], '1');
    });
  });
}
