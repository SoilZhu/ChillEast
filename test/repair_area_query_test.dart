import 'package:ChillEast/features/repairs/services/repair_area_query.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RepairAreaQuery', () {
    test('detects area and building fields by label', () {
      const area = RepairField(
        name: 'qy',
        label: '报修区域',
        editor: 'lookup',
        required: true,
        hidden: false,
        readonly: false,
      );
      const building = RepairField(
        name: 'ld',
        label: '所在楼栋',
        editor: 'reference',
        required: true,
        hidden: false,
        readonly: false,
      );
      const buildingAlt = RepairField(
        name: 'ld2',
        label: '所在楼宇',
        editor: 'reference',
        required: true,
        hidden: false,
        readonly: false,
      );
      const description = RepairField(
        name: 'wtmsh',
        label: '问题描述',
        editor: 'textarea',
        required: true,
        hidden: false,
        readonly: false,
      );

      expect(RepairAreaQuery.isAreaField(area), isTrue);
      expect(RepairAreaQuery.isBuildingField(building), isTrue);
      expect(RepairAreaQuery.isBuildingField(buildingAlt), isTrue);
      expect(RepairAreaQuery.isBuildingField(area), isFalse);
      expect(RepairAreaQuery.isBuildingField(description), isFalse);
    });

    test('reference query includes quyu filter', () {
      final params = RepairAreaQuery.referenceParams(
        areaCode: 'xssszl',
        query: '芷兰',
      );
      expect(params['pageSize'], 100);
      final filter = params['filter'] as Map<String, dynamic>;
      final attribute = filter['attribute'] as Map<String, dynamic>;
      final andList = attribute['and'] as List<dynamic>;
      final simple = (andList.first as Map<String, dynamic>)['simple']
          as Map<String, dynamic>;
      expect(simple, {
        'name': 'quyu',
        'operator': 'eq',
        'value': 'xssszl',
      });
      expect(filter['query'], '芷兰');
    });

    test('lookup query includes lookup_type and quyu', () {
      final params = RepairAreaQuery.lookupParams(
        lookupType: 'building-lookup',
        areaCode: 'xssszl',
      );
      final filter = params['filter'] as Map<String, dynamic>;
      final attribute = filter['attribute'] as Map<String, dynamic>;
      final andList = attribute['and'] as List<dynamic>;
      final conditions = andList
          .map((e) => (e as Map<String, dynamic>)['simple'])
          .toList();
      expect(
        conditions.any((e) =>
            e['name'] == 'lookup_type' && e['value'] == 'building-lookup'),
        isTrue,
      );
      expect(
        conditions.any((e) =>
            e['name'] == 'quyu' && e['value'] == 'xssszl'),
        isTrue,
      );
    });

    test('reference results keep only buildings for the selected area', () {
      final result = {
        'data': [
          {
            'id': 'dorm-1',
            'display_name': '芷兰1栋',
            'quyu': 'xssszl',
          },
          {
            'id': 'teach-4',
            'display_name': '04第4教学楼',
            'quyu': 'jxj',
          },
          {
            'id': 'dorm-2',
            'display_name': '芷兰2栋',
            'name_path': '学生公寓/芷兰/芷兰2栋',
          },
        ],
      };

      final choices = RepairAreaQuery.parseReferenceChoices(
        result,
        areaCode: 'xssszl',
        areaLabel: '学生（公寓）宿舍-芷兰',
      );
      expect(choices.map((e) => e.label), ['芷兰1栋', '芷兰2栋']);
    });

    test('lookup results use name as value and filter by area', () {
      final result = {
        'data': [
          {'name': 'dorm-a', 'display_name': '芷兰1栋', 'quyu': 'xssszl'},
          {'name': 'teach-a', 'display_name': '04第4教学楼', 'quyu': 'jxj'},
        ],
      };
      final choices = RepairAreaQuery.parseLookupChoices(
        result,
        areaCode: 'xssszl',
      );
      expect(choices.single.id, 'dorm-a');
      expect(choices.single.label, '芷兰1栋');
    });
  });
}
