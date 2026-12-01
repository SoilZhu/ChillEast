/// Empty classroom query result item.
class ClassroomModel {
  const ClassroomModel({required this.jsmc, required this.zws});

  final String jsmc;
  final String zws;

  factory ClassroomModel.fromJson(Map<String, dynamic> json) {
    return ClassroomModel(
      jsmc: json['JSMC']?.toString() ?? '',
      zws: json['ZWS']?.toString() ?? '0',
    );
  }

  Map<String, dynamic> toJson() => {
        'JSMC': jsmc,
        'ZWS': zws,
      };
}

/// Available filter options parsed from the empty-classroom inquiry page.
class ClassroomInquiryOptions {
  const ClassroomInquiryOptions({
    required this.buildings,
    required this.sections,
    required this.weeks,
    required this.days,
  });

  final List<String> buildings;
  final List<String> sections;
  final List<String> weeks;
  final List<Map<String, String>> days; // label, value
}
