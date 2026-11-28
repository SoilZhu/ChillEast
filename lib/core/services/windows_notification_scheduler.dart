import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:local_notifier/local_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 一条待触发的 Windows 通知。
class WindowsNotificationItem {
  final int id;
  final int epochMs;
  final String title;
  final String body;
  final String payload;

  const WindowsNotificationItem({
    required this.id,
    required this.epochMs,
    required this.title,
    required this.body,
    this.payload = '',
  });

  DateTime get when => DateTime.fromMillisecondsSinceEpoch(epochMs);

  Map<String, dynamic> toJson() => {
        'id': id,
        'epochMs': epochMs,
        'title': title,
        'body': body,
        'payload': payload,
      };

  factory WindowsNotificationItem.fromJson(Map<String, dynamic> json) =>
      WindowsNotificationItem(
        id: (json['id'] as num).toInt(),
        epochMs: (json['epochMs'] as num).toInt(),
        title: (json['title'] ?? '').toString(),
        body: (json['body'] ?? '').toString(),
        payload: (json['payload'] ?? '').toString(),
      );
}

/// Windows 本地通知调度器。
///
/// - 应用运行时：每 20 秒检查一次队列，到点弹 Toast；
/// - 应用关闭时：由 Windows 计划任务 `ChillEastNotify` 每 15 分钟调用
///   `chilleast.exe`（带 CHILLEAST_NOTIFY_DAEMON=1），无窗口地检查一次。
class WindowsNotificationScheduler {
  WindowsNotificationScheduler._();
  static final WindowsNotificationScheduler instance =
      WindowsNotificationScheduler._();

  static const String _storageKey = 'windows_scheduled_notifications';
  static const String _taskName = 'ChillEastNotify';

  final List<WindowsNotificationItem> _items = [];
  Timer? _timer;
  bool _initialized = false;
  bool _notifierReady = false;

  bool get isInitialized => _initialized;

  String get _tempDir => Directory.systemTemp.path;
  String get _pidFile => '$_tempDir\\chilleast_ui.pid';
  String get _logFile => '$_tempDir\\chilleast_notify.log';

  Future<void> _ensureNotifier() async {
    if (_notifierReady) return;
    await localNotifier.setup(
      appName: 'ChillEast',
      shortcutPolicy: ShortcutPolicy.requireCreate,
    );
    _notifierReady = true;
    debugPrint('✅ local_notifier setup ok');
  }

  /// UI 进程启动时调用。
  Future<void> init() async {
    if (_initialized) return;
    try {
      await _ensureNotifier();
    } catch (e) {
      debugPrint('⚠️ local_notifier setup failed: $e');
      return;
    }
    await _load();
    await _writeUiPid();
    await ensureDaemonTask();
    _timer ??= Timer.periodic(const Duration(seconds: 20), (_) => _tick());
    _initialized = true;
    _tick();
  }

  /// 后台守护：不带 UI，检查一次到期通知后退出。返回弹出的条数。
  Future<int> runDaemonOnce() async {
    // UI 正在运行就让 UI 自己弹，避免重复。
    if (await _isUiRunning()) {
      await _log('daemon skipped: UI running');
      return 0;
    }
    try {
      await _ensureNotifier();
    } catch (e) {
      await _log('daemon notifier setup failed: $e');
      return 0;
    }
    await _load();
    final now = DateTime.now();
    final due = _items.where((e) => !e.when.isAfter(now)).toList();
    for (final item in due) {
      _items.remove(item);
      await showNow(id: item.id, title: item.title, body: item.body);
    }
    if (due.isNotEmpty) await _save();
    await _log('daemon due=${due.length}');
    return due.length;
  }

  Future<void> _writeUiPid() async {
    try {
      await File(_pidFile).writeAsString('$pid');
    } catch (_) {}
  }

  Future<bool> _isUiRunning() async {
    try {
      final f = File(_pidFile);
      if (!await f.exists()) return false;
      final p = int.tryParse((await f.readAsString()).trim());
      if (p == null) return false;
      final r = await Process.run('tasklist', ['/FI', 'PID eq $p', '/NH'])
          .timeout(const Duration(seconds: 3));
      return r.stdout.toString().contains('$p');
    } catch (_) {
      return false;
    }
  }

  Future<void> _log(String message) async {
    try {
      await File(_logFile).writeAsString(
        '${DateTime.now().toIso8601String()}  $message\n',
        mode: FileMode.append,
        flush: true,
      );
    } catch (_) {}
  }

  /// 注册“每 15 分钟跑一次后台守护”的计划任务（当前用户，无需管理员）。
  Future<void> ensureDaemonTask() async {
    if (!Platform.isWindows) return;
    try {
      final dir = Directory('$_tempDir\\ChillEast');
      await dir.create(recursive: true);
      final bat = File('${dir.path}\\notify-daemon.bat');
      final exe = Platform.resolvedExecutable;
      await bat.writeAsString(
        '@echo off\r\n'
        'set CHILLEAST_NOTIFY_DAEMON=1\r\n'
        'start "" "$exe"\r\n',
      );
      final result = await Process.run('schtasks', [
        '/Create',
        '/SC',
        'MINUTE',
        '/MO',
        '15',
        '/TN',
        _taskName,
        '/TR',
        '"${bat.path}"',
        '/F',
      ]);
      debugPrint('schtasks create exit=${result.exitCode}');
      if (result.exitCode != 0) {
        debugPrint('schtasks stdout: ${result.stdout}');
        debugPrint('schtasks stderr: ${result.stderr}');
      }
    } catch (e) {
      debugPrint('⚠️ ensureDaemonTask failed: $e');
    }
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw);
      if (list is List) {
        _items
          ..clear()
          ..addAll(list
              .whereType<Map>()
              .map((e) => WindowsNotificationItem.fromJson(
                  Map<String, dynamic>.from(e))));
      }
    } catch (e) {
      debugPrint('⚠️ load windows notifications failed: $e');
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(_items.map((e) => e.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('⚠️ save windows notifications failed: $e');
    }
  }

  int get pendingCount => _items.length;

  Future<void> schedule({
    required int id,
    required DateTime when,
    required String title,
    required String body,
    String payload = '',
  }) async {
    _items.removeWhere((e) => e.id == id);
    _items.add(WindowsNotificationItem(
      id: id,
      epochMs: when.millisecondsSinceEpoch,
      title: title,
      body: body,
      payload: payload,
    ));
    await _save();
  }

  Future<void> cancel(int id) async {
    final before = _items.length;
    _items.removeWhere((e) => e.id == id);
    if (_items.length != before) await _save();
  }

  Future<void> cancelAll() async {
    _items.clear();
    await _save();
  }

  Future<void> showNow({
    int? id,
    required String title,
    required String body,
  }) async {
    try {
      final n = LocalNotification(
        identifier: id?.toString(),
        title: title,
        body: body,
      );
      // 无窗口的守护进程里 show() 可能等不到消息循环，加超时避免卡住进程。
      await n.show().timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('⚠️ show windows notification failed: $e');
    }
  }

  void _tick() {
    if (_items.isEmpty) return;
    final now = DateTime.now();
    final due = _items.where((e) => !e.when.isAfter(now)).toList();
    if (due.isEmpty) return;
    for (final item in due) {
      _items.remove(item);
      showNow(id: item.id, title: item.title, body: item.body);
    }
    _save();
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}
