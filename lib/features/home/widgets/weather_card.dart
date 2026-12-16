import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/weather_provider.dart';

class WeatherCard extends ConsumerWidget {
  const WeatherCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weather = ref.watch(weatherProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final hasPriorityWarning = weather.hasAlert || weather.isRaining || weather.isRainSoon;

    final borderColor = hasPriorityWarning
        ? Colors.orange.shade700
        : (isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE0E0E0));

    final backgroundColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: borderColor,
          width: hasPriorityWarning ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              weather.isRaining || weather.isRainSoon
                  ? Icons.umbrella_outlined
                  : Icons.wb_sunny_outlined,
              size: 26,
              color: hasPriorityWarning ? Colors.orange : theme.colorScheme.primary,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        '${weather.cityName} · ${weather.condition}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : const Color(0xFF222222),
                        ),
                      ),
                      if (weather.hasAlert) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            weather.alertText,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Colors.orange.shade700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (weather.precipitationText.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      weather.precipitationText,
                      style: TextStyle(
                        fontSize: 13,
                        color: hasPriorityWarning
                            ? (isDark ? Colors.orangeAccent : Colors.orange.shade800)
                            : (isDark ? Colors.white60 : Colors.black54),
                        fontWeight: hasPriorityWarning ? FontWeight.w500 : FontWeight.normal,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${weather.temperature}°C',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : const Color(0xFF202124),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
