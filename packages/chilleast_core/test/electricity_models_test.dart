import 'package:chilleast_core/chilleast_core.dart';
import 'package:test/test.dart';

void main() {
  group('Electricity DTOs', () {
    test('ElectricityArea parses upstream variants and roundtrips', () {
      final fromXiaoqu = ElectricityArea.fromJson({'xiaoqu': '金岸公寓空调'});
      expect(fromXiaoqu.id, '金岸公寓空调');
      expect(fromXiaoqu.name, '金岸公寓空调');
      expect(ElectricityArea.fromJson(fromXiaoqu.toJson()), fromXiaoqu);

      final fromSchool = ElectricityArea.fromJson({'schoolname': '东湖校区'});
      expect(fromSchool.name, '东湖校区');

      final fromId = ElectricityArea.fromJson({'schoolid': '芷兰公寓'});
      expect(fromId.name, '芷兰公寓');
    });

    test('ElectricityBuilding parses upstream variants and roundtrips', () {
      final b1 = ElectricityBuilding.fromJson({
        'buildingid': 'B01',
        'buildingname': '金岸1栋',
      });
      expect(b1.id, 'B01');
      expect(b1.name, '金岸1栋');
      expect(ElectricityBuilding.fromJson(b1.toJson()), b1);

      final b2 = ElectricityBuilding.fromJson({
        'buildid': 'B02',
        'buildname': '金岸2栋',
      });
      expect(b2.id, 'B02');
      expect(b2.name, '金岸2栋');
    });

    test('ElectricityFloor parses and roundtrips', () {
      final floor = ElectricityFloor.fromJson({
        'floorid': 'F3',
        'floorname': '3楼',
      });
      expect(floor.id, 'F3');
      expect(floor.name, '3楼');
      expect(ElectricityFloor.fromJson(floor.toJson()), floor);
    });

    test('ElectricityRoom parses upstream variants, defaults, and roundtrips',
        () {
      final r1 = ElectricityRoom.fromJson({
        'roomid': 'HASH_01',
        'roomname': '302',
        'mertype': 'rt',
      });
      expect(r1.id, 'HASH_01');
      expect(r1.name, '302');
      expect(r1.mertype, 'rt');
      expect(ElectricityRoom.fromJson(r1.toJson()), r1);

      final r2 = ElectricityRoom.fromJson({});
      expect(r2.id, '');
      expect(r2.name, '');
      expect(r2.mertype, 'yk');
    });

    test('ElectricityBalance and ElectricityBalanceInfo alias work identically',
        () {
      final harResult = {
        'elestatus': 1,
        'eledetail': 38.52,
        'accname': 'XS-JA-1-629(学生公寓空调.金岸1栋.629)',
      };
      final balance = ElectricityBalance.fromJson(harResult);
      final info = ElectricityBalanceInfo.fromJson(harResult);
      expect(balance, info);
      expect(balance.balance, '38.52');
      expect(balance.accname, 'XS-JA-1-629(学生公寓空调.金岸1栋.629)');
      expect(balance.elestatus, 1);
      expect(ElectricityBalance.fromJson(balance.toJson()), balance);

      final alt = ElectricityBalance.fromJson({
        'syje': '88.88',
        'elestatus': '0',
      });
      expect(alt.balance, '88.88');
      expect(alt.elestatus, 0);
    });

    test('ElectricityRoomQuery and SavedElectricityRoom roundtrip and copy', () {
      const room = SavedElectricityRoom(
        areaName: '金岸公寓空调',
        buildingName: '金岸1栋',
        roomId: '81E3C6EE733048798CC518A0FAE33A03',
        roomName: '302',
        mertype: 'yk',
      );
      expect(SavedElectricityRoom.fromJson(room.toJson()), room);

      final query = room.toQuery(slot: 1);
      expect(query.slot, 1);
      expect(ElectricityRoomQuery.fromJson(query.toJson()), query);

      final updated = query.copyWith(roomName: '303', mertype: 'rt');
      expect(updated.roomName, '303');
      expect(updated.mertype, 'rt');
      expect(updated.areaName, '金岸公寓空调');
    });
  });
}
