import 'package:ChillEast/core/theme/app_theme.dart';
import 'package:ChillEast/features/homework/providers/homework_provider.dart';
import 'package:ChillEast/features/homework/screens/homework_screen.dart';
import 'package:ChillEast/features/homework/services/homework_storage.dart';
import 'package:ChillEast/l10n/app_localizations.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeHomeworkStorage extends HomeworkStorage {
  @override
  Future<List<HomeworkModel>> readHomeworkList() async => [];

  @override
  Future<void> saveHomeworkList(List<HomeworkModel> homeworks) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Add homework sheet uses transparent input in dark mode and does not double-apply keyboard insets',
    (tester) async {
      const screenSize = Size(400, 800);
      const keyboardHeight = 300.0;

      tester.view.physicalSize = screenSize;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeworkStorageProvider.overrideWithValue(_FakeHomeworkStorage()),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
            home: Scaffold(
              body: Navigator(
                onGenerateRoute: (_) => MaterialPageRoute<void>(
                  builder: (_) => const HomeworkScreen(),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Open the add-homework bottom sheet.
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();

      // Simulate the soft keyboard opening.
      tester.view.viewInsets = const FakeViewPadding(bottom: keyboardHeight);
      await tester.pumpAndSettle();

      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.decoration?.filled, isFalse);
      expect(textField.decoration?.fillColor, isNull);

      // The sheet content (bottom-most widget inside the sheet) should sit right
      // above the keyboard (y = 800 - 300 = 500), not double-shifted to 200.
      final saveButtonBottom = tester.getBottomLeft(find.byIcon(Icons.history_edu_rounded)).dy;
      expect(saveButtonBottom, greaterThan(screenSize.height - keyboardHeight - 80));
      expect(saveButtonBottom, lessThanOrEqualTo(screenSize.height - keyboardHeight));
    },
  );
}
