import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'features/home/screens/main_scaffold.dart';
import 'app/bootstrap/app_bootstrap.dart';
import 'app/bootstrap/startup_tasks.dart';
import 'app/mcp/mcp_tool_registry_bootstrap.dart';
import 'core/mcp/services/mcp_tool_registry_provider.dart';
import 'core/theme/app_theme.dart';
import 'features/onboarding/screens/onboarding_screen.dart';
import 'core/state/auth_state.dart';
import 'core/services/app_navigator.dart';
import 'core/state/locale_provider.dart';
import 'core/utils/l10n_extension.dart';
import 'core/utils/fallback_localizations_delegate.dart';
import 'l10n/app_localizations.dart';

import 'package:flutter_native_splash/flutter_native_splash.dart';

void main() async {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  final bootstrap = AppBootstrap(StartupTasks.production());
  await bootstrap.initialize();

  runApp(
    ProviderScope(
      overrides: [
        mcpToolRegistryProvider.overrideWith(buildAppMcpToolRegistry),
      ],
      child: const LiveHunauApp(),
    ),
  );
  bootstrap.initializeAfterFirstFrame();
}

class LiveHunauApp extends ConsumerWidget {
  const LiveHunauApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final locale = ref.watch(localeProvider);

    return MaterialApp(
      navigatorKey: AppNavigator.navigatorKey,
      title: 'ChillEast',
      onGenerateTitle: (context) => context.l10n.appTitle,
      debugShowCheckedModeBanner: false,
      locale: locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      home: Builder(
        builder: (context) => Container(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            switchInCurve: Curves.easeInOut,
            switchOutCurve: Curves.easeInOut,
            child: _buildHome(context, ref, authState),
          ),
        ),
      ),
    );
  }

  Widget _buildHome(BuildContext context, WidgetRef ref, AuthState authState) {
    if (!authState.isInitialized &&
        authState.status == AuthStatus.authenticating) {
      return const SizedBox.shrink();
    }

    if (!authState.hasAccount) {
      return const OnboardingScreen(key: ValueKey('onboarding'));
    }

    return const MainScaffold(key: ValueKey('main'));
  }
}
