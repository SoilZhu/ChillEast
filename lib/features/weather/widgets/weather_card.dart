import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/contracts/weather_contracts.dart';
import '../../../core/theme/app_tokens.dart';
import '../providers/weather_provider.dart';
import '../services/weather_location_store.dart';

/// Native home-feed weather card. Uses the same card treatment as the other
/// home feed sections; weather site HTML is never rendered here.
class WeatherCard extends ConsumerWidget {
  const WeatherCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedLocation = ref.watch(selectedWeatherLocationProvider);
    final snapshot = ref.watch(weatherSnapshotProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(
              child: Text(
                '天气',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            selectedLocation.maybeWhen(
              data: (location) => IconButton(
                tooltip: '更换地区',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.location_on_outlined, size: 20),
                onPressed: () => _openLocationPicker(context, ref),
              ),
              orElse: () => const SizedBox.shrink(),
            ),
            IconButton(
              tooltip: '刷新天气',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.refresh_rounded, size: 20),
              onPressed: () => ref.invalidate(weatherSnapshotProvider),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _WeatherCardBody(
          snapshot: snapshot,
          onTap: () => _openDetails(context),
          onRetry: () => ref.invalidate(weatherSnapshotProvider),
        ),
      ],
    );
  }

  Future<void> _openDetails(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => const _WeatherDetailsSheet(),
    );
  }

  Future<void> _openLocationPicker(BuildContext context, WidgetRef ref) async {
    final locations = await ref.read(weatherLocationsProvider.future);
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _WeatherLocationPicker(
        locations: locations,
        onSelected: (location) async {
          await saveWeatherLocation(location);
          ref.invalidate(selectedWeatherLocationProvider);
          ref.invalidate(weatherSnapshotProvider);
        },
      ),
    );
  }
}

class _WeatherCardBody extends StatelessWidget {
  const _WeatherCardBody({
    required this.snapshot,
    required this.onTap,
    required this.onRetry,
  });

  final AsyncValue<WeatherSnapshot> snapshot;
  final VoidCallback onTap;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background = theme.colorScheme.surface;
    final border = theme.colorScheme.outlineVariant;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.card,
        border: Border.all(color: border),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.card,
        child: snapshot.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Row(
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 12),
                Text('正在获取天气…'),
              ],
            ),
          ),
          error: (error, _) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(Icons.cloud_off_outlined, color: theme.colorScheme.tertiary),
                const SizedBox(width: 12),
                const Expanded(child: Text('天气暂时无法获取')),
                TextButton(onPressed: onRetry, child: const Text('重试')),
              ],
            ),
          ),
          data: (data) {
            final current = data.current;
            final city = data.location.displayName;
            final temperature = current.temperature == null
                ? '--'
                : '${current.temperature!.round()}°';
            final high = data.daily.isEmpty ? null : data.daily.first.high;
            final low = data.daily.isEmpty ? null : data.daily.first.low;
            final range = high == null || low == null
                ? ''
                : '${high.round()}° / ${low.round()}°';
            final condition = current.condition.isEmpty ? '暂无天气现象' : current.condition;
            final updated = data.updatedAt?.toLocal();
            final updatedText = updated == null
                ? ''
                : '${updated.hour.toString().padLeft(2, '0')}:${updated.minute.toString().padLeft(2, '0')} 更新';

            return InkWell(
              borderRadius: AppRadius.card,
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: SvgPicture.asset(
                        'assets/images/weather_icon.svg',
                        width: 34,
                        height: 34,
                        semanticsLabel: condition,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            city,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            [
                              condition,
                              if (range.isNotEmpty) range,
                              if (updatedText.isNotEmpty) updatedText,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (data.stale) ...[
                            const SizedBox(height: 3),
                            Text(
                              '当前显示缓存数据',
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.colorScheme.error,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      temperature,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w500,
                        height: 1,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _WeatherDetailsSheet extends ConsumerWidget {
  const _WeatherDetailsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(weatherSnapshotProvider);
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: snapshot.when(
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(),
            ),
          ),
          error: (error, _) => Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 40),
                const SizedBox(height: 12),
                const Text('天气暂时无法获取'),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => ref.invalidate(weatherSnapshotProvider),
                  child: const Text('重试'),
                ),
              ],
            ),
          ),
          data: (data) {
            final current = data.current;
            final updated = data.updatedAt?.toLocal();
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.location.displayName,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    data.location.precision == 'district' ? '区级站点数据' : '站点近似数据',
                    style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      SvgPicture.asset(
                        'assets/images/weather_icon.svg',
                        width: 58,
                        height: 58,
                        semanticsLabel: current.condition,
                      ),
                      const SizedBox(width: 16),
                      Text(
                        current.temperature == null
                            ? '--'
                            : '${current.temperature!.round()}°',
                        style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w300),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(current.condition, style: const TextStyle(fontSize: 17)),
                            if (current.feelsLike != null)
                              Text('体感 ${current.feelsLike!.round()}°'),
                            if (current.humidity != null)
                              Text('湿度 ${current.humidity!.round()}%'),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    [
                      if (current.windDirection.isNotEmpty || current.windScale.isNotEmpty)
                        '${current.windDirection} ${current.windScale}'.trim(),
                      if (current.pressure != null) '气压 ${current.pressure!.round()} hPa',
                    ].join(' · '),
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  if (updated != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '更新于 ${updated.month}/${updated.day} ${updated.hour.toString().padLeft(2, '0')}:${updated.minute.toString().padLeft(2, '0')}',
                      style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                  if (data.alarms.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text('气象预警', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    for (final alarm in data.alarms)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text('${alarm.level} ${alarm.title}'),
                      ),
                  ],
                  if (data.daily.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text('未来天气', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    for (final day in data.daily)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 58,
                              child: Text(day.date.length >= 10 ? day.date.substring(5, 10) : day.date),
                            ),
                            SizedBox(
                              width: 36,
                              child: Text(day.high == null ? '--' : '${day.high!.round()}°'),
                            ),
                            SizedBox(
                              width: 36,
                              child: Text(day.low == null ? '--' : '${day.low!.round()}°'),
                            ),
                            Expanded(child: Text('${day.dayText} / ${day.nightText}')),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _WeatherLocationPicker extends StatefulWidget {
  const _WeatherLocationPicker({
    required this.locations,
    required this.onSelected,
  });

  final List<WeatherLocation> locations;
  final Future<void> Function(WeatherLocation location) onSelected;

  @override
  State<_WeatherLocationPicker> createState() => _WeatherLocationPickerState();
}

class _WeatherLocationPickerState extends State<_WeatherLocationPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim();
    final filtered = q.isEmpty
        ? widget.locations
        : widget.locations
            .where((location) =>
                '${location.province}${location.city}${location.district}'.contains(q))
            .toList(growable: false);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: '搜索省、市、区，例如：岳麓区',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final location = filtered[index];
                  return ListTile(
                    dense: true,
                    title: Text(location.displayName),
                    subtitle: Text(location.province),
                    onTap: () async {
                      await widget.onSelected(location);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
