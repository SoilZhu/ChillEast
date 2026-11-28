import 'package:meta/meta.dart';

/// Backward-compatible alias matching the legacy Flutter model name.
typedef ElectricityBalanceInfo = ElectricityBalance;

/// Campus or apartment area returned by `getXiaoQuList`.
@immutable
class ElectricityArea {
  const ElectricityArea({
    required this.id,
    required this.name,
  });

  factory ElectricityArea.fromJson(Map<String, dynamic> json) {
    final name = (json['xiaoqu'] ??
            json['schoolname'] ??
            json['schoolid'] ??
            json['name'] ??
            json['id'] ??
            '')
        .toString();
    final id = (json['id'] ?? name).toString();
    return ElectricityArea(
      id: id,
      name: name,
    );
  }

  final String id;
  final String name;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ElectricityArea &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => 'ElectricityArea(id: $id, name: $name)';
}

/// Dormitory building returned by `queryBuildingList`.
@immutable
class ElectricityBuilding {
  const ElectricityBuilding({
    required this.id,
    required this.name,
  });

  factory ElectricityBuilding.fromJson(Map<String, dynamic> json) {
    final name = (json['buildingname'] ??
            json['buildname'] ??
            json['buildingid'] ??
            json['buildid'] ??
            json['name'] ??
            json['id'] ??
            '')
        .toString();
    final id = (json['buildingid'] ?? json['buildid'] ?? json['id'] ?? name)
        .toString();
    return ElectricityBuilding(
      id: id,
      name: name,
    );
  }

  final String id;
  final String name;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ElectricityBuilding &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => 'ElectricityBuilding(id: $id, name: $name)';
}

/// Dormitory floor DTO for hierarchical campus address models.
@immutable
class ElectricityFloor {
  const ElectricityFloor({
    required this.id,
    required this.name,
  });

  factory ElectricityFloor.fromJson(Map<String, dynamic> json) {
    final name = (json['floorname'] ??
            json['floorid'] ??
            json['name'] ??
            json['id'] ??
            '')
        .toString();
    final id = (json['floorid'] ?? json['id'] ?? name).toString();
    return ElectricityFloor(
      id: id,
      name: name,
    );
  }

  final String id;
  final String name;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ElectricityFloor &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => 'ElectricityFloor(id: $id, name: $name)';
}

/// Dormitory room returned by `queryRoomList`.
@immutable
class ElectricityRoom {
  const ElectricityRoom({
    required this.id,
    required this.name,
    required this.mertype,
  });

  factory ElectricityRoom.fromJson(Map<String, dynamic> json) {
    final name = (json['roomname'] ??
            json['roomid'] ??
            json['name'] ??
            json['id'] ??
            '')
        .toString();
    final id = (json['roomid'] ?? json['id'] ?? name).toString();
    final mertype = (json['mertype'] ?? 'yk').toString();
    return ElectricityRoom(
      id: id,
      name: name,
      mertype: mertype,
    );
  }

  final String id;
  final String name;

  /// Meter type code: `'yk'` (prepaid) or `'rt'` (real-time).
  final String mertype;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'mertype': mertype,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ElectricityRoom &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          mertype == other.mertype;

  @override
  int get hashCode => Object.hash(id, name, mertype);

  @override
  String toString() =>
      'ElectricityRoom(id: $id, name: $name, mertype: $mertype)';
}

/// Electricity balance response returned by `queryEleAccDetail`.
@immutable
class ElectricityBalance {
  const ElectricityBalance({
    required this.balance,
    this.detail,
    this.accname,
    this.elestatus,
  });

  factory ElectricityBalance.fromJson(Map<String, dynamic> json) {
    final balanceVal = json['eledetail'] ??
        json['balance'] ??
        json['elebalance'] ??
        json['syje'] ??
        json['ye'] ??
        json['remainElec'] ??
        json['remainelec'] ??
        json['restmoney'] ??
        json['elec_balance'] ??
        '0.00';
    final accnameVal =
        (json['accname'] ?? json['roomname'] ?? json['roomdesc'])?.toString();
    final detailVal =
        (json['eleaccdetail'] ?? json['detail'] ?? accnameVal)?.toString();
    final statusVal = json['elestatus'] is int
        ? json['elestatus'] as int
        : int.tryParse(json['elestatus']?.toString() ?? '');

    return ElectricityBalance(
      balance: balanceVal.toString(),
      detail: detailVal,
      accname: accnameVal,
      elestatus: statusVal,
    );
  }

  final String balance;
  final String? detail;
  final String? accname;
  final int? elestatus;

