import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/exceptions/app_exceptions.dart';
import 'library_provider.dart';

/// Tracks whether a library reservation action (check-in, check-out, cancel,
/// quick reserve) is currently in flight and coordinates state updates.
final libraryHomeActionProvider =
    NotifierProvider<LibraryHomeActionNotifier, bool>(
  LibraryHomeActionNotifier.new,
);

class LibraryHomeActionNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  Future<bool> signIn(LibraryReserveModel reserve) async {
    state = true;
    try {
      return await ref.read(libraryIndexProvider.notifier).signInSeat(reserve);
    } finally {
      state = false;
    }
  }

  Future<bool> signBack(LibraryReserveModel reserve) async {
    state = true;
    try {
      return await ref
          .read(libraryIndexProvider.notifier)
          .signBackSeat(reserve);
    } finally {
      state = false;
    }
  }

  Future<bool> cancelReservation(int reserveId) async {
    state = true;
    try {
      return await ref
          .read(libraryIndexProvider.notifier)
          .cancelReservation(reserveId);
    } finally {
      state = false;
    }
  }

  Future<LibraryReserveModel> submitQuickReservation({
    required int roomId,
    required String seatNum,
    required String day,
    required String startTime,
    required String endTime,
  }) async {
    state = true;
    try {
      final service = ref.read(libraryServiceProvider);
      final result = await service.submitReservation(
        roomId: roomId,
        seatNum: seatNum,
        day: day,
        startTime: startTime,
        endTime: endTime,
      );

      if (result.id <= 0 && result.seatNum.isEmpty) {
        throw const AppException('NO_VALID_RESERVATION');
      }

      await ref
          .read(cachedLibraryReserveProvider.notifier)
          .addOrUpdateReserve(result);
      await ref.read(libraryIndexProvider.notifier).refresh();
      return result;
    } finally {
      state = false;
    }
  }
}
