import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../models/ai_attachment.dart';

/// Pure-Dart parser for `.docx` and `.xlsx` files (ZIP + XML).
///
/// Operates solely on `Uint8List` so it remains Web-compatible and can run
/// cleanly inside `Isolate.run` on native platforms.
class OfficeDocumentParser {
  OfficeDocumentParser._();

  /// Maximum raw document size accepted by the parser (20 MB).
  static const int maxFileSizeBytes = 20 * 1024 * 1024;

  static bool isZipMagic(Uint8List bytes) {
    return bytes.length >= 4 &&
        bytes[0] == 0x50 && // P
        bytes[1] == 0x4B && // K
        (bytes[2] == 0x03 || bytes[2] == 0x05 || bytes[2] == 0x07) &&
        (bytes[3] == 0x04 || bytes[3] == 0x06 || bytes[3] == 0x08);
  }

  /// Parses bytes inside a background isolate to avoid blocking UI frames.
  static Future<ParsedDocument> parseInBackground({
    required Uint8List bytes,
    required String attachmentId,
    required String name,
    required AiAttachmentKind kind,
  }) {
    return Isolate.run(() => parseBytes(
          bytes: bytes,
          attachmentId: attachmentId,
          name: name,
          kind: kind,
        ));
  }

  /// Synchronous parser entrypoint (safe to call from tests or isolates).
  static ParsedDocument parseBytes({
    required Uint8List bytes,
    required String attachmentId,
    required String name,
    required AiAttachmentKind kind,
  }) {
    if (bytes.length > maxFileSizeBytes) {
      throw FormatException(
        '文件超过大小限制（最大 ${(maxFileSizeBytes / (1024 * 1024)).round()} MB）',
      );
    }
    if (!isZipMagic(bytes)) {
      throw const FormatException('文件不是有效的 .docx / .xlsx 格式（可能为旧版 .doc/.xls 或文件已损坏）');
    }

    final archive = ZipDecoder().decodeBytes(bytes);
    if (kind == AiAttachmentKind.docx) {
      return _parseDocxArchive(archive, attachmentId: attachmentId, name: name);
    }
    if (kind == AiAttachmentKind.xlsx) {
      return _parseXlsxArchive(archive, attachmentId: attachmentId, name: name);
    }
    throw FormatException('暂不支持解析的文件类型：${kind.name}');
  }

  static ArchiveFile? _findArchiveFile(Archive archive, String path) {
    final normalized = path.replaceAll('\\', '/').replaceFirst(RegExp(r'^/+'), '');
    for (final file in archive.files) {
      if (!file.isFile) continue;
      final candidate = file.name.replaceAll('\\', '/').replaceFirst(RegExp(r'^/+'), '');
      if (candidate == normalized) return file;
    }
    return null;
  }

  static String? _readArchiveUtf8(Archive archive, String path) {
    final file = _findArchiveFile(archive, path);
    if (file == null) return null;
    final content = file.content;
    return utf8.decode(content, allowMalformed: true);
  }

  static ParsedDocument _parseDocxArchive(
    Archive archive, {
    required String attachmentId,
    required String name,
  }) {
    final xmlText = _readArchiveUtf8(archive, 'word/document.xml');
    if (xmlText == null) {
      throw const FormatException('无效的 docx 文件：缺少 word/document.xml');
    }

    final doc = XmlDocument.parse(xmlText);
    final body = _findFirstByLocalName(doc.rootElement, 'body') ?? doc.rootElement;
    final lines = <String>[];
    var paragraphCount = 0;
    var tableCount = 0;

    for (final node in body.childElements) {
      final tag = node.name.local;
      if (tag == 'p') {
        final line = _extractDocxParagraph(node);
        if (line.isNotEmpty) {
          lines.add(line);
          paragraphCount++;
        }
      } else if (tag == 'tbl') {
        final tableMd = _extractDocxTable(node);
        if (tableMd.isNotEmpty) {
          lines.add(tableMd);
          tableCount++;
        }
      }
    }

    return ParsedDocument(
      attachmentId: attachmentId,
      name: name,
      kind: AiAttachmentKind.docx,
      fullText: lines.join('\n\n'),
      paragraphCount: paragraphCount,
      tableCount: tableCount,
    );
  }