  Map<String, dynamic> toJson() => {
        'balance': balance,
        'detail': detail,
        'accname': accname,
        'elestatus': elestatus,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ElectricityBalance &&
          runtimeType == other.runtimeType &&
          balance == other.balance &&
          detail == other.detail &&
          accname == other.accname &&
          elestatus == other.elestatus;

  @override
  int get hashCode => Object.hash(balance, detail, accname, elestatus);

  @override
  String toString() =>
      'ElectricityBalance(balance: $balance, detail: $detail, accname: $accname, elestatus: $elestatus)';
}

/// Query parameters identifying a target dormitory room.
@immutable
class ElectricityRoomQuery {
  const ElectricityRoomQuery({
    required this.areaName,
    required this.buildingName,
    required this.roomId,
    this.roomName,
    this.mertype = 'yk',
    this.slot,
  });

  factory ElectricityRoomQuery.fromJson(Map<String, dynamic> json) {
    final rawSlot = json['slot'];
    final parsedSlot =
        rawSlot is int ? rawSlot : int.tryParse(rawSlot?.toString() ?? '');
    return ElectricityRoomQuery(
      areaName: (json['areaName'] ?? json['schoolid'] ?? '').toString(),
      buildingName:
          (json['buildingName'] ?? json['buildingid'] ?? '').toString(),
      roomId: (json['roomId'] ?? json['roomid'] ?? '').toString(),
      roomName: (json['roomName'] ?? json['roomname'])?.toString(),
      mertype: (json['mertype'] ?? 'yk').toString(),
      slot: parsedSlot,
    );
  }

  final String areaName;
  final String buildingName;
  final String roomId;
  final String? roomName;
  final String mertype;
  final int? slot;

  Map<String, dynamic> toJson() => {
        'areaName': areaName,
        'buildingName': buildingName,
        'roomId': roomId,
        if (roomName != null) 'roomName': roomName,
        'mertype': mertype,
        if (slot != null) 'slot': slot,
      };

  ElectricityRoomQuery copyWith({
    String? areaName,
    String? buildingName,
    String? roomId,
    String? roomName,
    String? mertype,
    int? slot,
  }) =>
      ElectricityRoomQuery(
        areaName: areaName ?? this.areaName,
        buildingName: buildingName ?? this.buildingName,
        roomId: roomId ?? this.roomId,
        roomName: roomName ?? this.roomName,
        mertype: mertype ?? this.mertype,
        slot: slot ?? this.slot,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ElectricityRoomQuery &&
          runtimeType == other.runtimeType &&
          areaName == other.areaName &&
          buildingName == other.buildingName &&
          roomId == other.roomId &&
          roomName == other.roomName &&
          mertype == other.mertype &&
          slot == other.slot;

  @override
  int get hashCode =>
      Object.hash(areaName, buildingName, roomId, roomName, mertype, slot);

  @override
  String toString() =>
      'ElectricityRoomQuery(areaName: $areaName, buildingName: $buildingName, roomId: $roomId, roomName: $roomName, mertype: $mertype, slot: $slot)';
}

/// Persisted dormitory room selection stored in a numbered card slot.
@immutable
class SavedElectricityRoom {
  const SavedElectricityRoom({
    required this.areaName,
    required this.buildingName,
    required this.roomId,
    required this.roomName,
    required this.mertype,
  });

  factory SavedElectricityRoom.fromJson(Map<String, dynamic> json) =>
      SavedElectricityRoom(
        areaName: (json['areaName'] ?? '').toString(),
        buildingName: (json['buildingName'] ?? '').toString(),
        roomId: (json['roomId'] ?? '').toString(),
        roomName: (json['roomName'] ?? json['roomId'] ?? '').toString(),
        mertype: (json['mertype'] ?? 'yk').toString(),
      );

  final String areaName;
  final String buildingName;
  final String roomId;
  final String roomName;
  final String mertype;

  Map<String, dynamic> toJson() => {
        'areaName': areaName,
        'buildingName': buildingName,
        'roomId': roomId,
        'roomName': roomName,
        'mertype': mertype,
      };

  ElectricityRoomQuery toQuery({int? slot}) => ElectricityRoomQuery(
        areaName: areaName,
        buildingName: buildingName,
        roomId: roomId,
        roomName: roomName,
        mertype: mertype,
        slot: slot,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SavedElectricityRoom &&
          runtimeType == other.runtimeType &&
          areaName == other.areaName &&
          buildingName == other.buildingName &&
          roomId == other.roomId &&
          roomName == other.roomName &&
          mertype == other.mertype;

  @override
  int get hashCode =>
      areaName.hashCode ^
      buildingName.hashCode ^
      roomId.hashCode ^
      roomName.hashCode ^
      mertype.hashCode;

  @override
  String toString() =>
      'SavedElectricityRoom(areaName: $areaName, buildingName: $buildingName, roomId: $roomId, roomName: $roomName, mertype: $mertype)';
}
