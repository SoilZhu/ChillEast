import 'package:html/parser.dart' as html;
import 'package:meta/meta.dart';

@immutable
class SunshineStatistics {
  final String total;
  final String processing;
  final String completed;

  const SunshineStatistics(this.total, this.processing, this.completed);

  factory SunshineStatistics.fromJson(Map<String, dynamic> json) =>
      SunshineStatistics(
        _count(json['TCount'] ?? json['total']),
        _count(json['ZCount'] ?? json['processing']),
        _count(json['YCount'] ?? json['completed']),
      );

  Map<String, dynamic> toJson() => {
        'total': total,
        'processing': processing,
        'completed': completed,
      };

  static String _count(dynamic value) {
    final count = int.tryParse(value.toString());
    if (count == null || count < 0) {
      throw const FormatException('统计数据格式异常');
    }
    return count.toString();
  }
}

@immutable
class SunshineLetter {
  final String id;
  final String title;
  final String department;
  final String type;
  final String date;
  final String status;

  const SunshineLetter({
    this.id = '',
    required this.title,
    required this.department,
    required this.type,
    required this.date,
    required this.status,
  });

  SunshineLetter.fromJson(Map<String, dynamic> json)
      : id = (json['ID'] ?? json['id'] ?? '').toString(),
        title = (json['Title'] ?? json['title'] ?? '').toString(),
        department = (json['CirDepName'] ?? json['department'] ?? '').toString(),
        type = (json['bTypeName'] ?? json['type'] ?? '').toString(),
        date = (json['AddTime'] ?? json['date'] ?? '').toString().split(' ').first,
        status = (json['Status'] ?? json['status'] ?? '').toString();

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'department': department,
        'type': type,
        'date': date,
        'status': status,
      };

  String get statusLabel => switch (status) {
        '0' || '1' => '办理中',
        '2' => '已办结',
        _ => '状态未知',
      };
}

@immutable
class SunshineTicketDetail {
  final String id;
  final String title;
  final String submitter;
  final String rawSubmitter;
  final String expectedDepartment;
  final String handlingDepartment;
  final String finishTime;
  final String jieTime;
  final String wanTime;
  final String status;
  final String content;
  final String remark;
  final String type;
  final String sex;

  const SunshineTicketDetail({
    this.id = '',
    required this.title,
    required this.submitter,
    this.rawSubmitter = '',
    this.expectedDepartment = '',
    this.handlingDepartment = '',
    this.finishTime = '',
    this.jieTime = '',
    this.wanTime = '',
    this.status = '',
    this.content = '',
    this.remark = '',
    this.type = '',
    this.sex = '',
  });

  factory SunshineTicketDetail.fromJson(Map<String, dynamic> json,
      {String id = ''}) {
    final rawName = (json['LinkName'] ?? json['rawSubmitter'] ?? '').toString();
    return SunshineTicketDetail(
      id: id.isNotEmpty ? id : (json['ID'] ?? json['id'] ?? '').toString(),
      title: (json['Title'] ?? json['title'] ?? '').toString(),
      submitter: json['submitter']?.toString() ?? extractSurname(rawName),
      rawSubmitter: rawName,
      expectedDepartment:
          (json['DepName'] ?? json['expectedDepartment'] ?? '').toString(),
      handlingDepartment:
          (json['CirDepName'] ?? json['handlingDepartment'] ?? '').toString(),
      finishTime:
          (json['FinishTime'] ?? json['finishTime'] ?? '').toString(),
      jieTime: (json['JieTime'] ?? json['jieTime'] ?? '').toString(),
      wanTime: (json['WanTime'] ?? json['wanTime'] ?? '').toString(),
      status: (json['Status'] ?? json['status'] ?? '').toString(),
      content: (json['Content'] ?? json['content'] ?? '').toString(),
      remark: (json['Remark'] ?? json['remark'] ?? '').toString(),
      type: (json['bTypeName'] ?? json['type'] ?? '').toString(),
      sex: (json['Sex'] ?? json['sex'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'submitter': submitter,
        'rawSubmitter': rawSubmitter,
        'expectedDepartment': expectedDepartment,
        'handlingDepartment': handlingDepartment,
        'finishTime': finishTime,
        'jieTime': jieTime,
        'wanTime': wanTime,
        'status': status,
        'content': content,
        'remark': remark,
        'type': type,
        'sex': sex,
      };

  /// 仅保留提交人姓氏（兼容常见复姓与单姓，单字或空值安全）
  static String extractSurname(String fullName) {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return '';
    const compoundSurnames = {
      '欧阳', '诸葛', '司马', '上官', '皇甫', '司徒', '司空', '夏侯',
      '东方', '澹台', '公孙', '慕容', '尉迟', '宇文', '独孤', '南宫',
      '万俟', '闻人', '申屠', '赫连', '濮阳', '公羊', '淳于', '单于',
      '太史', '端木', '仲孙', '钟离', '长孙',
    };
    if (trimmed.length >= 2) {
      final prefix = trimmed.substring(0, 2);
      if (compoundSurnames.contains(prefix)) {
        return prefix;
      }
    }
    return trimmed.substring(0, 1);
  }

  String get statusLabel => switch (status) {
        '0' || '1' => '办理中',
        '2' => '已办结',
        _ => '状态未知',
      };

  bool get isCompleted => status == '2';
}

@immutable
class SunshineDepartment {
  final String code;
  final String name;
  const SunshineDepartment(this.code, this.name);

  factory SunshineDepartment.fromJson(Map<String, dynamic> json) =>
      SunshineDepartment(
        (json['Company_code'] ?? json['code'] ?? '').toString(),
        (json['Company_name'] ?? json['name'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'code': code,
        'name': name,
      };
}

/// 身份字段只从当前会话的表单读取，不持久化抓包中的身份或 Cookie。
@immutable
class SunshineIdentity {
  final String cardCode;
  final String name;
  final String phone;
  final String email;
  const SunshineIdentity(this.cardCode, this.name, this.phone, this.email);

  static SunshineIdentity? fromHtml(String source) {
    final document = html.parse(source);
    String value(String id) =>
        document.getElementById(id)?.attributes['value']?.trim() ?? '';
    final cardCode = value('h_CardCode');
    final name = value('UserName');
    if (cardCode.isEmpty || name.isEmpty) return null;
    return SunshineIdentity(cardCode, name, value('telPhone'), value('email'));
  }

  Map<String, dynamic> toJson() => {
        'cardCode': cardCode,
        'name': name,
        'phone': phone,
        'email': email,
      };
}

@immutable
class SunshineFormData {
  final SunshineIdentity identity;
  final List<SunshineDepartment> departments;
  const SunshineFormData(this.identity, this.departments);

  Map<String, dynamic> toJson() => {
        'identity': identity.toJson(),
        'departments': departments.map((d) => d.toJson()).toList(),
      };
}
