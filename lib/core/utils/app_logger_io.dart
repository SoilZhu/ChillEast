import 'dart:convert';
import 'dart:io';

import 'package:logger/logger.dart';

/// 全局日志管理器，确保在不同平台（尤其是 Windows）下的编码兼容性
class AppLogger {
  static final Logger _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 0,
      errorMethodCount: 5,
      lineLength: 80,
      colors: stdout.supportsAnsiEscapes,
      printEmojis: true,
      dateTimeFormat: DateTimeFormat.none,
    ),
    output: StreamOutput(),
  );

  static Logger get instance => _logger;
}

class StreamOutput extends LogOutput {
  @override
  void output(OutputEvent event) {
    for (final line in event.lines) {
      if (Platform.isWindows) {
        stdout.add(utf8.encode('$line\n'));
      } else {
        // ignore: avoid_print
        print(line);
      }
    }
  }
}

final logger = AppLogger.instance;
