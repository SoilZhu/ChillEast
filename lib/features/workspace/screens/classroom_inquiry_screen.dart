import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/l10n_extension.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../services/classroom_service.dart';
import 'classroom_borrow_records_screen.dart';
import 'classroom_borrow_screen.dart';

class _NodePeriodOption {
  const _NodePeriodOption({required this.value, required this.label});

  final String value;
  final String label;
}

class ClassroomInquiryScreen extends ConsumerStatefulWidget {
  const ClassroomInquiryScreen({super.key});

  @override
  ConsumerState<ClassroomInquiryScreen> createState() =>
      _ClassroomInquiryScreenState();
}

class _ClassroomInquiryScreenState
    extends ConsumerState<ClassroomInquiryScreen> {
  ClassroomInquiryOptions? _options;
  List<ClassroomBuilding> _buildings = [];
  List<_NodePeriodOption> _nodeOptions = [];
  bool _loadingOptions = true;
  bool _loadingBuildings = false;
  bool _searching = false;
  bool _hasSearched = false;
  String? _errorMessage;
  List<ClassroomModel> _classrooms = [];

  DateTime _selectedDate = DateTime.now();
  String _selectedCampusId = '';
  String _selectedBuildingId = '';
  String? _selectedNodeId;
  String _selectedRoomTypeCode = '';

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  Future<void> _loadOptions() async {
    setState(() {
      _loadingOptions = true;
      _errorMessage = null;
    });
    try {
      final options = await ref.read(classroomServiceProvider).fetchOptions();
      if (!mounted) return;
      final nodeOptions = _buildNodePeriodOptions(options.nodes);
      final clampedDate = _clampDateToRange(_selectedDate, options.dateRange);
      setState(() {
        _options = options;
        _buildings = options.buildings;
        _nodeOptions = nodeOptions;
        _selectedDate = clampedDate;
        _selectedCampusId = '';
        _selectedBuildingId =
            options.buildings.isNotEmpty ? options.buildings.first.buildingId : '';
        _selectedNodeId =
            nodeOptions.isNotEmpty ? nodeOptions.first.value : null;
        _selectedRoomTypeCode = '';
        _loadingOptions = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingOptions = false;
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _onCampusChanged(String? campusId) async {
    final nextCampusId = campusId ?? '';
    if (nextCampusId == _selectedCampusId) return;
    setState(() {
      _selectedCampusId = nextCampusId;
      _loadingBuildings = true;
    });
    try {
      final buildings = await ref
          .read(classroomServiceProvider)
          .fetchBuildings(campusId: nextCampusId);
      if (!mounted) return;
      setState(() {
        _buildings = buildings;
        final stillExists =
            buildings.any((b) => b.buildingId == _selectedBuildingId);
        if (!stillExists) {
          _selectedBuildingId =
              buildings.isNotEmpty ? buildings.first.buildingId : '';
        }
        _loadingBuildings = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingBuildings = false;
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final range = _options?.dateRange;
    final firstDate = range?.startDate ?? DateTime(now.year - 1);
    final lastDate = range?.endDate ?? DateTime(now.year + 1);
    final initialDate = _clampDateToRange(_selectedDate, range);

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _search() async {
    final nodeId = _selectedNodeId;
    if (nodeId == null || nodeId.isEmpty) return;

    setState(() {
      _searching = true;
      _hasSearched = true;
      _errorMessage = null;
    });

    try {
      final results = await ref.read(classroomServiceProvider).queryClassrooms(
            date: _formatDate(_selectedDate),
            nodeId: nodeId,
            buildingId: _selectedBuildingId,
            roomTypeCode: _selectedRoomTypeCode,
          );
      if (!mounted) return;
      setState(() {
        _classrooms = results;
        _searching = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _errorMessage = e.toString();
      });
    }
  }

  DateTime _clampDateToRange(DateTime date, ClassroomDateRange? range) {
    final normalized = DateTime(date.year, date.month, date.day);
    if (range == null) return normalized;
    if (normalized.isBefore(range.startDate)) return range.startDate;
    if (normalized.isAfter(range.endDate)) return range.endDate;
    return normalized;
  }

  String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  List<_NodePeriodOption> _buildNodePeriodOptions(List<ClassroomNode> nodes) {
    final nodeIds = nodes.map((e) => e.nodeId).toSet();
    final options = <_NodePeriodOption>[];
    const standardPairs = [
      ('01', '02'),
      ('03', '04'),
      ('05', '06'),
      ('07', '08'),
      ('09', '10'),
      ('11', '12'),
    ];

    for (final pair in standardPairs) {
      if (nodeIds.contains(pair.$1) && nodeIds.contains(pair.$2)) {
        options.add(
          _NodePeriodOption(
            value: '${pair.$1}${pair.$2}',
            label: '${pair.$1}-${pair.$2}',
          ),
        );
      }
    }

    for (final node in nodes) {
      options.add(
        _NodePeriodOption(
          value: node.nodeId,
          label: node.nodeName.isNotEmpty ? node.nodeName : node.nodeId,
        ),
      );
    }

    return options;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(context.l10n.classroomInquiry),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        surfaceTintColor: Theme.of(context).scaffoldBackgroundColor,
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: context.l10n.borrowClassroomRecords,
            onPressed: _openBorrowRecords,
          ),
        ],
      ),
      body: _loadingOptions
          ? const Center(child: CircularProgressIndicator())
          : _options == null
              ? _buildErrorState()
              : Column(
                  children: [
                    _buildSearchPanel(),
                    if (_errorMessage != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    Expanded(
                      child: _searching
                          ? const Center(child: CircularProgressIndicator())
                          : _buildResultList(),
                    ),
                  ],
                ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _errorMessage ?? context.l10n.loadListFailedRetry,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadOptions,
              child: Text(context.l10n.query),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchPanel() {
    final options = _options!;
    final campusItems = <DropdownMenuItem<String>>[
      DropdownMenuItem(
        value: '',
        child: Text(context.l10n.all, style: const TextStyle(fontSize: 14)),
      ),
      ...options.campuses.map(
        (c) => DropdownMenuItem(
          value: c.campusId,
          child: Text(c.campusName, style: const TextStyle(fontSize: 14)),
        ),
      ),
    ];

    final buildingItems = <DropdownMenuItem<String>>[
      DropdownMenuItem(
        value: '',
        child: Text(context.l10n.all, style: const TextStyle(fontSize: 14)),
      ),
      ..._buildings.map(
        (b) => DropdownMenuItem(
          value: b.buildingId,
          child: Text(
            b.buildingName,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14),
          ),
        ),
      ),
    ];

    final nodeItems = _nodeOptions
        .map(
          (n) => DropdownMenuItem(
            value: n.value,
            child: Text(n.label, style: const TextStyle(fontSize: 14)),
          ),
        )
        .toList();

    final roomTypeItems = <DropdownMenuItem<String>>[
      DropdownMenuItem(
        value: '',
        child: Text(context.l10n.all, style: const TextStyle(fontSize: 14)),
      ),
      ...options.roomTypes.map(
        (t) => DropdownMenuItem(
          value: t.code,
          child: Text(
            t.name,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14),
          ),
        ),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _buildDatePickerField(context.l10n.queryDate)),
              const SizedBox(width: 12),
              Expanded(
                child: _buildDropdown<String>(
                  label: context.l10n.periodSlot,
                  value: _selectedNodeId,
                  items: nodeItems,
                  onChanged: (val) => setState(() => _selectedNodeId = val),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildDropdown<String>(
                  label: context.l10n.campus,
                  value: _selectedCampusId,
                  items: campusItems,
                  onChanged: _onCampusChanged,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildDropdown<String>(
                  label: context.l10n.building,
                  value: _loadingBuildings ? null : _selectedBuildingId,
                  items: buildingItems,
                  onChanged: _loadingBuildings
                      ? null
                      : (val) => setState(() => _selectedBuildingId = val ?? ''),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: _buildDropdown<String>(
                  label: context.l10n.classroomType,
                  value: _selectedRoomTypeCode,
                  items: roomTypeItems,
                  onChanged: (val) =>
                      setState(() => _selectedRoomTypeCode = val ?? ''),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                height: 40,
                child: ElevatedButton.icon(
                  onPressed: _search,
                  icon: const Icon(Icons.search, size: 18),
                  label: Text(context.l10n.query),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF09C489),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDatePickerField(String label) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 4),
        InkWell(
          onTap: _pickDate,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: isDark ? Colors.black : Colors.white,
              border: Border.all(color: Colors.grey[300]!),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatDate(_selectedDate),
                  style: const TextStyle(fontSize: 14),
                ),
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 16,
                  color: Colors.grey,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown<T>({
    required String label,
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?>? onChanged,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 4),
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: isDark ? Colors.black : Colors.white,
            border: Border.all(color: Colors.grey[300]!),
            borderRadius: BorderRadius.circular(6),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isExpanded: true,
              dropdownColor: isDark ? Colors.black : Colors.white,
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResultList() {
    if (_classrooms.isEmpty) {
      if (!_searching && _hasSearched) {
        return Center(
          child: Text(
            context.l10n.noData,
            style: TextStyle(color: Colors.grey[400]),
          ),
        );
      }
      return const SizedBox();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: _classrooms.length,
      itemBuilder: (context, index) {
        final room = _classrooms[index];
        final metaParts = <String>[
          context.l10n.capacityCount(room.zws),
          if (room.buildingName.isNotEmpty) room.buildingName,
          if (room.idleTime.isNotEmpty) room.idleTime,
        ];
        final canBorrow =
            room.classroomId.isNotEmpty && (_selectedNodeId?.isNotEmpty ?? false);
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : const Color(0xFFE0E0E0),
              width: 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  room.jsmc,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : const Color(0xFF222222),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  metaParts.join(' · '),
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.white60 : Colors.black54,
                  ),
                ),
                if (canBorrow) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      onPressed: () => _openBorrowScreen(room),
                      child: Text(
                        context.l10n.borrowClassroom,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  void _openBorrowRecords() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ClassroomBorrowRecordsScreen(),
      ),
    );
  }

  Future<void> _openBorrowScreen(ClassroomModel room) async {
    final nodeId = _selectedNodeId;
    if (nodeId == null || nodeId.isEmpty) return;
    final nodeLabel = _nodeOptions
            .where((option) => option.value == nodeId)
            .map((option) => option.label)
            .firstOrNull ??
        nodeId;
    final submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ClassroomBorrowScreen(
          room: room,
          date: _formatDate(_selectedDate),
          nodeId: nodeId,
          nodeLabel: nodeLabel,
        ),
      ),
    );
    if (submitted == true && mounted) {
      _openBorrowRecords();
    }
  }
}
