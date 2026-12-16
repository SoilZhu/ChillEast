import 'package:ChillEast/core/state/auth_state.dart';
import 'package:ChillEast/core/theme/app_theme.dart';
import 'package:ChillEast/features/profile/providers/personal_info_provider.dart';
import 'package:ChillEast/features/profile/screens/profile_more_screen.dart';
import 'package:ChillEast/features/profile/screens/profile_screen.dart';
import 'package:ChillEast/l10n/app_localizations.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _TestAuthNotifier extends Notifier<AuthState> implements AuthNotifier {
  _TestAuthNotifier(this._initialState);

  final AuthState _initialState;

  @override
  AuthState build() => _initialState;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  const sampleProfile = StudentProfile(
    studentId: '202400001234',
    name: '张三',
    gender: '男',
    dateBirth: '2006-05-01',
    className: '计科2401班',
    majorName: '计算机科学与技术',
    academy: '信息与智能科学技术学院',
    trainingLevel: '本科',
    inGrade: '2024',
  );

  const sampleDorm = DormitoryInfo(
    isAssigned: true,
    building: '金岸1栋',
    unit: '1单元',
    floor: '6楼',
    room: '629',
    bed: '4号床',
  );

  testWidgets(
      'ProfileScreen renders personal center from cache, supports refresh & visibility toggle, and navigates to ProfileMoreScreen',
      (tester) async {
    var profileFetchCount = 0;
    var dormFetchCount = 0;
    StudentProfile? writtenProfile;
    var savedHideAcademic = false;
    var savedHideDormitory = false;

    final router = GoRouter(
      initialLocation: '/profile',
      routes: [
        GoRoute(
          path: '/profile',
          builder: (context, state) => const ProfileScreen(),
        ),
        GoRoute(
          path: '/profile_more',
          builder: (context, state) => const ProfileMoreScreen(),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith(
            () => _TestAuthNotifier(
              const AuthState(
                status: AuthStatus.authenticated,
                username: '202400001234',
                realName: '张三',
                isInitialized: true,
              ),
            ),
          ),
          studentProfileCachedReaderProvider.overrideWithValue(
            () async => sampleProfile,
          ),
          studentProfileCacheWriterProvider.overrideWithValue(
            (profile) async => writtenProfile = profile,
          ),
          personalInfoVisibilityReaderProvider.overrideWithValue(
            () async => (
              hideAcademic: savedHideAcademic,
              hideDormitory: savedHideDormitory,
            ),
          ),
          personalInfoVisibilityWriterProvider.overrideWithValue(
            ({required bool hideAcademic, required bool hideDormitory}) async {
              savedHideAcademic = hideAcademic;
              savedHideDormitory = hideDormitory;
            },
          ),
          studentProfileFetcherProvider.overrideWithValue(
            () async {
              profileFetchCount++;
              return sampleProfile;
            },
          ),
          dormitoryInfoCachedReaderProvider.overrideWithValue(
            () async => sampleDorm,
          ),
          dormitoryInfoFetcherProvider.overrideWithValue(
            ({bool forceRefresh = false}) async {
              dormFetchCount++;
              return sampleDorm;
            },
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Header shows name once (no duplicate 姓名 row in 学籍信息) and studentId once (in 学籍信息 only).
    expect(find.text('张三'), findsOneWidget);
    expect(find.text('姓名'), findsNothing);
    expect(find.text('学籍信息'), findsOneWidget);
    expect(find.text('202400001234'), findsOneWidget);
    expect(find.text('信息与智能科学技术学院'), findsOneWidget);
    expect(find.text('计算机科学与技术'), findsOneWidget);
    expect(find.text('计科2401班'), findsOneWidget);
    expect(find.text('本科'), findsOneWidget);
    expect(find.text('2024'), findsOneWidget);

    // Cache hit should avoid network calls on initial render.
    expect(profileFetchCount, 0);
    expect(dormFetchCount, 0);

    // Tapping refresh button fetches fresh data and updates cache.
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pumpAndSettle();
    expect(profileFetchCount, 1);
    expect(dormFetchCount, 1);
    expect(writtenProfile, sampleProfile);

    // Tapping the first visibility toggle masks academic info values and persists state.
    await tester.tap(find.byIcon(Icons.visibility_outlined).first);
    await tester.pumpAndSettle();
    expect(find.text('202400001234'), findsNothing);
    expect(find.text('••••••'), findsNWidgets(8));
    expect(savedHideAcademic, isTrue);
    expect(savedHideDormitory, isFalse);

    // Tapping again restores academic info values and persists state.
    await tester.tap(find.byIcon(Icons.visibility_off_outlined).first);
    await tester.pumpAndSettle();
    expect(find.text('202400001234'), findsOneWidget);
    expect(savedHideAcademic, isFalse);

    await tester.scrollUntilVisible(find.text('退出登录'), 200);
    await tester.pumpAndSettle();

    expect(find.text('寝室信息'), findsOneWidget);
    expect(find.text('金岸1栋'), findsOneWidget);
    expect(find.text('629'), findsOneWidget);
    expect(find.text('4号床'), findsOneWidget);
    expect(find.text('更多'), findsOneWidget);
    expect(find.text('退出登录'), findsOneWidget);

    // Tapping 更多 opens ProfileMoreScreen without header or logout.
    await tester.tap(find.text('更多'));
    await tester.pumpAndSettle();

    expect(find.byType(ProfileMoreScreen), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);
    expect(find.text('帮助与反馈'), findsOneWidget);
    expect(find.text('开始引导'), findsOneWidget);
    expect(find.text('关于'), findsOneWidget);
    expect(find.text('退出登录'), findsNothing);
    expect(find.byType(CircleAvatar), findsNothing);
  });
}
