import 'package:path/path.dart' as p;

/// Supported attachment categories for the built-in AI assistant.
enum AiAttachmentKind {
  image,
  docx,
  xlsx,
  unsupported,
}

/// Unified attachment model for images and Office documents (`.docx`, `.xlsx`).
class AiAttachment {
  final String id;
  final String path;
  final String name;
  final String mimeType;
  final int sizeBytes;
  final AiAttachmentKind kind;

  const AiAttachment({
    required this.id,
    required this.path,
    required this.name,
    required this.mimeType,
    required this.sizeBytes,
    required this.kind,
  });

  bool get isImage => kind == AiAttachmentKind.image;
  bool get isDocument =>
      kind == AiAttachmentKind.docx || kind == AiAttachmentKind.xlsx;

  String get formattedSize {
    if (sizeBytes <= 0) return '';
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// Infers attachment kind from file name/path extension and optional MIME type.
  static AiAttachmentKind detectKind({
    required String nameOrPath,
    String? mimeType,
  }) {
    final ext = p.extension(nameOrPath).toLowerCase();
    final mime = (mimeType ?? '').toLowerCase();

    if (ext == '.docx' ||
        mime ==
            'application/vnd.openxmlformats-officedocument.wordprocessingml.document') {
      return AiAttachmentKind.docx;
    }
    if (ext == '.xlsx' ||
        mime ==
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet') {
      return AiAttachmentKind.xlsx;
    }
    if (ext == '.png' ||
        ext == '.jpg' ||
        ext == '.jpeg' ||
        ext == '.webp' ||
        ext == '.gif' ||
        ext == '.bmp' ||
        mime.startsWith('image/')) {
      return AiAttachmentKind.image;
    }
    return AiAttachmentKind.unsupported;
  }

  static String inferMimeType(String nameOrPath, {String? fallback}) {
    final ext = p.extension(nameOrPath).toLowerCase();
    switch (ext) {
      case '.png':
        return 'image/png';
      case '.webp':
        return 'image/webp';
      case '.gif':
        return 'image/gif';
      case '.bmp':
        return 'image/bmp';
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case '.xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      default:
        return (fallback != null && fallback.isNotEmpty)
            ? fallback
            : 'application/octet-stream';
    }
  }

  static int _idCounter = 0;

  factory AiAttachment.fromLocalFile({
    required String path,
    String? name,
    String? mimeType,
    int sizeBytes = 0,
  }) {
    final resolvedName =
        (name != null && name.trim().isNotEmpty) ? name.trim() : p.basename(path);
    final resolvedMime = (mimeType != null && mimeType.trim().isNotEmpty)
        ? mimeType.trim()
        : inferMimeType(resolvedName);
    final kind = detectKind(nameOrPath: resolvedName, mimeType: resolvedMime);
    _idCounter++;
    final id = 'att_${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
    return AiAttachment(
      id: id,
      path: path,
      name: resolvedName,
      mimeType: resolvedMime,
      sizeBytes: sizeBytes,
      kind: kind,
    );
  }
}

/// Parsed single worksheet inside an `.xlsx` workbook.
class ParsedExcelSheet {
  final String name;
  final List<List<String>> rows;

  const ParsedExcelSheet({
    required this.name,
    required this.rows,
  });

  int get rowCount => rows.length;
  int get columnCount {
    var maxCols = 0;
    for (final row in rows) {
      if (row.length > maxCols) maxCols = row.length;
    }
    return maxCols;
  }

  /// Renders a slice of rows as a compact Markdown table.
  String toMarkdownSlice({
    int startRow = 0,
    int maxRows = 50,
    int maxColumns = 20,
  }) {
    if (rows.isEmpty) return '（空工作表）';
    final clampedStart = startRow.clamp(0, rows.length);
    final endRow = (clampedStart + maxRows).clamp(clampedStart, rows.length);
    if (clampedStart >= endRow) {
      return '（该范围内无数据，总行数：${rows.length}）';
    }

    final colCount = columnCount.clamp(1, maxColumns);
    final buffer = StringBuffer();

    String formatRow(List<String> row, {bool isHeader = false}) {
      final cells = List<String>.generate(colCount, (i) {
        final raw = i < row.length ? row[i] : '';
        return raw.replaceAll('\r', ' ').replaceAll('\n', ' ').replaceAll('|', '\\|');
      });
      if (isHeader && cells.every((c) => c.trim().isEmpty)) {
        return '| ${List.generate(colCount, (i) => '列${i + 1}').join(' | ')} |';
      }
      return '| ${cells.join(' | ')} |';
    }

    final firstRow = rows[clampedStart];
    buffer.writeln(formatRow(firstRow, isHeader: clampedStart == 0));
    buffer.writeln('| ${List.filled(colCount, '---').join(' | ')} |');
    for (var r = clampedStart + 1; r < endRow; r++) {
      buffer.writeln(formatRow(rows[r]));
    }
    if (columnCount > maxColumns) {
      buffer.writeln('> 注意：仅展示前 $maxColumns 列（总列数：$columnCount）。');
    }
    if (endRow < rows.length) {
      buffer.writeln('> 提示：当前显示第 ${clampedStart + 1}-$endRow 行，共 ${rows.length} 行。');
    }
    return buffer.toString().trimRight();
  }
}

/// Parsed Office document representation stored in memory for prompt injection
/// and on-demand MCP reading.
class ParsedDocument {
  final String attachmentId;
  final String name;
  final AiAttachmentKind kind;
  final String fullText; // Used primarily for docx
  final List<ParsedExcelSheet> sheets; // Used primarily for xlsx
  final int paragraphCount;
  final int tableCount;

