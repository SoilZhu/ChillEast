import 'dart:convert';
import 'package:intl/intl.dart';

/// Library seat reservation status.
enum ReserveStatus {
  reserved, // 0: 待签到 / 预约中
  inUse, // 1: 使用中 / 已签到
  temporarilyAway, // 3: 暂离
  flexibleSign, // 5: 弹性签到
  completed, // 7: 已完成 / 结束
  cancelled, // 已取消
  unknown;

  static ReserveStatus fromInt(int? val) {
    switch (val) {
      case 0:
        return ReserveStatus.reserved;
      case 1:
        return ReserveStatus.inUse;
      case 3:
        return ReserveStatus.temporarilyAway;
      case 5:
        return ReserveStatus.flexibleSign;
      case 7:
        return ReserveStatus.completed;
      default:
        return ReserveStatus.unknown;
    }
  }

  String get label {
    switch (this) {
      case ReserveStatus.reserved:
        return '待签到';
      case ReserveStatus.inUse:
        return '使用中';
      case ReserveStatus.temporarilyAway:
        return '暂离中';
      case ReserveStatus.flexibleSign:
        return '可签到';
      case ReserveStatus.completed:
        return '已结束';
      case ReserveStatus.cancelled:
        return '已取消';
      case ReserveStatus.unknown:
        return '未知';
    }
  }

  /// Whether the current status allows signing back (releasing the seat).
  bool get canSignBack {
    switch (this) {
      case ReserveStatus.inUse:
      case ReserveStatus.temporarilyAway:
      case ReserveStatus.flexibleSign:
        return true;
      case ReserveStatus.reserved:
      case ReserveStatus.completed:
      case ReserveStatus.cancelled:
      case ReserveStatus.unknown:
        return false;
    }
  }
}

int _parseInt(dynamic value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is int) return value;
  return int.tryParse(value.toString()) ?? fallback;
}

int? _parseNullableInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  return int.tryParse(value.toString());
}

DateTime _parseEpochMs(dynamic value) {
  if (value == null) return DateTime.now();
  return DateTime.fromMillisecondsSinceEpoch(_parseInt(value));
}

DateTime? _parseNullableEpochMs(dynamic value) {
  if (value == null) return null;
  return DateTime.fromMillisecondsSinceEpoch(_parseInt(value));
}

/// Library seat reservation record.
class LibraryReserveModel {
  LibraryReserveModel({
    required this.id,
    required this.roomId,
    required this.deptId,
    required this.seatNum,
    required this.startTime,
    required this.endTime,
    this.expireTime,
    this.insertTime,
    required this.status,
    required this.firstLevelName,
    required this.secondLevelName,
    required this.thirdLevelName,
    required this.today,
    this.duration,
    this.uname,
    this.uid,
  });

  final int id;
  final int roomId;
  final int deptId;
  final String seatNum;
  final DateTime startTime;
  final DateTime endTime;
  final DateTime? expireTime;
  final DateTime? insertTime;
  final int status;
  final String firstLevelName;
  final String secondLevelName;
  final String thirdLevelName;
  final String today;
  final String? duration;
  final String? uname;
  final int? uid;

  ReserveStatus get reserveStatus => ReserveStatus.fromInt(status);

  String get fullRoomName => [firstLevelName, secondLevelName, thirdLevelName]
      .where((s) => s.isNotEmpty)
      .join(' · ');

