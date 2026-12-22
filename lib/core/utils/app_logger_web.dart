import 'package:logger/logger.dart';

/// Web logger without `dart:io` `stdout`.
class AppLogger {
  static final Logger _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 0,
      errorMethodCount: 5,
      lineLength: 80,
      colors: false,
      printEmojis: true,
      dateTimeFormat: DateTimeFormat.none,
    ),
  );

  static Logger get instance => _logger;
}

final logger = AppLogger.instance;
