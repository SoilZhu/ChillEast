import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/electricity_service.dart';
import '../services/campus_card_service.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../providers/electricity_cache_provider.dart';
import '../widgets/electricity_dormitory_card.dart';
import '../widgets/electricity_amount_and_pay_section.dart';
import 'payment_result_screen.dart';
import 'campus_card_payment_sheet.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/utils/l10n_extension.dart';

class ElectricityRechargeScreen extends ConsumerStatefulWidget {
  final int initialSlot;

  const ElectricityRechargeScreen({super.key, this.initialSlot = 0});

  @override
  ConsumerState<ElectricityRechargeScreen> createState() =>
      _ElectricityRechargeScreenState();
}

class _ElectricityRechargeScreenState
    extends ConsumerState<ElectricityRechargeScreen> {
  final _logger = AppLogger.instance;
  final TextEditingController _amountController = TextEditingController();

  bool _isLoading = true;
  String? _error;

  List<ElectricityArea> _areas = [];
  final List<ElectricitySlotState> _cardSlots = [
    ElectricitySlotState(),
    ElectricitySlotState(),
  ];
  late int _expandedIndex;

  double? _selectedAmount;
  final List<double> _presetAmounts = [10, 20, 50, 100];
  CampusCardInfo? _cardInfo;
  bool _isPaying = false;

  @override
  void initState() {
    super.initState();
    _expandedIndex = widget.initialSlot.clamp(0, 1);
    _initData();
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final service = ref.read(electricityServiceProvider);
      _areas = await service.getAreas();

      for (int slot = 0; slot < 2; slot++) {
        final savedRoom = await service.getSavedRoom(slot: slot);
        final card = _cardSlots[slot];

        if (_areas.isNotEmpty) {
          ElectricityArea? targetArea;
          if (savedRoom != null && savedRoom.areaName.isNotEmpty) {
            targetArea =
                _areas.where((e) => e.name == savedRoom.areaName).firstOrNull;
          } else if (slot == 0) {
            targetArea = _areas.first;
          }
          card.selectedArea = targetArea;

          if (card.selectedArea != null) {
            card.buildings = await service.getBuildings(card.selectedArea!.name);
            ElectricityBuilding? targetBuilding;
            if (savedRoom != null && savedRoom.buildingName.isNotEmpty) {
              targetBuilding = card.buildings
                  .where((e) => e.name == savedRoom.buildingName)
                  .firstOrNull;
            } else if (slot == 0) {
              targetBuilding =
                  card.buildings.isNotEmpty ? card.buildings.first : null;
            }
            card.selectedBuilding = targetBuilding;

            if (card.selectedBuilding != null) {
              card.rooms = await service.getRooms(
                  card.selectedArea!.name, card.selectedBuilding!.name);
              ElectricityRoom? targetRoom;
              if (savedRoom != null && savedRoom.roomId.isNotEmpty) {
                targetRoom = card.rooms
                    .where((e) =>
                        e.id == savedRoom.roomId ||
                        e.name == savedRoom.roomName)
                    .firstOrNull;
              } else if (slot == 0) {
                targetRoom = card.rooms.isNotEmpty ? card.rooms.first : null;
              }
              card.selectedRoom = targetRoom;
            }
          }

          if (card.selectedRoom != null) {
            final savedBalance = await service.getSavedBalance(slot: slot);
            if (savedBalance != null) {
              card.balanceInfo = savedBalance;
            }
            _saveSlotSelection(slot);
          }
        }
      }

      // 静默后台预加载校园卡信息
      ref.read(campusCardServiceProvider).fetchRechargeInfo().then((info) {
        if (mounted) setState(() => _cardInfo = info);
      }).catchError((e) {
        _logger.w('Pre-fetching campus card info error: $e');
      });

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        for (int slot = 0; slot < 2; slot++) {
          if (_cardSlots[slot].selectedRoom != null) {
            _loadBalance(slot);
          }
        }
      }
    } catch (e) {
      _logger.e('Failed to init electricity data: $e');
      if (mounted) {
        setState(() {
          _error = context.l10n.loadListFailedRetry;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadBalance(int slot) async {
    final card = _cardSlots[slot];
    if (card.selectedArea == null ||
        card.selectedBuilding == null ||
        card.selectedRoom == null) {
      if (mounted) {
        setState(() {
          card.balanceInfo = null;
          card.balanceError = null;
          card.isLoadingBalance = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        card.isLoadingBalance = true;
        card.balanceError = null;
      });
    }

    try {
      final service = ref.read(electricityServiceProvider);
      final info = await service.getBalance(
        areaName: card.selectedArea!.name,
        buildingName: card.selectedBuilding!.name,
        roomId: card.selectedRoom!.id,
        mertype: card.selectedRoom!.mertype,
        slot: slot,
      );
      if (mounted) {
        setState(() {
          card.balanceInfo = info;
          card.isLoadingBalance = false;
        });
      }
      ref
          .read(electricityCacheProvider.notifier)
          .updateBalance(info, slot: slot);
      await service.saveSavedBalance(info, slot: slot);
    } catch (e) {
      _logger.w('Failed to load electricity balance for slot $slot: $e');
      if (mounted) {
        setState(() {
          card.balanceError = e.toString();
          card.isLoadingBalance = false;
        });
      }
    }
  }

  void _saveSlotSelection(int slot) {
    final card = _cardSlots[slot];
    if (card.selectedArea != null &&
        card.selectedBuilding != null &&
        card.selectedRoom != null) {
      final room = SavedElectricityRoom(
        areaName: card.selectedArea!.name,
        buildingName: card.selectedBuilding!.name,
        roomId: card.selectedRoom!.id,
        roomName: card.selectedRoom!.name,
        mertype: card.selectedRoom!.mertype,
      );
      ref.read(electricityServiceProvider).saveSavedRoom(room, slot: slot);
      ref
          .read(electricityCacheProvider.notifier)
          .updateRoomAndBalance(room, card.balanceInfo, slot: slot);
    }
  }

  Future<void> _onAreaChanged(int slot, String? areaName) async {
    if (areaName == null) return;
    final area = _areas.firstWhere((e) => e.name == areaName);
    setState(() {
      final card = _cardSlots[slot];
      card.selectedArea = area;
      card.selectedBuilding = null;
      card.selectedRoom = null;
      card.buildings = [];
      card.rooms = [];
      card.balanceInfo = null;
      card.balanceError = null;
    });
    try {
      final service = ref.read(electricityServiceProvider);
      final buildings = await service.getBuildings(area.name);
      if (mounted) {
        setState(() {
          final card = _cardSlots[slot];
          card.buildings = buildings;
          card.selectedBuilding = buildings.isNotEmpty ? buildings.first : null;
        });
        final selectedBuilding = _cardSlots[slot].selectedBuilding;
        if (selectedBuilding != null) {
          await _onBuildingChanged(slot, selectedBuilding.name);
        }
      }
    } catch (e) {
      _logger.w('Failed to load buildings for slot $slot: $e');
    }
  }

  Future<void> _onBuildingChanged(int slot, String? buildingName) async {
    if (buildingName == null) return;
    final card = _cardSlots[slot];
    final building = card.buildings.firstWhere((e) => e.name == buildingName);
    setState(() {
      card.selectedBuilding = building;
      card.selectedRoom = null;
      card.rooms = [];
      card.balanceInfo = null;
      card.balanceError = null;
    });
    if (card.selectedArea != null) {
      try {
        final service = ref.read(electricityServiceProvider);
        final rooms =
            await service.getRooms(card.selectedArea!.name, building.name);
        if (mounted) {
          setState(() {
            card.rooms = rooms;
            card.selectedRoom = rooms.isNotEmpty ? rooms.first : null;
          });
          _saveSlotSelection(slot);
          if (card.selectedRoom != null) {
            _loadBalance(slot);
          }
        }
      } catch (e) {
        _logger.w('Failed to load rooms for slot $slot: $e');
      }
    }
  }

  void _onRoomChanged(int slot, String? roomName) {
    if (roomName == null) return;
    final card = _cardSlots[slot];
    final room = card.rooms.firstWhere((e) => e.name == roomName);
    setState(() {
      card.selectedRoom = room;
    });
    _saveSlotSelection(slot);
    _loadBalance(slot);
  }

  Future<void> _handleClearCard(int slot) async {
    final service = ref.read(electricityServiceProvider);
    await service.clearSavedRoom(slot: slot);
    await service.clearSavedBalance(slot: slot);
    ref.read(electricityCacheProvider.notifier).clearRoom(slot: slot);

    if (mounted) {
      setState(() {
        final card = _cardSlots[slot];
        card.selectedArea = null;
        card.selectedBuilding = null;
        card.selectedRoom = null;
        card.buildings = [];
        card.rooms = [];
        card.balanceInfo = null;
        card.balanceError = null;
        card.isLoadingBalance = false;
      });
    }
  }

  void _handlePresetAmountSelect(double amount) {
    setState(() {
      _selectedAmount = amount;
      _amountController.text = amount.toStringAsFixed(0);
    });
  }

  (ElectricitySlotState, int)? _validateRechargeInput() {
    final card = _cardSlots[_expandedIndex];
    if (card.selectedArea == null ||
        card.selectedBuilding == null ||
        card.selectedRoom == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.pleaseSelectCompleteRoom)),
      );
      return null;
    }

    final amount = int.tryParse(_amountController.text);
    if (amount == null || amount < 1 || amount > 1000) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.pleaseEnterValidAmountRange)),
      );
      return null;
    }
    return (card, amount);
  }

  Future<void> _handleCampusCardRecharge() async {
    final validated = _validateRechargeInput();
    if (validated == null) return;
    final (card, amount) = validated;
    final amountText = _amountController.text;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => PaymentResultSheet(
        type: PaymentResultType.confirm,
        merchantName: context.l10n.payElectricityCampusCard,
        amount: amountText,
        onConfirm: () => Navigator.pop(context, true),
      ),
    );

    if (confirmed != true) return;
    setState(() => _isPaying = true);

    try {
      final service = ref.read(electricityServiceProvider);
      final success = await service.recharge(
        areaName: card.selectedArea!.name,
        buildingName: card.selectedBuilding!.name,
        roomId: card.selectedRoom!.id,
        roomName: card.selectedRoom!.name,
        mertype: card.selectedRoom!.mertype,
        amount: amount.toDouble(),
        slot: _expandedIndex,
      );

      if (mounted) {
        setState(() => _isPaying = false);
        if (success) {
          showModalBottomSheet(
            context: context,
            backgroundColor: Colors.transparent,
            isScrollControlled: true,
            builder: (context) => PaymentResultSheet(
              type: PaymentResultType.success,
              merchantName: context.l10n.payElectricity,
              amount: amountText,
            ),
          );
          ref.read(campusCardServiceProvider).fetchRechargeInfo();
          _loadBalance(_expandedIndex);
        } else {
          showModalBottomSheet(
            context: context,
            backgroundColor: Colors.transparent,
            isScrollControlled: true,
            builder: (context) => PaymentResultSheet(
              type: PaymentResultType.failure,
              merchantName: context.l10n.payElectricityCampusCard,
              message: context.l10n.rechargeFailedRetry,
            ),
          );
        }
      }
    } catch (e) {
      _logger.e('Recharge failed: $e');
      if (mounted) {
        setState(() => _isPaying = false);
        showModalBottomSheet(
          context: context,
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          builder: (context) => PaymentResultSheet(
            type: PaymentResultType.failure,
            merchantName: context.l10n.payElectricityCampusCard,
            message: context.l10n.rechargeFailedWithReason(e.toString()),
          ),
        );
      }
    }
  }

  Future<void> _handleThirdPartyRecharge(PaymentMethod method) async {
    final validated = _validateRechargeInput();
    if (validated == null) return;
    final (card, amount) = validated;
    final amountText = _amountController.text;

    final CampusCardInfo cardInfo;
    final cached = _cardInfo ?? ref.read(campusCardServiceProvider).cachedInfo;
    if (cached != null) {
      cardInfo = cached;
    } else {
      setState(() => _isPaying = true);
      try {
        cardInfo = await ref.read(campusCardServiceProvider).fetchRechargeInfo();
        _cardInfo = cardInfo;
      } catch (e) {
        _logger.e('Failed to fetch card info: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(context.l10n.fetchCardInfoFailed(e.toString()))),
          );
        }
        return;
      } finally {
        if (mounted) setState(() => _isPaying = false);
      }
    }

    if (!mounted) return;

    final roomDesc =
        '${card.selectedArea!.name} ${card.selectedBuilding!.name} ${card.selectedRoom!.name}';
    final rechargeFailedMsg = context.l10n.electricityRechargeFailed;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      builder: (context) => CampusCardPaymentSheet(
        amount: amountText,
        merchantName: context.l10n.payElectricityWithRoom(roomDesc),
        info: cardInfo,
        paymentMethod: method,
        successTitle: context.l10n.electricityRechargeSuccess,
        onCardRechargeSuccess: () async {
          final service = ref.read(electricityServiceProvider);
          final success = await service.recharge(
            areaName: card.selectedArea!.name,
            buildingName: card.selectedBuilding!.name,
            roomId: card.selectedRoom!.id,
            roomName: card.selectedRoom!.name,
            mertype: card.selectedRoom!.mertype,
            amount: amount.toDouble(),
            slot: _expandedIndex,
          );
          if (!success) {
            throw Exception(rechargeFailedMsg);
          }
        },
      ),
    ).then((_) {
      if (mounted) {
        ref.read(campusCardServiceProvider).fetchRechargeInfo();
        _loadBalance(_expandedIndex);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const themeColor = Color(AppConstants.primaryColorValue);
    const amberColor = Color(0xFFFFC107);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.electricityRechargeTitle,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.maybePop(context),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: themeColor))
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_error!),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _initData,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: themeColor),
                        child: Text(context.l10n.retry,
                            style: const TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (int slot = 0; slot < 2; slot++) ...[
                        ElectricityDormitoryCard(
                          slot: slot,
                          isExpanded: _expandedIndex == slot,
                          card: _cardSlots[slot],
                          areas: _areas,
                          themeColor: themeColor,
                          amberColor: amberColor,
                          onExpand: () =>
                              setState(() => _expandedIndex = slot),
                          onClear: () => _handleClearCard(slot),
                          onRefreshBalance: () => _loadBalance(slot),
                          onAreaChanged: (val) => _onAreaChanged(slot, val),
                          onBuildingChanged: (val) =>
                              _onBuildingChanged(slot, val),
                          onRoomChanged: (val) => _onRoomChanged(slot, val),
                        ),
                        SizedBox(height: slot == 0 ? 12 : 24),
                      ],
                      ElectricityAmountAndPaySection(
                        presetAmounts: _presetAmounts,
                        selectedAmount: _selectedAmount,
                        amountController: _amountController,
                        isPaying: _isPaying,
                        themeColor: themeColor,
                        onSelectPreset: _handlePresetAmountSelect,
                        onAmountChanged: (value) => setState(
                            () => _selectedAmount = double.tryParse(value)),
                        onCampusCardPay: _handleCampusCardRecharge,
                        onThirdPartyPay: _handleThirdPartyRecharge,
                      ),
                    ],
                  ),
                ),
    );
  }
}
