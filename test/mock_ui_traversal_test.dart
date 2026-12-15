import 'package:ChillEast/app/mock/mock_mode.dart';
import 'package:ChillEast/core/state/auth_state.dart';
import 'package:ChillEast/core/widgets/app_state_views.dart';
import 'package:ChillEast/core/widgets/design_gallery_page.dart';
import 'package:ChillEast/features/home/screens/home_screen.dart';
import 'package:ChillEast/features/score/screens/score_screen.dart';
import 'package:ChillEast/features/timetable/screens/timetable_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/mock_app_harness.dart';

void main() {
  test('buildMockProviderOverrides provides authenticated mock AuthState', () {
    final container = ProviderContainer(overrides: buildMockProviderOverrides());
    addTearDown(container.dispose);

    final auth = container.read(authStateProvider);
    expect(auth.status, AuthStatus.authenticated);
    expect(auth.isInitialized, isTrue);
    expect(auth.username, isNotEmpty);
  });

  group('Headless Mock UI traversal (zero overflow & semantics)', () {
    const viewports = <Size>[
      Size(390, 844),
      Size(840, 1180),
    ];
    const brightnesses = <Brightness>[
      Brightness.light,
      Brightness.dark,
    ];
    const locales = <Locale>[
      Locale('zh'),
      Locale('en'),
    ];

    for (final brightness in brightnesses) {
      for (final viewport in viewports) {
        for (final locale in locales) {
          testWidgets(
            'DesignGalleryPage renders cleanly ($brightness, ${viewport.width.toInt()}x${viewport.height.toInt()}, ${locale.languageCode})',
            (tester) async {
              final semanticsHandle = tester.ensureSemantics();
              try {
                await pumpMockScreen(
                  tester,
                  child: const DesignGalleryPage(),
                  brightness: brightness,
                  viewport: viewport,
                  locale: locale,
                  overrides: buildMockProviderOverrides(),
                );

                expect(find.text('Design Gallery'), findsOneWidget);
                expect(find.text('BrandSwitch'), findsOneWidget);
                expect(
                  tester.getSemantics(find.text('Design Gallery')),
                  isNotNull,
                );
              } finally {
                semanticsHandle.dispose();
              }
            },
          );
        }
      }
    }

    final coreScreens = <String, Widget Function()>{
      'HomeScreen': () => const HomeScreen(),
      'TimetableScreen': () => const TimetableScreen(),
      'ScoreScreen': () => const ScoreScreen(),
    };

    for (final entry in coreScreens.entries) {
      for (final brightness in brightnesses) {
        for (final viewport in viewports) {
          testWidgets(
            '${entry.key} renders cleanly ($brightness, ${viewport.width.toInt()}x${viewport.height.toInt()})',
            (tester) async {
              await pumpMockScreen(
                tester,
                child: entry.value(),
                brightness: brightness,
                viewport: viewport,
                locale: const Locale('en'),
                overrides: buildMockProviderOverrides(),
                settle: false,
              );
              await tester.pump(const Duration(milliseconds: 300));
              expect(find.byType(ErrorWidget), findsNothing);
            },
          );
        }
      }
    }

    testWidgets('AppLoadingState renders without overflow', (tester) async {
      await pumpMockScreen(
        tester,
        settle: false,
        child: const AppPageScaffold(
          title: 'Loading Preview',
          body: AppLoadingState(label: 'Loading mock data...'),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Loading mock data...'), findsOneWidget);
    });
  });
}
