import '../models/electricity_models.dart';

/// Pure-Dart gateway interface for dormitory electricity queries, recharges,
/// and saved room/balance persistence.
abstract interface class ElectricityGateway {
  /// Fetches available campus/apartment areas.
  Future<List<ElectricityArea>> getAreas();

  /// Fetches buildings under [areaName].
  Future<List<ElectricityBuilding>> getBuildings(String areaName);

  /// Fetches rooms under [areaName] and [buildingName].
  Future<List<ElectricityRoom>> getRooms(String areaName, String buildingName);

  /// Queries current electricity balance for a room and optionally persists it
  /// into [slot].
  Future<ElectricityBalance> getBalance({
    required String areaName,
    required String buildingName,
    required String roomId,
    required String mertype,
    int? slot,
  });

  /// Recharges [amount] RMB to the specified room using campus card balance.
  Future<bool> recharge({
    required String areaName,
    required String buildingName,
    required String roomId,
    String? roomName,
    required String mertype,
    required double amount,
    int? slot,
  });

  /// Returns the saved dormitory room for [slot] (defaults to `0`).
  Future<SavedElectricityRoom?> getSavedRoom({int slot = 0});

  /// Returns saved dormitory rooms across `[0, maxSlots)`.
  Future<List<SavedElectricityRoom?>> getSavedRooms({int maxSlots = 2});

  /// Persists [room] into [slot] (defaults to `0`).
  Future<void> saveSavedRoom(SavedElectricityRoom room, {int slot = 0});

  /// Clears saved room and balance for [slot] (defaults to `0`).
  Future<void> clearSavedRoom({int slot = 0});

  /// Clears all saved rooms and balances across `[0, maxSlots)`.
  Future<void> clearAllSavedRooms({int maxSlots = 2});

  /// Returns the saved electricity balance info for [slot] (defaults to `0`).
  Future<ElectricityBalance?> getSavedBalance({int slot = 0});

  /// Returns saved electricity balance info across `[0, maxSlots)`.
  Future<List<ElectricityBalance?>> getSavedBalances({int maxSlots = 2});

  /// Persists [info] into [slot] (defaults to `0`).
  Future<void> saveSavedBalance(ElectricityBalance info, {int slot = 0});

  /// Clears saved electricity balance info for [slot] (defaults to `0`).
  Future<void> clearSavedBalance({int slot = 0});
}
