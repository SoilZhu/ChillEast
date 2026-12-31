import 'package:ChillEast/features/notice/widgets/notice_rich_content_view.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('NoticeRichContentView renders paragraphs, links, and attachments',
      (tester) async {
    const blocks = <NoticeContentBlock>[
      NoticeParagraphBlock(
        spans: [
          NoticeTextSpan(text: '请查阅：'),
          NoticeTextSpan(text: '直播入口', url: 'https://example.com/live'),
        ],
      ),
      NoticeAttachmentBlock(
        attachment: NoticeAttachment(
          name: '课程资料.pptx',
          downPath: 'https://d0.cldisk.com/download/fake-file-id',
          fileSize: '44KB',
          suffix: 'pptx',
        ),
      ),
    ];

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: NoticeRichContentView(blocks: blocks),
          ),
        ),
      ),
    );

    expect(find.textContaining('请查阅：'), findsOneWidget);
    expect(find.textContaining('直播入口'), findsOneWidget);
    expect(find.text('课程资料.pptx'), findsOneWidget);
    expect(find.text('PPTX · 44KB'), findsOneWidget);
  });

  testWidgets('NoticeRichContentView shows image block', (tester) async {
    const image = NoticeImage(
      url: 'https://example.com/fake.png',
      width: 400,
      height: 200,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: NoticeRichContentView(
              blocks: [NoticeImageBlock(image: image)],
              images: [image],
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
  });
}