  const ParsedDocument({
    required this.attachmentId,
    required this.name,
    required this.kind,
    this.fullText = '',
    this.sheets = const [],
    this.paragraphCount = 0,
    this.tableCount = 0,
  });

  /// Approximate inline character threshold before switching to summary + MCP mode.
  static const int inlineCharLimit = 4000;
  static const int inlineExcelMaxRows = 50;
  static const int inlineExcelMaxCols = 15;
  static const int previewCharLimit = 800;
  static const int previewExcelRows = 12;

  bool get shouldInline {
    if (kind == AiAttachmentKind.docx) {
      return fullText.length <= inlineCharLimit;
    }
    if (kind == AiAttachmentKind.xlsx) {
      if (sheets.length > 1) return false;
      if (sheets.isEmpty) return true;
      final s = sheets.first;
      return s.rowCount <= inlineExcelMaxRows &&
          s.columnCount <= inlineExcelMaxCols;
    }
    return false;
  }

  /// Builds the text block injected into the user prompt.
  String toPromptContext() {
    if (kind == AiAttachmentKind.docx) {
      if (shouldInline) {
        return '【文档附件：$name (docx, ID: $attachmentId, 共 ${fullText.length} 字)】\n'
            '${fullText.trim()}';
      }
      final preview = fullText.length > previewCharLimit
          ? '${fullText.substring(0, previewCharLimit)}…'
          : fullText;
      return '【文档附件摘要：$name (docx, ID: $attachmentId, 共 ${fullText.length} 字, $paragraphCount 段, $tableCount 个表格)】\n'
          '内容较长，仅展示开头预览；如需阅读后续或检索关键词，请调用 read_attachment_content 或 search_attachment（传入 attachment_id="$attachmentId"）。\n'
          '--- 开头预览 ---\n$preview';
    }

    if (kind == AiAttachmentKind.xlsx) {
      if (sheets.isEmpty) {
        return '【表格附件：$name (xlsx, ID: $attachmentId)】（工作簿为空）';
      }
      if (shouldInline) {
        final s = sheets.first;
        return '【表格附件：$name (xlsx, ID: $attachmentId, 工作表: ${s.name}, ${s.rowCount}行×${s.columnCount}列)】\n'
            '${s.toMarkdownSlice(startRow: 0, maxRows: inlineExcelMaxRows, maxColumns: inlineExcelMaxCols)}';
      }
      final sheetSummary = sheets
          .map((s) => '  - "${s.name}"：${s.rowCount} 行 × ${s.columnCount} 列')
          .join('\n');
      final firstSheet = sheets.first;
      final preview = firstSheet.toMarkdownSlice(
        startRow: 0,
        maxRows: previewExcelRows,
        maxColumns: inlineExcelMaxCols,
      );
      return '【表格附件摘要：$name (xlsx, ID: $attachmentId, 共 ${sheets.length} 个工作表)】\n'
          '工作表结构：\n$sheetSummary\n'
          '内容较大或多工作表，仅展示首个工作表「${firstSheet.name}」前 $previewExcelRows 行预览；如需读取完整内容、其他工作表或检索关键词，请调用 read_attachment_content 或 search_attachment（传入 attachment_id="$attachmentId"）。\n'
          '--- 预览 (${firstSheet.name}) ---\n$preview';
    }

    return '【附件：$name】（暂不支持解析该格式）';
  }

  /// Compact metadata map for `list_attachments`.
  Map<String, dynamic> toMetadataJson() {
    if (kind == AiAttachmentKind.xlsx) {
      return {
        'attachment_id': attachmentId,
        'name': name,
        'type': 'xlsx',
        'sheet_count': sheets.length,
        'sheets': sheets
            .map((s) => {
                  'name': s.name,
                  'rows': s.rowCount,
                  'columns': s.columnCount,
                })
            .toList(),
      };
    }
    return {
      'attachment_id': attachmentId,
      'name': name,
      'type': kind.name,
      'char_count': fullText.length,
      'paragraph_count': paragraphCount,
      'table_count': tableCount,
    };
  }
}
