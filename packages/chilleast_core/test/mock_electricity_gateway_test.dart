import 'package:chilleast_core/chilleast_core.dart';
import 'package:test/test.dart';

void main() {
  group('MockElectricityGateway', () {
    test('returns deterministic areas, buildings, and rooms', () async {
      final gateway = MockElectricityGateway();

      final areas = await gateway.getAreas();
      expect(areas, isNotEmpty);
      expect(areas.first.name, '金岸公寓空调');

      final buildings = await gateway.getBuildings('金岸公寓空调');
      expect(buildings.map((b) => b.name), ['金岸1栋', '金岸2栋']);

      final rooms = await gateway.getRooms('金岸公寓空调', '金岸1栋');
      expect(
        rooms.any(
          (r) =>
              r.id == '81E3C6EE733048798CC518A0FAE33A03' &&
              r.name == '302' &&
              r.mertype == 'yk',
        ),
        isTrue,
      );
    });

    test('getBalance and recharge update deterministic balance and slot persistence',
        () async {
      final gateway = MockElectricityGateway();

      final before = await gateway.getBalance(
        areaName: '金岸公寓空调',
        buildingName: '金岸1栋',
        roomId: '81E3C6EE733048798CC518A0FAE33A03',
        mertype: 'yk',
        slot: 0,
      );
      final beforeAmount = double.parse(before.balance);
      expect((await gateway.getSavedBalance(slot: 0))?.balance, before.balance);

      final ok = await gateway.recharge(
        areaName: '金岸公寓空调',
        buildingName: '金岸1栋',
        roomId: '81E3C6EE733048798CC518A0FAE33A03',
        mertype: 'yk',
        amount: 50,
      );
      expect(ok, isTrue);

      final after = await gateway.getBalance(
        areaName: '金岸公寓空调',
        buildingName: '金岸1栋',
        roomId: '81E3C6EE733048798CC518A0FAE33A03',
        mertype: 'yk',
      );
      expect(double.parse(after.balance), closeTo(beforeAmount + 50, 0.001));

      final savedRoom = await gateway.getSavedRoom(slot: 0);
      expect(savedRoom?.roomName, '302');
      expect(savedRoom?.roomId, '81E3C6EE733048798CC518A0FAE33A03');
    });

    test('rejects non-positive recharge amount and supports multi-slot clearing',
        () async {
      final gateway = MockElectricityGateway();

      await expectLater(
        gateway.recharge(
          areaName: '金岸公寓空调',
          buildingName: '金岸1栋',
          roomId: '629',
          mertype: 'yk',
          amount: 0,
        ),
        throwsA(isA<CampusException>()),
      );

      await gateway.saveSavedRoom(
        const SavedElectricityRoom(
          areaName: '金岸公寓空调',
          buildingName: '金岸1栋',
          roomId: '629',
          roomName: '629',
          mertype: 'yk',
        ),
        slot: 0,
      );
      await gateway.saveSavedRoom(
        const SavedElectricityRoom(
          areaName: '东湖公寓照明',
          buildingName: '东湖公寓1栋',
          roomId: '302',
          roomName: '302',
          mertype: 'yk',
        ),
        slot: 1,
      );

      expect((await gateway.getSavedRooms()).whereType<SavedElectricityRoom>().length, 2);
      await gateway.clearSavedRoom(slot: 0);
      expect(await gateway.getSavedRoom(slot: 0), isNull);
      expect((await gateway.getSavedRoom(slot: 1))?.roomId, '302');

      await gateway.clearAllSavedRooms();
      expect(await gateway.getSavedRooms(), [null, null]);
    });
  });
}
