import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ChillEast/core/state/auth_state.dart';
import 'package:ChillEast/core/utils/fallback_localizations_delegate.dart';
import 'package:ChillEast/features/auth/screens/login_screen.dart';
import 'package:ChillEast/features/profile/screens/about_screen.dart';
import 'package:ChillEast/features/profile/screens/oss_licenses_screen.dart';
import 'package:ChillEast/features/profile/screens/privacy_policy_screen.dart';
import 'package:ChillEast/features/profile/screens/user_agreement_screen.dart';
import 'package:ChillEast/features/profile/widgets/legal_document_view.dart';
import 'package:ChillEast/l10n/app_localizations.dart';

class _TrackingAuthNotifier extends AuthNotifier {
  int loginCalls = 0;

  @override
  AuthState build() => const AuthState(status: AuthStatus.unauthenticated);

  @override
  Future<void> login(String username, String password) async {
    loginCalls++;
  }
}

Widget _buildApp({
  required Widget home,
  Locale locale = const Locale('zh'),
  List<Override> overrides = const [],
}) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, __) => home),
      GoRoute(
        path: '/user_agreement',
        builder: (_, __) => const UserAgreementScreen(),
      ),
      GoRoute(
        path: '/privacy_policy',
        builder: (_, __) => const PrivacyPolicyScreen(),
      ),
      GoRoute(
        path: '/oss_licenses',
        builder: (_, __) => const OssLicensesScreen(),
      ),
    ],
  );

  return ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(
      routerConfig: router,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        AppMaterialLocalizationsDelegate(),
        AppCupertinoLocalizationsDelegate(),
        AppWidgetsLocalizationsDelegate(),
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LegalDocumentView.debugWebViewBuilder = (_, url) => Text(url);
    OssLicensesScreen.debugLicensesStream = () => Stream.fromIterable([
          const LicenseEntryWithLineBreaks(
            ['zeta_pkg'],
            'MIT License\n\nCopyright (c) Zeta',
          ),
          const LicenseEntryWithLineBreaks(
            ['alpha_pkg'],
            'BSD-3-Clause License\n\nCopyright (c) Alpha',
          ),
          const LicenseEntryWithLineBreaks(
            ['alpha_pkg'],
            'BSD-3-Clause License\n\nCopyright (c) Alpha',
          ),
          const LicenseEntryWithLineBreaks(
            ['alpha_pkg'],
            'Additional notice for Alpha',
          ),
        ]);
  });

  tearDown(() {
    LegalDocumentView.debugWebViewBuilder = null;
    OssLicensesScreen.debugLicensesStream = null;
  });

  group('Legal document screens', () {
    testWidgets('UserAgreementScreen loads terms URL in zh locale',
        (tester) async {
      await tester.pumpWidget(_buildApp(home: const UserAgreementScreen()));
      await tester.pumpAndSettle();

      expect(find.text('用户协议'), findsOneWidget);
      expect(find.text(UserAgreementScreen.termsUrl), findsOneWidget);
    });

    testWidgets('UserAgreementScreen loads terms URL in en locale',
        (tester) async {
      await tester.pumpWidget(
        _buildApp(
          home: const UserAgreementScreen(),
          locale: const Locale('en'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('User Agreement'), findsOneWidget);
      expect(find.text(UserAgreementScreen.termsUrl), findsOneWidget);
    });

    testWidgets('PrivacyPolicyScreen loads privacy URL in zh locale',
        (tester) async {
      await tester.pumpWidget(_buildApp(home: const PrivacyPolicyScreen()));
      await tester.pumpAndSettle();

      expect(find.text('隐私政策'), findsOneWidget);
      expect(find.text(PrivacyPolicyScreen.privacyUrl), findsOneWidget);
    });

    testWidgets('PrivacyPolicyScreen loads privacy URL in en locale',
        (tester) async {
      await tester.pumpWidget(
        _buildApp(
          home: const PrivacyPolicyScreen(),
          locale: const Locale('en'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Privacy Policy'), findsOneWidget);
      expect(find.text(PrivacyPolicyScreen.privacyUrl), findsOneWidget);
    });

    testWidgets('OssLicensesScreen lists licenses and opens detail in zh locale',
        (tester) async {
      await tester.pumpWidget(_buildApp(home: const OssLicensesScreen()));
      await tester.pumpAndSettle();

      expect(find.text('开源声明'), findsOneWidget);
      expect(find.text('alpha_pkg'), findsOneWidget);
      expect(find.text('zeta_pkg'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);

      await tester.tap(find.text('alpha_pkg'));
      await tester.pumpAndSettle();

      expect(find.text('BSD-3-Clause License\n\nCopyright (c) Alpha'), findsOneWidget);
      expect(find.text('Additional notice for Alpha'), findsOneWidget);
    });

    testWidgets('OssLicensesScreen displays localized header in en locale',
        (tester) async {
      await tester.pumpWidget(
        _buildApp(
          home: const OssLicensesScreen(),
          locale: const Locale('en'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Open Source Licenses'), findsOneWidget);
      expect(find.text('alpha_pkg'), findsOneWidget);
      expect(find.text('zeta_pkg'), findsOneWidget);
    });
  });

  group('AboutScreen legal entries', () {
    testWidgets(
        'Navigates to UserAgreementScreen, PrivacyPolicyScreen, and OssLicensesScreen',
        (tester) async {
      await tester.pumpWidget(_buildApp(home: const AboutScreen()));
      await tester.pumpAndSettle();

      expect(find.text('用户协议'), findsOneWidget);
      expect(find.text('隐私政策'), findsOneWidget);
      expect(find.text('开源声明'), findsOneWidget);

      await tester.tap(find.text('用户协议'));
      await tester.pumpAndSettle();
      expect(find.byType(UserAgreementScreen), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      await tester.tap(find.text('隐私政策'));
      await tester.pumpAndSettle();
      expect(find.byType(PrivacyPolicyScreen), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      await tester.tap(find.text('开源声明'));
      await tester.pumpAndSettle();
      expect(find.byType(OssLicensesScreen), findsOneWidget);
    });
  });

  group('LoginScreen agreement checkbox', () {
    testWidgets('Requires agreement checkbox before calling login',
        (tester) async {
      final authNotifier = _TrackingAuthNotifier();
      await tester.pumpWidget(
        _buildApp(
          home: const LoginScreen(),
          overrides: [
            authStateProvider.overrideWith(() => authNotifier),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '20230001');
      await tester.enterText(fields.at(1), 'secret');

      await tester.tap(find.text('登录').last);
      await tester.pumpAndSettle();

      expect(authNotifier.loginCalls, 0);
      expect(find.text('请先阅读并同意《用户协议》和《隐私政策》'), findsOneWidget);

      await tester.tap(find.byKey(const Key('login_agreement_checkbox')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('登录').last);
      await tester.pumpAndSettle();

      expect(authNotifier.loginCalls, 1);
    });
  });
}
