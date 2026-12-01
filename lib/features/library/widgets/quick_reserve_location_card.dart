import 'package:flutter/material.dart';
import '../../../core/utils/l10n_extension.dart';

/// 快速预约位置偏好选择卡片（楼层与阅览室）
class QuickReserveLocationCard extends StatelessWidget {
  final List<String> secondLevels;
  final String? selectedSecondLevel;
  final List<String> thirdLevels;
  final String? selectedThirdLevel;
  final bool isLoadingRooms;
  final ValueChanged<String?> onFloorSelected;
  final ValueChanged<String?> onRoomSelected;

  const QuickReserveLocationCard({
    super.key,
    required this.secondLevels,
    required this.selectedSecondLevel,
    required this.thirdLevels,
    required this.selectedThirdLevel,
    required this.isLoadingRooms,
    required this.onFloorSelected,
    required this.onRoomSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.place_outlined,
                color: Color(0xFF09C489),
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                context.l10n.locationPreference,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '(${context.l10n.optionalLabel})',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.white38 : Colors.grey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            context.l10n.floorLabel,
            style: TextStyle(
              fontSize: 12,
              color: isDark ? Colors.white38 : Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          _buildChipRow(
            isDark: isDark,
            allLabel: context.l10n.allFloors,
            items: secondLevels,
            selectedItem: selectedSecondLevel,
            onSelectAll: () => onFloorSelected(null),
            onSelectItem: (item, selected) =>
                onFloorSelected(selected ? item : null),
          ),
          if (selectedSecondLevel != null) ...[
            const SizedBox(height: 14),
            Text(
              context.l10n.roomLabel,
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.white38 : Colors.grey[600],
              ),
            ),
            const SizedBox(height: 8),
            if (isLoadingRooms)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: SizedBox(
                  height: 24,
                  width: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFF09C489),
                  ),
                ),
              )
            else
              _buildChipRow(
                isDark: isDark,
                allLabel: context.l10n.allRooms,
                items: thirdLevels,
                selectedItem: selectedThirdLevel,
                onSelectAll: () => onRoomSelected(null),
                onSelectItem: (item, selected) =>
                    onRoomSelected(selected ? item : null),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildChipRow({
    required bool isDark,
    required String allLabel,
    required List<String> items,
    required String? selectedItem,
    required VoidCallback onSelectAll,
    required void Function(String item, bool selected) onSelectItem,
  }) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildChoiceChip(
            isDark: isDark,
            label: allLabel,
            selected: selectedItem == null,
            onSelected: (selected) {
              if (selected) onSelectAll();
            },
          ),
          for (final item in items)
            _buildChoiceChip(
              isDark: isDark,
              label: item,
              selected: selectedItem == item,
              onSelected: (selected) => onSelectItem(item, selected),
            ),
        ],
      ),
    );
  }

  Widget _buildChoiceChip({
    required bool isDark,
    required String label,
    required bool selected,
    required ValueChanged<bool> onSelected,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor:
            const Color(0xFF09C489).withValues(alpha: isDark ? 0.25 : 0.15),
        labelStyle: TextStyle(
          fontSize: 13,
          color: selected
              ? const Color(0xFF09C489)
              : (isDark ? Colors.white70 : Colors.black87),
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
        ),
        side: BorderSide(
          color: selected
              ? const Color(0xFF09C489)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : const Color(0xFFE0E0E0)),
        ),
        onSelected: onSelected,
      ),
    );
  }
}
