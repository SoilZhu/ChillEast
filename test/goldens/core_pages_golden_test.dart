@Tags(['golden'])
library;

import 'package:ChillEast/app/mock/mock_mode.dart';
import 'package:ChillEast/features/home/screens/home_screen.dart';
import 'package:ChillEast/features/score/screens/score_screen.dart';
import 'package:ChillEast/features/timetable/screens/timetable_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/mock_app_harness.dart';

void main() {
  testWidgets('HomeScreen normal golden', (tester) async {
    await pumpMockScreen(
      tester,
      child: const HomeScreen(),
      brightness: Brightness.light,
      viewport: const Size(390, 844),
      locale: const Locale('en'),
      overrides: buildMockProviderOverrides(),
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 300));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('core_home_light.png'),
    );
  });

  testWidgets('TimetableScreen normal golden', (tester) async {
    await pumpMockScreen(
      tester,
      child: const TimetableScreen(),
      brightness: Brightness.light,
      viewport: const Size(390, 844),
      locale: const Locale('en'),
      overrides: buildMockProviderOverrides(),
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 300));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('core_timetable_light.png'),
    );
  });

  testWidgets('ScoreScreen normal golden', (tester) async {
    await pumpMockScreen(
      tester,
      child: const ScoreScreen(),
      brightness: Brightness.light,
      viewport: const Size(390, 844),
      locale: const Locale('en'),
      overrides: buildMockProviderOverrides(),
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 300));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('core_score_light.png'),
    );
  });
}
