@Tags(['golden'])
library;

import 'package:ChillEast/app/mock/mock_mode.dart';
import 'package:ChillEast/core/widgets/design_gallery_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/mock_app_harness.dart';

void main() {
  testWidgets('DesignGalleryPage light golden', (tester) async {
    await pumpMockScreen(
      tester,
      child: const DesignGalleryPage(),
      brightness: Brightness.light,
      viewport: const Size(390, 844),
      locale: const Locale('en'),
      overrides: buildMockProviderOverrides(),
    );

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('design_gallery_light.png'),
    );
  });

  testWidgets('DesignGalleryPage dark golden', (tester) async {
    await pumpMockScreen(
      tester,
      child: const DesignGalleryPage(),
      brightness: Brightness.dark,
      viewport: const Size(390, 844),
      locale: const Locale('en'),
      overrides: buildMockProviderOverrides(),
    );

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('design_gallery_dark.png'),
    );
  });
}
