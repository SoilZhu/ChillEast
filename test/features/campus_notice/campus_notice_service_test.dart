import 'package:ChillEast/features/campus_notice/models/campus_notice_models.dart';
import 'package:ChillEast/features/campus_notice/services/campus_notice_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CampusNoticeModels', () {
    test('parses feed page and items from Worker JSON', () {
      final page = CampusNoticeFeedPage.fromJson({
        'title': '湖南农业大学通知公告（全校合并）',
        'group': 'notify',
        'updatedAt': '2026-12-15T19:18:39.286Z',
        'page': 1,
        'limit': 40,
        'total': 1360,
        'totalPages': 34,
        'items': [
          {
            'id': 'jjxy--abc123',
            'site': 'jjxy',
            'siteName': '继续教育学院',
            'title': '关于2026年期末考试安排的通知',
            'url': 'https://jjxy.hunau.edu.cn/xwgg/tzgg/t20261215_1.html',
            'fullUrl': 'https://rss.chilleast.soilzhu.su/full/jjxy--abc123',
            'date': '2026-12-15',
            'timestamp': 1765728000000,
            'attachment': false,
          },
        ],
      });

      expect(page.group, CampusNoticeGroup.notify);
      expect(page.total, 1360);
      expect(page.totalPages, 34);
      expect(page.items, hasLength(1));
      expect(page.items.first.site, 'jjxy');
      expect(page.items.first.attachment, isFalse);
    });

    test('parses activity source', () {
      final source = CampusNoticeSource.fromJson({
        'slug': 'xky-hd',
        'name': '信息与智能科学技术学院·学术活动',
        'url': 'https://xky.hunau.edu.cn/kxyj/xshd/',
        'group': 'activity',
      });
      expect(source.group, CampusNoticeGroup.activity);
      expect(source.slug, 'xky-hd');
    });
  });

  group('CampusNoticeService.extractArticleBody', () {
    test('extracts inner HTML from article.body', () {
      const html = '''
<!doctype html>
<html>
<body>
<h1>标题</h1>
<p class="meta">2026-12-15 · 信息中心</p>
<article class="body"><p>第一段正文</p><p>第二段正文</p></article>
</body>
</html>
''';
      expect(
        CampusNoticeService.extractArticleBody(html),
        '<p>第一段正文</p><p>第二段正文</p>',
      );
    });
  });
}
