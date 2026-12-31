import 'dart:convert';
import 'dart:typed_data';

import 'package:ChillEast/core/ai/models/ai_attachment.dart';
import 'package:ChillEast/core/ai/services/ai_attachment_store.dart';
import 'package:ChillEast/core/ai/services/office_document_parser.dart';
import 'package:ChillEast/core/mcp/tools/attachment_tool.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _zipFiles(Map<String, String> entries) {
  final archive = Archive();
  entries.forEach((name, content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  });
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  group('OfficeDocumentParser', () {
    test('parses docx headings, paragraphs, lists, and tables', () {
      final bytes = _zipFiles({
        'word/document.xml': '''
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>
    <w:p>
      <w:pPr><w:pStyle w:val="Heading1"/></w:pPr>
      <w:r><w:t>实验报告</w:t></w:r>
    </w:p>
    <w:p>
      <w:r><w:t>这是正文第一段。</w:t></w:r>
    </w:p>
    <w:p>
      <w:pPr><w:numPr><w:ilvl w:val="0"/></w:numPr></w:pPr>
      <w:r><w:t>要点 A</w:t></w:r>
    </w:p>
    <w:tbl>
      <w:tr>
        <w:tc><w:p><w:r><w:t>姓名</w:t></w:r></w:p></w:tc>
        <w:tc><w:p><w:r><w:t>分数</w:t></w:r></w:p></w:tc>
      </w:tr>
      <w:tr>
        <w:tc><w:p><w:r><w:t>张三</w:t></w:r></w:p></w:tc>
        <w:tc><w:p><w:r><w:t>95</w:t></w:r></w:p></w:tc>
      </w:tr>
    </w:tbl>
  </w:body>
</w:document>
''',
      });

      final parsed = OfficeDocumentParser.parseBytes(
        bytes: bytes,
        attachmentId: 'doc1',
        name: 'report.docx',
        kind: AiAttachmentKind.docx,
      );

      expect(parsed.paragraphCount, 3);
      expect(parsed.tableCount, 1);
      expect(parsed.shouldInline, isTrue);
      expect(parsed.fullText, contains('# 实验报告'));
      expect(parsed.fullText, contains('这是正文第一段。'));
      expect(parsed.fullText, contains('- 要点 A'));
      expect(parsed.fullText, contains('| 姓名 | 分数 |'));
      expect(parsed.fullText, contains('| 张三 | 95 |'));
    });

    test('parses xlsx shared strings, sparse columns, dates, and multiple sheets', () {
      final bytes = _zipFiles({
        'xl/workbook.xml': '''
<?xml version="1.0" encoding="UTF-8"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"
          xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <sheets>
    <sheet name="名单" sheetId="1" r:id="rId1"/>
    <sheet name="汇总" sheetId="2" r:id="rId2"/>
  </sheets>
</workbook>
''',
        'xl/_rels/workbook.xml.rels': '''
<?xml version="1.0" encoding="UTF-8"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Target="worksheets/sheet1.xml"/>
  <Relationship Id="rId2" Target="worksheets/sheet2.xml"/>
</Relationships>
''',
        'xl/sharedStrings.xml': '''
<?xml version="1.0" encoding="UTF-8"?>
<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <si><t>姓名</t></si>
  <si><t>日期</t></si>
  <si><t>张三</t></si>
</sst>
''',
        'xl/styles.xml': '''
<?xml version="1.0" encoding="UTF-8"?>
<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <cellXfs count="2">
    <xf numFmtId="0"/>
    <xf numFmtId="14"/>
  </cellXfs>
</styleSheet>
''',
        'xl/worksheets/sheet1.xml': '''
<?xml version="1.0" encoding="UTF-8"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <sheetData>
    <row r="1">
      <c r="A1" t="s"><v>0</v></c>
      <c r="C1" t="s"><v>1</v></c>
    </row>
    <row r="2">
      <c r="A2" t="s"><v>2</v></c>
      <c r="B2" t="b"><v>1</v></c>
      <c r="C2" s="1"><v>45657</v></c>
    </row>
  </sheetData>
</worksheet>
''',
        'xl/worksheets/sheet2.xml': '''
<?xml version="1.0" encoding="UTF-8"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <sheetData>
    <row r="1">
      <c r="A1" t="inlineStr"><is><t>总人数</t></is></c>
      <c r="B1"><v>42</v></c>
    </row>
  </sheetData>
</worksheet>
''',
      });

      final parsed = OfficeDocumentParser.parseBytes(
        bytes: bytes,
        attachmentId: 'xls1',
        name: 'students.xlsx',
        kind: AiAttachmentKind.xlsx,
      );

      expect(parsed.sheets.length, 2);
      expect(parsed.shouldInline, isFalse); // multiple sheets -> summary + MCP
      expect(parsed.sheets[0].name, '名单');
      expect(parsed.sheets[0].rows[0], ['姓名', '', '日期']);
      expect(parsed.sheets[0].rows[1], ['张三', 'TRUE', '2024-12-31']);
      expect(parsed.sheets[1].rows[0], ['总人数', '42']);

      final ctx = parsed.toPromptContext();
      expect(ctx, contains('read_attachment_content'));
      expect(ctx, contains('汇总'));
    });

    test('rejects non-ZIP payloads with FormatException', () {
      expect(
        () => OfficeDocumentParser.parseBytes(
          bytes: Uint8List.fromList([0xD0, 0xCF, 0x11, 0xE0]), // legacy .doc/.xls
          attachmentId: 'bad',
          name: 'old.doc',
          kind: AiAttachmentKind.docx,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Attachment MCP tools', () {
    test('list, read, and search parsed documents', () async {
      final store = AiAttachmentStore();
      store.put(const ParsedDocument(
        attachmentId: 'a1',
        name: 'notes.docx',
        kind: AiAttachmentKind.docx,
        fullText: '第一段介绍\n\n第二段包含关键词湘农校园\n\n第三段总结',
        paragraphCount: 3,
      ));
      store.put(const ParsedDocument(
        attachmentId: 'a2',
        name: 'data.xlsx',
        kind: AiAttachmentKind.xlsx,
        sheets: [
          ParsedExcelSheet(
            name: '成绩',
            rows: [
              ['姓名', '成绩'],
              ['李四', '88'],
              ['王五', '92'],
            ],
          ),
        ],
      ));

      final listTool = AttachmentListTool.create(store: store);
      final listRes = await listTool.handler({});
      expect(listRes.isError, isFalse);
      expect(jsonDecode(listRes.content.first.text!)['count'], 2);

      final readTool = AttachmentReadTool.create(store: store);
      final readRes = await readTool.handler({
        'attachment_id': 'a2',
        'sheet': '成绩',
        'start_row': 0,
        'row_count': 2,
      });
      expect(readRes.isError, isFalse);
      final readJson = jsonDecode(readRes.content.first.text!) as Map<String, dynamic>;
      expect(readJson['has_more'], isTrue);
      expect(readJson['content'], contains('李四'));

      final searchTool = AttachmentSearchTool.create(store: store);
      final searchRes = await searchTool.handler({'query': '王五'});
      expect(searchRes.isError, isFalse);
      final searchJson = jsonDecode(searchRes.content.first.text!) as Map<String, dynamic>;
      expect(searchJson['match_count'], 1);
      expect(searchJson['matches'][0]['sheet'], '成绩');
    });
  });
}
