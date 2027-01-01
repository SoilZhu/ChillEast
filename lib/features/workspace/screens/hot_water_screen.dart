import 'dart:async';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/l10n_extension.dart';
import '../services/hot_water_service.dart';
import 'scanner_screen.dart';

/// 宿舍热水开阀控制与消费记录页。
class HotWaterScreen extends ConsumerStatefulWidget {
  final String? initialPoscode;

  const HotWaterScreen({super.key, this.initialPoscode});

  @override
  ConsumerState<HotWaterScreen> createState() => _HotWaterScreenState();
}

class _HotWaterScreenState extends ConsumerState<HotWaterScreen> {
  final TextEditingController _poscodeController = TextEditingController();
  final FocusNode _poscodeFocus = FocusNode();

  List<HotWaterRecord> _records = const [];
  List<String> _historyPoscodes = const [];
  bool _loadingRecords = true;
  String? _recordsError;

  bool _submitting = false;
  HotWaterValveResult? _activeValve;
  DateTime? _startedAt;
  Timer? _elapsedTimer;
  Duration _elapsed = Duration.zero;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _poscodeController.dispose();
    _poscodeFocus.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final initialCode = widget.initialPoscode?.trim();
    if (initialCode != null &&
        RegExp(r'^\d{6}$').hasMatch(initialCode) &&
        _poscodeController.text.isEmpty) {
      _poscodeController.text = initialCode;
    }
    final service = ref.read(hotWaterServiceProvider);
    final saved = await service.loadSavedPoscode();
    final localHistory = await service.loadPoscodeHistory();
    if (mounted && saved != null && _poscodeController.text.isEmpty) {
      _poscodeController.text = saved;
    }
    await _loadRecords(localHistory: localHistory, savedPoscode: saved);
  }

  String _mapError(Object error) {
    if (error is HotWaterValveException) {
      return switch (error.type) {
        HotWaterValveError.busy => context.l10n.hotWaterBusy,
        HotWaterValveError.offline => context.l10n.hotWaterOffline,
        HotWaterValveError.unknown =>
          error.message.isNotEmpty ? error.message : context.l10n.hotWaterFailed,
      };
    }
    if (error is AuthorizationException) {
      return context.l10n.hotWaterAuthFailed;
    }
    if (error is CampusException) {
      return error.message;
    }
    return context.l10n.loadFailedCheckNetwork;
  }

  void _syncPoscodeHistory(
    List<HotWaterRecord> records, {
    List<String>? localHistory,
    String? savedPoscode,
  }) {
    final seen = <String>{};
    final merged = <String>[];
    void addCode(String? code) {
      final trimmed = code?.trim() ?? '';
      if (trimmed.isNotEmpty && seen.add(trimmed)) {
        merged.add(trimmed);
      }
    }

    addCode(savedPoscode);
    for (final code in localHistory ?? _historyPoscodes) {
      addCode(code);
    }
    for (final record in records) {
      addCode(record.poscode);
    }

    _historyPoscodes = merged;
    if (_poscodeController.text.isEmpty && merged.isNotEmpty) {
      _poscodeController.text = merged.first;
    }
  }

  Future<void> _loadRecords({
    List<String>? localHistory,
    String? savedPoscode,
  }) async {
    setState(() {
      _loadingRecords = true;
      _recordsError = null;
    });
    try {
      final records = await ref.read(hotWaterServiceProvider).getRecords();
      if (!mounted) return;
      setState(() {
        _records = records;
        _syncPoscodeHistory(
          records,
          localHistory: localHistory,
          savedPoscode: savedPoscode,
        );
      });
    } catch (e) {
      if (mounted) {
        setState(() => _recordsError = _mapError(e));
      }
    } finally {
      if (mounted) {
        setState(() => _loadingRecords = false);
      }
    }
  }

  void _startTimer() {
    _elapsedTimer?.cancel();
    _startedAt = DateTime.now();
    _elapsed = Duration.zero;
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _startedAt == null) return;
      setState(() {
        _elapsed = DateTime.now().difference(_startedAt!);
      });
    });
  }

  void _stopTimer() {
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    _startedAt = null;
    _elapsed = Duration.zero;
  }

  String? _extractPoscode(String raw) {
    final trimmed = raw.trim();
    final uri = Uri.tryParse(trimmed);
    final queryCode = uri?.queryParameters['poscode']?.trim();
    if (queryCode != null && RegExp(r'^\d{6}$').hasMatch(queryCode)) {
      return queryCode;
    }
    final match = RegExp(r'(?<!\d)(\d{6})(?!\d)').firstMatch(trimmed);
    return match?.group(1);
  }

  Future<void> _handleScan() async {
    _poscodeFocus.unfocus();
    final raw = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const ScannerScreen()),
    );
    if (!mounted || raw == null || raw.trim().isEmpty) return;

    final code = _extractPoscode(raw);
    if (code == null) {
      setState(() => _actionError = context.l10n.hotWaterPoscodeHint);
      return;
    }
    setState(() {
      _poscodeController.text = code;
      _actionError = null;
    });
  }

  Future<void> _handleStart() async {
    final poscode = _poscodeController.text.trim();
    if (poscode.length != 6) {
      setState(() => _actionError = context.l10n.hotWaterPoscodeHint);
      return;
    }
    _poscodeFocus.unfocus();
    setState(() {
      _submitting = true;
      _actionError = null;
    });

    try {
      final result = await ref.read(hotWaterServiceProvider).start(poscode);
      if (!mounted) return;
      final usedCode = result.poscode.isNotEmpty ? result.poscode : poscode;
      setState(() {
        _activeValve = result;
        _historyPoscodes = [
          usedCode,
          ..._historyPoscodes.where((e) => e != usedCode),
        ];
      });
      _startTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.hotWaterStarted(
              result.posname.isNotEmpty ? result.posname : result.poscode,
            ),
          ),
          backgroundColor: const Color(0xFF09C489),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _actionError = _mapError(e));
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _handleStop() async {
    final poscode = _activeValve?.poscode ?? _poscodeController.text.trim();
    if (poscode.isEmpty) return;

    setState(() {
      _submitting = true;
      _actionError = null;
    });
    try {
      await ref.read(hotWaterServiceProvider).stop(poscode);
      if (!mounted) return;
      _stopTimer();
      setState(() {
        _activeValve = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.hotWaterStopped),
          backgroundColor: const Color(0xFF09C489),
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _loadRecords();
    } catch (e) {
      if (mounted) {
        setState(() => _actionError = _mapError(e));
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  String _formatElapsed(Duration d) {
    final minutes = d.inMinutes.toString().padLeft(2, '0');
    final seconds = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(context.l10n.funcHotWater),
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: theme.scaffoldBackgroundColor,
        foregroundColor: isDark ? Colors.white : Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: context.l10n.refresh,
            onPressed: _loadingRecords ? null : _loadRecords,
          ),
        ],
      ),
      body: RefreshIndicator(
        color: const Color(0xFF09C489),
        onRefresh: _loadRecords,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
          children: [
            _buildControlCard(isDark),
            const SizedBox(height: 22),
            Text(
              context.l10n.hotWaterRecords,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
            const SizedBox(height: 10),
            if (_loadingRecords && _records.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: CircularProgressIndicator(color: Color(0xFF09C489)),
                ),
              )
            else if (_recordsError != null && _records.isEmpty)
              _buildRecordsErrorCard(isDark)
            else if (_records.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Text(
                    context.l10n.hotWaterNoRecords,
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark ? Colors.white38 : Colors.grey,
                    ),
                  ),
                ),
              )
            else ...[
              if (_loadingRecords) const LinearProgressIndicator(),
              ..._records.map((r) => _buildRecordCard(r, isDark)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildControlCard(bool isDark) {
    final active = _activeValve;
    final borderColor =
        isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE0E0E0);
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;

    if (active == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.l10n.hotWaterDeviceCode,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white70 : Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _poscodeController,
            focusNode: _poscodeFocus,
            keyboardType: TextInputType.number,
            maxLength: 6,
            onChanged: (_) => setState(() {}),
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              hintText: context.l10n.hotWaterPoscodeHint,
              counterText: '',
              prefixIcon: const Icon(
                Icons.water_drop_outlined,
                color: Color(0xFF09C489),
              ),
              suffixIcon: IconButton(
                icon: const Icon(Icons.qr_code_scanner_rounded),
                tooltip: context.l10n.scanQrCode,
                onPressed: _submitting ? null : _handleScan,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(
                  color: Color(0xFF09C489),
                  width: 1.5,
                ),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF09C489),
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            onPressed: _submitting ? null : _handleStart,
            child: _submitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    context.l10n.hotWaterStart,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
          if (_historyPoscodes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  '${context.l10n.hotWaterHistoryDevices}:',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white54 : Colors.black54,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: _historyPoscodes.map((code) {
                      final isSelected = _poscodeController.text.trim() == code;
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () {
                            setState(() {
                              _poscodeController.text = code;
                              _actionError = null;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFF09C489)
                                      .withValues(alpha: 0.12)
                                  : (isDark
                                      ? const Color(0xFF1E1E1E)
                                      : Colors.white),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isSelected
                                    ? const Color(0xFF09C489)
                                    : borderColor,
                                width: 1,
                              ),
                            ),
                            child: Text(
                              code,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                                color: isSelected
                                    ? const Color(0xFF09C489)
                                    : (isDark
                                        ? Colors.white70
                                        : Colors.black87),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ],
          if (_actionError != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                _actionError!,
                style: const TextStyle(fontSize: 13, color: Colors.redAccent),
              ),
            ),
          ],
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
            Row(
              children: [
                const Icon(
                  Icons.water_drop_rounded,
                  color: Color(0xFF09C489),
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        active.posname.isNotEmpty
                            ? active.posname
                            : context.l10n.hotWaterInUse,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${context.l10n.hotWaterDeviceCode}: ${active.poscode}',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white54 : Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF09C489).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _formatElapsed(_elapsed),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF09C489),
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF4D4F),
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              onPressed: _submitting ? null : _handleStop,
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      context.l10n.hotWaterStop,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          if (_actionError != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                _actionError!,
                style: const TextStyle(fontSize: 13, color: Colors.redAccent),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRecordsErrorCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0xFFE0E0E0),
        ),
      ),
      child: Column(
        children: [
          Text(_recordsError!),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _loadRecords,
            child: Text(context.l10n.retry),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordCard(HotWaterRecord record, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0xFFE0E0E0),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.beginTime.isNotEmpty
                      ? record.beginTime
                      : record.poscode,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 12,
                  children: [
                    if (record.poscode.isNotEmpty)
                      Text(
                        '${context.l10n.hotWaterDeviceCode}: ${record.poscode}',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white54 : Colors.black54,
                        ),
                      ),
                    if (record.duration.isNotEmpty)
                      Text(
                        '${context.l10n.hotWaterDuration}: ${record.duration}',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white54 : Colors.black54,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '-¥${record.amount}',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Color(0xFF09C489),
            ),
          ),
        ],
      ),
    );
  }
}
