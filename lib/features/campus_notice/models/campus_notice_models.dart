/// 校园公告分组：全校通知公告 / 学术活动。
enum CampusNoticeGroup {
  notify('notify', '通知公告'),
  activity('activity', '学术活动');

  final String pathSegment;
  final String label;
  const CampusNoticeGroup(this.pathSegment, this.label);
}

/// 公告来源站点。
class CampusNoticeSource {
  final String slug;
  final String name;
  final String url;
  final CampusNoticeGroup group;

  const CampusNoticeSource({
    required this.slug,
    required this.name,
    required this.url,
    required this.group,
  });

  factory CampusNoticeSource.fromJson(Map<String, dynamic> json) {
    final groupStr = json['group'] as String?;
    return CampusNoticeSource(
      slug: json['slug'] as String? ?? '',
      name: json['name'] as String? ?? '',
      url: json['url'] as String? ?? '',
      group: groupStr == 'activity'
          ? CampusNoticeGroup.activity
          : CampusNoticeGroup.notify,
    );
  }
}

/// 单条校园公告条目。
class CampusNoticeItem {
  final String id;
  final String site;
  final String siteName;
  final String title;
  final String url;
  final String fullUrl;
  final String date;
  final int timestamp;
  final bool attachment;

  const CampusNoticeItem({
    required this.id,
    required this.site,
    required this.siteName,
    required this.title,
    required this.url,
    required this.fullUrl,
    required this.date,
    required this.timestamp,
    required this.attachment,
  });

  factory CampusNoticeItem.fromJson(Map<String, dynamic> json) {
    return CampusNoticeItem(
      id: json['id'] as String? ?? '',
      site: json['site'] as String? ?? '',
      siteName: json['siteName'] as String? ?? '',
      title: json['title'] as String? ?? '',
      url: json['url'] as String? ?? '',
      fullUrl: json['fullUrl'] as String? ?? '',
      date: json['date'] as String? ?? '',
      timestamp: (json['timestamp'] as num?)?.toInt() ?? 0,
      attachment: json['attachment'] as bool? ?? false,
    );
  }
}

/// 分页列表响应。
class CampusNoticeFeedPage {
  final String title;
  final CampusNoticeGroup group;
  final String? slug;
  final String updatedAt;
  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final List<CampusNoticeItem> items;

  const CampusNoticeFeedPage({
    required this.title,
    required this.group,
    required this.slug,
    required this.updatedAt,
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
    required this.items,
  });

  factory CampusNoticeFeedPage.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? const [];
    final groupStr = json['group'] as String?;
    return CampusNoticeFeedPage(
      title: json['title'] as String? ?? '',
      group: groupStr == 'activity'
          ? CampusNoticeGroup.activity
          : CampusNoticeGroup.notify,
      slug: json['slug'] as String?,
      updatedAt: json['updatedAt'] as String? ?? '',
      page: (json['page'] as num?)?.toInt() ?? 1,
      limit: (json['limit'] as num?)?.toInt() ?? 50,
      total: (json['total'] as num?)?.toInt() ?? 0,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(CampusNoticeItem.fromJson)
          .toList(),
    );
  }
}