  static String _extractDocxParagraph(XmlElement pEl) {
    // Check heading style
    String? prefix;
    final pPr = _findFirstByLocalName(pEl, 'pPr');
    if (pPr != null) {
      final pStyle = _findFirstByLocalName(pPr, 'pStyle');
      final val = _getAttrByLocalName(pStyle, 'val')?.toLowerCase() ?? '';
      final headingMatch = RegExp(r'(?:heading|标题)\s*([1-6])').firstMatch(val);
      if (headingMatch != null) {
        final level = int.parse(headingMatch.group(1)!);
        prefix = '${'#' * level} ';
      } else if (_findFirstByLocalName(pPr, 'numPr') != null) {
        prefix = '- ';
      }
    }

    final buf = StringBuffer();
    for (final desc in pEl.descendants.whereType<XmlElement>()) {
      final tag = desc.name.local;
      if (tag == 't') {
        buf.write(desc.innerText);
      } else if (tag == 'tab') {
        buf.write('\t');
      } else if (tag == 'br' || tag == 'cr') {
        buf.write('\n');
      }
    }
    final text = buf.toString().trim();
    if (text.isEmpty) return '';
    return prefix != null ? '$prefix$text' : text;
  }

  static String _extractDocxTable(XmlElement tblEl) {
    final rows = <List<String>>[];
    for (final tr in tblEl.childElements.where((e) => e.name.local == 'tr')) {
      final cells = <String>[];
      for (final tc in tr.childElements.where((e) => e.name.local == 'tc')) {
        final cellParts = <String>[];
        for (final p in tc.childElements.where((e) => e.name.local == 'p')) {
          final text = _extractDocxParagraph(p).replaceFirst(RegExp(r'^#{1,6}\s+'), '');
          if (text.isNotEmpty) cellParts.add(text);
        }
        cells.add(cellParts.join(' ').replaceAll('\n', ' ').replaceAll('|', '\\|'));
      }
      if (cells.isNotEmpty) rows.add(cells);
    }
    if (rows.isEmpty) return '';

    var maxCols = 0;
    for (final r in rows) {
      if (r.length > maxCols) maxCols = r.length;
    }
    final buffer = StringBuffer();
    String fmt(List<String> r) {
      final padded = List.generate(maxCols, (i) => i < r.length ? r[i] : '');
      return '| ${padded.join(' | ')} |';
    }

    buffer.writeln(fmt(rows.first));
    buffer.writeln('| ${List.filled(maxCols, '---').join(' | ')} |');
    for (var i = 1; i < rows.length; i++) {
      buffer.writeln(fmt(rows[i]));
    }
    return buffer.toString().trimRight();
  }

  static ParsedDocument _parseXlsxArchive(
    Archive archive, {
    required String attachmentId,
    required String name,
  }) {
    final sharedStrings = _parseSharedStrings(archive);
    final dateStyleIndices = _parseDateStyleIndices(archive);
    final sheetTargets = _parseSheetTargets(archive);

    final sheets = <ParsedExcelSheet>[];
    for (final target in sheetTargets) {
      final xmlText = _readArchiveUtf8(archive, target.path);
      if (xmlText == null) continue;
      final rows = _parseWorksheet(
        xmlText,
        sharedStrings: sharedStrings,
        dateStyleIndices: dateStyleIndices,
      );
      sheets.add(ParsedExcelSheet(name: target.name, rows: rows));
    }

    return ParsedDocument(
      attachmentId: attachmentId,
      name: name,
      kind: AiAttachmentKind.xlsx,
      sheets: sheets,
    );
  }

  static List<String> _parseSharedStrings(Archive archive) {
    final xmlText = _readArchiveUtf8(archive, 'xl/sharedStrings.xml');
    if (xmlText == null) return const [];
    final doc = XmlDocument.parse(xmlText);
    final result = <String>[];
    for (final si in doc.rootElement.childElements.where((e) => e.name.local == 'si')) {
      final buf = StringBuffer();
      for (final t in si.descendants.whereType<XmlElement>().where((e) => e.name.local == 't')) {
        buf.write(t.innerText);
      }
      result.add(buf.toString());
    }
    return result;
  }