  factory LibraryReserveModel.fromJson(Map<String, dynamic> json) {
    return LibraryReserveModel(
      id: _parseInt(json['id']),
      roomId: _parseInt(json['roomId']),
      deptId: _parseInt(json['deptId']),
      seatNum: json['seatNum']?.toString() ?? '',
      startTime: _parseEpochMs(json['startTime']),
      endTime: _parseEpochMs(json['endTime']),
      expireTime: _parseNullableEpochMs(json['expireTime']),
      insertTime: _parseNullableEpochMs(json['inserttime']),
      status: _parseInt(json['status']),
      firstLevelName: json['firstLevelName']?.toString() ?? '',
      secondLevelName: json['secondLevelName']?.toString() ?? '',
      thirdLevelName: json['thirdLevelName']?.toString() ?? '',
      today: json['today']?.toString() ?? '',
      duration: json['duration']?.toString(),
      uname: json['uname']?.toString(),
      uid: _parseNullableInt(json['uid']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'roomId': roomId,
        'deptId': deptId,
        'seatNum': seatNum,
        'startTime': startTime.millisecondsSinceEpoch,
        'endTime': endTime.millisecondsSinceEpoch,
        'expireTime': expireTime?.millisecondsSinceEpoch,
        'inserttime': insertTime?.millisecondsSinceEpoch,
        'status': status,
        'firstLevelName': firstLevelName,
        'secondLevelName': secondLevelName,
        'thirdLevelName': thirdLevelName,
        'today': today,
        'duration': duration,
        'uname': uname,
        'uid': uid,
      };
}

/// Library reading room model.
class LibraryRoomModel {
  LibraryRoomModel({
    required this.id,
    required this.firstLevelName,
    required this.secondLevelName,
    required this.thirdLevelName,
    required this.capacity,
    required this.reserveBeforeDay,
    required this.reserveBeforeTime,
    required this.reserveAfterDay,
    required this.reserveAfterTime,
    required this.deptId,
    required this.gridStyle,
  });

  final int id;
  final String firstLevelName;
  final String secondLevelName;
  final String thirdLevelName;
  final int capacity;
  final int reserveBeforeDay;
  final String reserveBeforeTime;
  final int reserveAfterDay;
  final String reserveAfterTime;
  final int deptId;
  final int gridStyle;

  String get displayName =>
      thirdLevelName.isNotEmpty ? thirdLevelName : secondLevelName;
  String get floorName => secondLevelName;

  factory LibraryRoomModel.fromJson(Map<String, dynamic> json) {
    return LibraryRoomModel(
      id: _parseInt(json['id']),
      firstLevelName: json['firstLevelName']?.toString() ?? '',
      secondLevelName: json['secondLevelName']?.toString() ?? '',
      thirdLevelName: json['thirdLevelName']?.toString() ?? '',
      capacity: _parseInt(json['capacity']),
      reserveBeforeDay: _parseInt(json['reserveBeforeDay'], 1),
      reserveBeforeTime: json['reserveBeforeTime']?.toString() ?? '18:00',
      reserveAfterDay: _parseInt(json['reserveAfterDay'], -1),
      reserveAfterTime: json['reserveAfterTime']?.toString() ?? '12:00',
      deptId: _parseInt(json['deptId']),
      gridStyle: _parseInt(json['gridStyle'], 1),
    );
  }
}

/// Single seat coordinate item in a reading room grid.
class LibrarySeatItem {
  LibrarySeatItem({
    required this.id,
    required this.roomId,
    required this.seatNum,
    required this.x,
    required this.y,
    required this.reserveStatus,
  });

  final int id;
  final int roomId;
  final String seatNum;
  final int x;
  final int y;
  final int reserveStatus;

  factory LibrarySeatItem.fromJson(Map<String, dynamic> json) {
    return LibrarySeatItem(
      id: _parseInt(json['id']),
      roomId: _parseInt(json['roomId']),
      seatNum: json['seatNum']?.toString() ?? '',
      x: _parseInt(json['x']),
      y: _parseInt(json['y']),
      reserveStatus: _parseInt(json['reserveStatus']),
    );
  }
}

/// Grid obstacle / desk / label item.
class LibraryGridConfigItem {
  LibraryGridConfigItem({
    required this.x,
    required this.y,
    required this.type,
    required this.label,
  });

  final int x;
  final int y;
  final int type;
  final String label;

  factory LibraryGridConfigItem.fromJson(Map<String, dynamic> json) {
    return LibraryGridConfigItem(
      x: _parseInt(json['x']),
      y: _parseInt(json['y']),
      type: _parseInt(json['type']),
      label: json['label']?.toString() ?? '',
    );
  }
}

/// Complete seat grid data for a reading room.
class LibrarySeatGridData {
  LibrarySeatGridData({
    required this.roomId,
    required this.cols,
    required this.rows,
    required this.seats,
    required this.obstacles,
    required this.seatMapByNum,
    required this.seatMapByCoord,
    required this.obstacleMapByCoord,
  });

  final int roomId;
  final int cols;
  final int rows;
  final List<LibrarySeatItem> seats;
  final List<LibraryGridConfigItem> obstacles;
  final Map<String, LibrarySeatItem> seatMapByNum;
  final Map<String, LibrarySeatItem> seatMapByCoord;
  final Map<String, LibraryGridConfigItem> obstacleMapByCoord;

  factory LibrarySeatGridData.fromJson(Map<String, dynamic> json) {
    final otherDatas = json['otherDatas'] is Map
        ? (json['otherDatas'] as Map).cast<String, dynamic>()
        : <String, dynamic>{};
    final seatDatas = json['seatDatas'] as List<dynamic>? ?? [];

    final roomId = _parseInt(otherDatas['roomId']);
    final cols = _parseInt(otherDatas['x']);
    final rows = _parseInt(otherDatas['y']);

    final seatList = seatDatas
        .whereType<Map>()
        .map((e) => LibrarySeatItem.fromJson(e.cast<String, dynamic>()))
        .toList();

    var obstacleList = <LibraryGridConfigItem>[];
    final configRaw = otherDatas['config'];
    if (configRaw is String && configRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(configRaw);
        if (decoded is List) {
          obstacleList = decoded
              .whereType<Map>()
              .map((e) =>
                  LibraryGridConfigItem.fromJson(e.cast<String, dynamic>()))
              .toList();
        }
      } catch (_) {}
    }

    final byNum = <String, LibrarySeatItem>{};
    final byCoord = <String, LibrarySeatItem>{};
    for (final s in seatList) {
      byNum[s.seatNum] = s;
      byCoord['${s.x},${s.y}'] = s;
    }

    final obsByCoord = <String, LibraryGridConfigItem>{};
    for (final o in obstacleList) {
      obsByCoord['${o.x},${o.y}'] = o;
    }

    return LibrarySeatGridData(
      roomId: roomId,
      cols: cols,
      rows: rows,
      seats: seatList,
      obstacles: obstacleList,
      seatMapByNum: byNum,
      seatMapByCoord: byCoord,
      obstacleMapByCoord: obsByCoord,
    );
  }
}

/// Library seat system configuration.
class LibrarySeatConfig {
  LibrarySeatConfig({
    required this.deptId,
    required this.preSignDuration,
    required this.signDuration,
    required this.reserveBeforeDay,
    required this.reserveBeforeTime,
    required this.monStartTime,
    required this.monEndTime,
    required this.minReserveDuration,
    required this.maxReserveDuration,
  });

