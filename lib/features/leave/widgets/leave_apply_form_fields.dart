import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import '../../../core/utils/l10n_extension.dart';

class LeaveFieldLabel extends StatelessWidget {
  final String text;
  final bool required;
  final String suffix;

  const LeaveFieldLabel(
    this.text, {
    super.key,
    this.required = false,
    this.suffix = '',
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RichText(
        text: TextSpan(
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.white
                : const Color(0xFF222222),
          ),
          children: [
            if (required)
              const TextSpan(
                text: '* ',
                style: TextStyle(color: Color(0xFFE63476)),
              ),
            TextSpan(text: text),
            if (suffix.isNotEmpty)
              TextSpan(
                text: ' $suffix',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.normal,
                  color: Colors.grey,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class LeaveDateField extends StatelessWidget {
  final String? value;
  final VoidCallback onTap;

  const LeaveDateField({
    super.key,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        isEmpty: value == null,
        decoration: InputDecoration(
          hintText: context.l10n.pleaseSelect,
          filled: false,
          border: const OutlineInputBorder(),
          suffixIcon: const Icon(Icons.calendar_month_outlined),
        ),
        child: Text(
          value ?? '',
          style: const TextStyle(fontSize: 14),
        ),
      ),
    );
  }
}

class LeaveRegionSection extends StatelessWidget {
  final List<RegionNode> regions;
  final List<RegionNode> cities;
  final List<RegionNode> counties;
  final String? provinceId;
  final String? cityId;
  final String? countyId;
  final bool backDorm;
  final TextEditingController addressController;
  final TextEditingController remarkController;
  final ValueChanged<String?> onProvinceChanged;
  final ValueChanged<String?> onCityChanged;
  final ValueChanged<String?> onCountyChanged;
  final ValueChanged<bool> onBackDormChanged;

  const LeaveRegionSection({
    super.key,
    required this.regions,
    required this.cities,
    required this.counties,
    required this.provinceId,
    required this.cityId,
    required this.countyId,
    required this.backDorm,
    required this.addressController,
    required this.remarkController,
    required this.onProvinceChanged,
    required this.onCityChanged,
    required this.onCountyChanged,
    required this.onBackDormChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LeaveFieldLabel(context.l10n.leaveDestination, required: true),
        DropdownButtonFormField<String>(
          initialValue: provinceId,
          isExpanded: true,
          decoration: InputDecoration(
            hintText: context.l10n.province,
            filled: false,
            border: const OutlineInputBorder(),
          ),
          items: regions
              .map((r) => DropdownMenuItem(value: r.id, child: Text(r.name)))
              .toList(),
          onChanged: onProvinceChanged,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: cityId,
                isExpanded: true,
                decoration: InputDecoration(
                  hintText: context.l10n.city,
                  filled: false,
                  border: const OutlineInputBorder(),
                ),
                items: cities
                    .map((r) =>
                        DropdownMenuItem(value: r.id, child: Text(r.name)))
                    .toList(),
                onChanged: onCityChanged,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: countyId,
                isExpanded: true,
                decoration: InputDecoration(
                  hintText: context.l10n.districtCounty,
                  filled: false,
                  border: const OutlineInputBorder(),
                ),
                items: counties
                    .map((r) =>
                        DropdownMenuItem(value: r.id, child: Text(r.name)))
                    .toList(),
                onChanged: onCountyChanged,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        LeaveFieldLabel(context.l10n.detailedAddress, required: true),
        TextField(
          controller: addressController,
          maxLines: 2,
          minLines: 2,
          decoration: InputDecoration(
            hintText: context.l10n.pleaseEnter,
            filled: false,
            border: const OutlineInputBorder(),
          ),
        ),
        SwitchListTile(
          value: backDorm,
          onChanged: onBackDormChanged,
          title: Text(context.l10n.returnToDormitory,
              style: const TextStyle(fontSize: 15)),
          contentPadding: EdgeInsets.zero,
          activeThumbColor: const Color(0xFF09C489),
        ),
        LeaveFieldLabel(context.l10n.remark, required: true),
        TextField(
          controller: remarkController,
          maxLines: 2,
          minLines: 2,
          decoration: InputDecoration(
            hintText: context.l10n.pleaseEnter,
            filled: false,
            border: const OutlineInputBorder(),
          ),
        ),
      ],
    );
  }
}

class LeaveAttachmentField extends StatelessWidget {
  final String? attachmentPath;
  final String? attachmentName;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  const LeaveAttachmentField({
    super.key,
    required this.attachmentPath,
    required this.attachmentName,
    required this.onPick,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LeaveFieldLabel(context.l10n.leaveMaterials),
        InkWell(
          onTap: onPick,
          borderRadius: BorderRadius.circular(4),
          child: InputDecorator(
            isEmpty: attachmentPath == null,
            decoration: InputDecoration(
              hintText: context.l10n.leaveMaterialsHint,
              filled: false,
              border: const OutlineInputBorder(),
              suffixIcon: const Icon(Icons.image_outlined),
            ),
            child: Text(
              attachmentName ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ),
        if (attachmentPath != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onRemove,
              child: Text(context.l10n.removeAttachment),
            ),
          ),
      ],
    );
  }
}
