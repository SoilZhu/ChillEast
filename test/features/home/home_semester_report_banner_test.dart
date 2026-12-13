import 'package:ChillEast/core/state/auth_state.dart';
import 'package:ChillEast/features/home/providers/home_hooks.dart';
import 'package:ChillEast/features/home/providers/home_semester_report_banner_provider.dart';
import 'package:ChillEast/features/home/widgets/home_semester_report_banner.dart';
import 'package:ChillEast/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthNotifier extends AuthNotifier {
  final AuthStatus _status;
  _FakeAuthNotifier(this._status);

  @override
  AuthState build() => AuthState(status: _status, isInitialized: true);
}

Widget _buildTestApp({
  required AuthStatus authStatus,
  required HomeSemesterStatus semesterStatus,
  required void Function(String routePath, {Object? extra, String? id})
      onNavigate,
}) {
  return ProviderScope(
    overrides: [
      authStateProvider.overrideWith(() => _FakeAuthNotifier(authStatus)),
      homeSemesterStatusProvider.overrideWith((ref) async => semesterStatus),
    ],
    child: MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: HomeSemesterReportBanner(onNavigate: onNavigate),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('hides banner when user is unauthenticated', (tester) async {
    await tester.pumpWidget(
      _buildTestApp(
        authStatus: AuthStatus.unauthenticated,
        semesterStatus: (currentWeek: 14, semesterKey: '2026-09-07'),
        onNavigate: (_, {extra, id}) {},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('你的学期回顾已生成'), findsNothing);
  });

  testWidgets('hides banner before week 14', (tester) async {
    await tester.pumpWidget(
      _buildTestApp(
        authStatus: AuthStatus.authenticated,
        semesterStatus: (currentWeek: 13, semesterKey: '2026-09-07'),
        onNavigate: (_, {extra, id}) {},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('你的学期回顾已生成'), findsNothing);
  });

  testWidgets('shows banner at week 14+ and hides after tapping to open',
      (tester) async {
    String? navigatedRoute;
    String? navigatedId;

    await tester.pumpWidget(
      _buildTestApp(
        authStatus: AuthStatus.authenticated,
        semesterStatus: (currentWeek: 14, semesterKey: '2026-09-07'),
        onNavigate: (routePath, {extra, id}) {
          navigatedRoute = routePath;
          navigatedId = id;
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('你的学期回顾已生成'), findsOneWidget);

    await tester.tap(find.text('你的学期回顾已生成'));
    await tester.pumpAndSettle();

    expect(navigatedRoute, '/semester_report');
    expect(navigatedId, 'semester_report');
    expect(find.text('你的学期回顾已生成'), findsNothing);

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(HomeSemesterReportViewedNotifier.prefsKey),
      '2026-09-07',
    );
  });

  testWidgets('hides banner when more menu close is tapped without navigating',
      (tester) async {
    var navigated = false;

    await tester.pumpWidget(
      _buildTestApp(
        authStatus: AuthStatus.authenticated,
        semesterStatus: (currentWeek: 16, semesterKey: '2026-09-07'),
        onNavigate: (_, {extra, id}) => navigated = true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('你的学期回顾已生成'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();

    expect(navigated, isFalse);
    expect(find.text('你的学期回顾已生成'), findsNothing);

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(HomeSemesterReportViewedNotifier.prefsKey),
      '2026-09-07',
    );
  });

  testWidgets('shows banner again in a new semester', (tester) async {
    SharedPreferences.setMockInitialValues({
      HomeSemesterReportViewedNotifier.prefsKey: '2026-09-07',
    });

    await tester.pumpWidget(
      _buildTestApp(
        authStatus: AuthStatus.authenticated,
        semesterStatus: (currentWeek: 14, semesterKey: '2027-03-01'),
        onNavigate: (_, {extra, id}) {},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('你的学期回顾已生成'), findsOneWidget);
  });
}