  /// Detects `cellXfs` style indices formatted as dates so serial numbers can
  /// be rendered as readable dates instead of raw integers like `45657`.
  static Set<int> _parseDateStyleIndices(Archive archive) {
    final xmlText = _readArchiveUtf8(archive, 'xl/styles.xml');
    if (xmlText == null) return const {};
    try {
      final doc = XmlDocument.parse(xmlText);
      final customDateFmtIds = <int>{};
      final numFmts = _findFirstByLocalName(doc.rootElement, 'numFmts');
      if (numFmts != null) {
        for (final nf in numFmts.childElements.where((e) => e.name.local == 'numFmt')) {
          final id = int.tryParse(nf.getAttribute('numFmtId') ?? '');
          final code = (nf.getAttribute('formatCode') ?? '').toLowerCase();
          // Strip quoted literals before checking date tokens.
          final cleaned = code.replaceAll(RegExp(r'"[^"]*"'), '').replaceAll(RegExp(r'\[[^\]]*\]'), '');
          if (id != null &&
              (cleaned.contains('yy') ||
                  cleaned.contains('mm') ||
                  cleaned.contains('dd'))) {
            customDateFmtIds.add(id);
          }
        }
      }

      const builtInDateIds = <int>{14, 15, 16, 17, 18, 19, 20, 21, 22, 45, 46, 47};
      final dateXfs = <int>{};
      final cellXfs = _findFirstByLocalName(doc.rootElement, 'cellXfs');
      if (cellXfs != null) {
        var idx = 0;
        for (final xf in cellXfs.childElements.where((e) => e.name.local == 'xf')) {
          final fmtId = int.tryParse(xf.getAttribute('numFmtId') ?? '');
          if (fmtId != null &&
              (builtInDateIds.contains(fmtId) || customDateFmtIds.contains(fmtId))) {
            dateXfs.add(idx);
          }
          idx++;
        }
      }
      return dateXfs;
    } catch (_) {
      return const {};
    }
  }

  static List<({String name, String path})> _parseSheetTargets(Archive archive) {
    final wbText = _readArchiveUtf8(archive, 'xl/workbook.xml');
    if (wbText == null) {
      // Fallback: discover worksheets directly
      final discovered = <({String name, String path})>[];
      for (final file in archive.files) {
        if (file.isFile &&
            RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(file.name)) {
          discovered.add((
            name: file.name.split('/').last.replaceAll('.xml', ''),
            path: file.name,
          ));
        }
      }
      return discovered;
    }

    final relsMap = <String, String>{};
    final relsText = _readArchiveUtf8(archive, 'xl/_rels/workbook.xml.rels');
    if (relsText != null) {
      final relsDoc = XmlDocument.parse(relsText);
      for (final rel in relsDoc.rootElement.childElements
          .where((e) => e.name.local == 'Relationship')) {
        final id = rel.getAttribute('Id');
        final target = rel.getAttribute('Target');
        if (id != null && target != null) {
          var normalized = target.replaceAll('\\', '/').replaceFirst(RegExp(r'^/+'), '');
          if (!normalized.startsWith('xl/')) {
            normalized = 'xl/$normalized';
          }
          relsMap[id] = normalized;
        }
      }
    }

    final wbDoc = XmlDocument.parse(wbText);
    final sheetsEl = _findFirstByLocalName(wbDoc.rootElement, 'sheets');
    if (sheetsEl == null) return const [];

    final targets = <({String name, String path})>[];
    var fallbackIndex = 1;
    for (final sheetEl
        in sheetsEl.childElements.where((e) => e.name.local == 'sheet')) {
      final sheetName = sheetEl.getAttribute('name') ?? 'Sheet$fallbackIndex';
      final rId = _getAttrByLocalName(sheetEl, 'id');
      final path = (rId != null ? relsMap[rId] : null) ??
          'xl/worksheets/sheet$fallbackIndex.xml';
      targets.add((name: sheetName, path: path));
      fallbackIndex++;
    }
    return targets;
  }

