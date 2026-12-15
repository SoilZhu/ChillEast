import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/app_provider_overrides.dart';
import 'app/bootstrap/app_bootstrap.dart';
import 'app/bootstrap/startup_tasks.dart';
import 'app/mcp/mcp_tool_registry_bootstrap.dart';
import 'app/mock/mock_mode.dart';
import 'app/router/app_router.dart';
import 'core/mcp/services/mcp_tool_registry_provider.dart';
import 'core/theme/app_theme.dart';
import 'core/state/locale_provider.dart';
import 'core/utils/l10n_extension.dart';
import 'core/utils/fallback_localizations_delegate.dart';
import 'l10n/app_localizations.dart';

import 'package:flutter_native_splash/flutter_native_splash.dart';

void main() async {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
  }

  final bootstrap = AppBootstrap(
    kChilleastMockMode ? StartupTasks.mock() : StartupTasks.production(),
  );
  await bootstrap.initialize();

  runApp(
    ProviderScope(
      overrides: [
        mcpToolRegistryProvider.overrideWith(buildAppMcpToolRegistry),
        ...buildAppProviderOverrides(),
        if (kChilleastMockMode) ...buildMockProviderOverrides(),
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
    final router = ref.watch(goRouterProvider);
    final locale = ref.watch(localeProvider);

    return MaterialApp.router(
      routerConfig: router,
      title: 'ChillEast',
      onGenerateTitle: (context) => context.l10n.appTitle,
      debugShowCheckedModeBanner: false,
      locale: locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
    );
  }
}