  final int deptId;
  final int preSignDuration;
  final int signDuration;
  final int reserveBeforeDay;
  final String reserveBeforeTime;
  final String monStartTime;
  final String monEndTime;
  final double minReserveDuration;
  final double maxReserveDuration;

  factory LibrarySeatConfig.fromJson(Map<String, dynamic> json) {
    final timeCfg = json['commonTimeConfig'] is Map
        ? (json['commonTimeConfig'] as Map).cast<String, dynamic>()
        : <String, dynamic>{};
    return LibrarySeatConfig(
      deptId: _parseInt(json['deptId'], 33430),
      preSignDuration: _parseInt(json['preSignDuration'], 15),
      signDuration: _parseInt(json['signDuration'], 15),
      reserveBeforeDay: _parseInt(json['reserveBeforeDay'], 1),
      reserveBeforeTime: json['reserveBeforeTime']?.toString() ?? '19:00',
      monStartTime: timeCfg['monStartTime']?.toString() ?? '07:00',
      monEndTime: timeCfg['monEndTime']?.toString() ?? '22:00',
      minReserveDuration: (json['minReserveDuration'] as num?)?.toDouble() ?? 0.5,
      maxReserveDuration: (json['reserveDuration'] as num?)?.toDouble() ?? 5.0,
    );
  }
}

/// Aggregated library seat index data.
class LibraryIndexData {
  LibraryIndexData({
    this.config,
    required this.curReserves,
    required this.nearReserves,
  });

  final LibrarySeatConfig? config;
  final List<LibraryReserveModel> curReserves;
  final List<LibraryReserveModel> nearReserves;

  LibraryReserveModel? get activeReservation =>
      curReserves.isEmpty ? null : curReserves.first;
}

/// Quick-reservation matched seat model.
class LibraryMatchedSeatModel {
  LibraryMatchedSeatModel({
    required this.roomId,
    required this.seatNum,
    required this.firstLevelName,
    required this.secondLevelName,
    required this.thirdLevelName,
    required this.startTime,
    required this.endTime,
    required this.duration,
  });

  final int roomId;
  final String seatNum;
  final String firstLevelName;
  final String secondLevelName;
  final String thirdLevelName;
  final DateTime startTime;
  final DateTime endTime;
  final String duration;

  String get fullRoomName => [firstLevelName, secondLevelName, thirdLevelName]
      .where((s) => s.isNotEmpty)
      .join(' · ');

  String get formattedTimeRange {
    final startFmt = DateFormat('HH:mm').format(startTime);
    final endFmt = DateFormat('HH:mm').format(endTime);
    return '$startFmt ~ $endFmt';
  }

  String get formattedDate => DateFormat('yyyy-MM-dd').format(startTime);

  factory LibraryMatchedSeatModel.fromJson(Map<String, dynamic> json) {
    return LibraryMatchedSeatModel(
      roomId: _parseInt(json['roomId']),
      seatNum: json['seatNum']?.toString() ?? '',
      firstLevelName: json['firstLevelName']?.toString() ?? '',
      secondLevelName: json['secondLevelName']?.toString() ?? '',
      thirdLevelName: json['thirdLevelName']?.toString() ?? '',
      startTime: _parseEpochMs(json['startTime']),
      endTime: _parseEpochMs(json['endTime']),
      duration: json['duration']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'roomId': roomId,
        'seatNum': seatNum,
        'firstLevelName': firstLevelName,
        'secondLevelName': secondLevelName,
        'thirdLevelName': thirdLevelName,
        'startTime': startTime.millisecondsSinceEpoch,
        'endTime': endTime.millisecondsSinceEpoch,
        'duration': duration,
      };
}