  static List<List<String>> _parseWorksheet(
    String xmlText, {
    required List<String> sharedStrings,
    required Set<int> dateStyleIndices,
  }) {
    final doc = XmlDocument.parse(xmlText);
    final sheetData = _findFirstByLocalName(doc.rootElement, 'sheetData');
    if (sheetData == null) return const [];

    final rowsByIndex = <int, Map<int, String>>{};
    var maxRowIdx = -1;
    var maxColIdx = -1;

    for (final rowEl in sheetData.childElements.where((e) => e.name.local == 'row')) {
      final rAttr = int.tryParse(rowEl.getAttribute('r') ?? '');
      final rowIdx = rAttr != null ? (rAttr - 1) : (maxRowIdx + 1);
      final rowMap = rowsByIndex.putIfAbsent(rowIdx, () => <int, String>{});
      var fallbackCol = 0;

      for (final cEl in rowEl.childElements.where((e) => e.name.local == 'c')) {
        final ref = cEl.getAttribute('r');
        final colIdx = ref != null ? _columnIndexFromRef(ref) : fallbackCol;
        fallbackCol = colIdx + 1;

        final value = _extractCellValue(
          cEl,
          sharedStrings: sharedStrings,
          dateStyleIndices: dateStyleIndices,
        );
        if (value.isNotEmpty) {
          rowMap[colIdx] = value;
          if (rowIdx > maxRowIdx) maxRowIdx = rowIdx;
          if (colIdx > maxColIdx) maxColIdx = colIdx;
        }
      }
    }

    if (maxRowIdx < 0 || maxColIdx < 0) return const [];

    final rows = <List<String>>[];
    for (var r = 0; r <= maxRowIdx; r++) {
      final rowMap = rowsByIndex[r];
      if (rowMap == null || rowMap.isEmpty) continue;
      rows.add(List.generate(maxColIdx + 1, (c) => rowMap[c] ?? ''));
    }
    return rows;
  }

  static String _extractCellValue(
    XmlElement cEl, {
    required List<String> sharedStrings,
    required Set<int> dateStyleIndices,
  }) {
    final type = cEl.getAttribute('t') ?? '';
    final styleIdx = int.tryParse(cEl.getAttribute('s') ?? '');

    if (type == 'inlineStr') {
      final isEl = _findFirstByLocalName(cEl, 'is');
      if (isEl == null) return '';
      final buf = StringBuffer();
      for (final t in isEl.descendants.whereType<XmlElement>().where((e) => e.name.local == 't')) {
        buf.write(t.innerText);
      }
      return buf.toString().trim();
    }

    final vEl = _findFirstByLocalName(cEl, 'v');
    final raw = vEl?.innerText.trim() ?? '';
    if (raw.isEmpty) return '';

    switch (type) {
      case 's':
        final idx = int.tryParse(raw);
        if (idx != null && idx >= 0 && idx < sharedStrings.length) {
          return sharedStrings[idx].trim();
        }
        return raw;
      case 'b':
        return raw == '1' ? 'TRUE' : 'FALSE';
      case 'str':
      case 'e':
        return raw;
      default:
        // Numeric or Excel date serial
        if (styleIdx != null && dateStyleIndices.contains(styleIdx)) {
          final serial = double.tryParse(raw);
          if (serial != null && serial > 0 && serial < 2958465) {
            return _formatExcelDate(serial);
          }
        }
        return raw;
    }
  }

  static String _formatExcelDate(double serial) {
    // Excel epoch starts at 1899-12-30 (accounting for the 1900 leap-year bug).
    final epoch = DateTime.utc(1899, 12, 30);
    final days = serial.floor();
    final fraction = serial - days;
    final dt = epoch.add(Duration(days: days, seconds: (fraction * 86400).round()));
    final datePart =
        '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    if (fraction > 0.0001) {
      final timePart =
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
      return '$datePart $timePart';
    }
    return datePart;
  }

  static int _columnIndexFromRef(String ref) {
    var col = 0;
    for (final code in ref.codeUnits) {
      if (code >= 65 && code <= 90) {
        col = col * 26 + (code - 64);
      } else if (code >= 97 && code <= 122) {
        col = col * 26 + (code - 96);
      } else {
        break;
      }
    }
    return col > 0 ? col - 1 : 0;
  }

  static XmlElement? _findFirstByLocalName(XmlElement parent, String localName) {
    for (final el in parent.childElements) {
      if (el.name.local == localName) return el;
    }
    return null;
  }

  static String? _getAttrByLocalName(XmlElement? el, String localName) {
    if (el == null) return null;
    for (final attr in el.attributes) {
      if (attr.name.local == localName) return attr.value;
    }
    return null;
  }
}
