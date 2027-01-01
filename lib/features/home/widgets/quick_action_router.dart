import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/plugins/plugin_manager.dart';
import '../../../core/plugins/plugin_manifest.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../../core/utils/location_helper.dart';
import '../providers/home_hooks.dart';

/// 小组件快捷入口路由：与首页快捷功能同款跳转逻辑，供首页与桌面小组件点击复用。
Future<void> openFunctionById(
  BuildContext context,
  WidgetRef ref,
  String id, {
  HomeNavigateCallback? onNavigate,
}) async {
  final authState = ref.read(authStateProvider);
  final isLoggedIn = authState.status == AuthStatus.authenticated;

  void navigate(String routePath, {Object? extra}) {
    if (onNavigate != null) {
      onNavigate(routePath, extra: extra, id: id);
    } else {
      context.push(routePath, extra: extra);
    }
  }

  void requireLogin(String routePath, {Object? extra}) {
    if (isLoggedIn) {
      navigate(routePath, extra: extra);
    } else {
      _showLoginDialog(context, ref);
    }
  }

  if (id.startsWith(PluginEntry.idPrefix)) {
    final parsed = PluginEntry.parseActionId(id);
    if (parsed == null) return;
    final installed = ref
        .read(pluginManagerProvider.notifier)
        .findById(parsed.pluginId);
    if (installed == null || !installed.enabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.pluginRuntimeLoadError),
          behavior: SnackBarBehavior.floating,
        ),
      );
      navigate('/plugins');
      return;
    }
    navigate(
      '/plugin_runtime',
      extra: {'pluginId': parsed.pluginId},
    );
    return;
  }

  switch (id) {
    case 'scan':
      navigate('/scanner?dispatch=1');
      break;
    case 'payment_code':
      requireLogin('/payment_code');
      break;
    case 'recharge':
      requireLogin('/recharge');
      break;
    case 'ele_recharge':
      requireLogin('/electricity_recharge');
      break;
    case 'ele_recharge_0':
      requireLogin('/electricity_recharge', extra: {'initialSlot': 0});
      break;
    case 'ele_recharge_1':
      requireLogin('/electricity_recharge', extra: {'initialSlot': 1});
      break;
    case 'hot_water':
      requireLogin('/hot_water');
      break;
    case 'library':
      requireLogin('/library');
      break;
    case 'empty_classroom':
      requireLogin('/empty_classroom');
      break;
    case 'xgxt':
      requireLogin(
        '/webview',
        extra: {
          'title': context.l10n.funcXgxt,
          'url': AppConstants.xgxtWapUrl,
          'showAppBar': false,
          'showWebBack': false,
          'appBarColor': const Color(0xFF3C8DBC),
        },
      );
      break;
    case 'sunshine':
      requireLogin('/sunshine');
      break;
    case 'questionnaire':
      requireLogin('/questionnaire');
      break;
    case 'leave':
      requireLogin('/leave');
      break;
    case 'repairs':
      requireLogin('/repairs');
      break;
    case 'dormitory':
      requireLogin('/dormitory');
      break;
    case 'ehall':
      requireLogin('/ehall');
      break;
    case 'info_portal':
      requireLogin(
        '/webview',
        extra: {
          'title': context.l10n.funcInfoPortal,
          'url': AppConstants.infoPortalUrl,
          'homeUrl': AppConstants.infoPortalUrl,
          'userAgent': AppConstants.infoPortalUA,
          'showAppBar': false,
          'showWebBack': false,
          'appBarColor': Colors.white,
          'allowExternalLinks': true,
        },
      );
      break;
    case 'borrowing_records':
      requireLogin('/borrowing_records');
      break;
    case 'gym':
      requireLogin(
        '/webview',
        extra: {
          'title': context.l10n.funcGym,
          'url': AppConstants.gymReservationUrl,
          'showWebBack': true,
        },
      );
      break;
    case 'physical_test':
      requireLogin(
        '/webview',
        extra: {
          'title': context.l10n.funcPhysicalTest,
          'url': AppConstants.physicalTestReservationUrl,
          'showWebBack': true,
        },
      );
      break;
    case 'teaching_eval':
      requireLogin('/teaching_eval');
      break;
    case 'score':
      requireLogin('/score');
      break;
    case 'exam':
      navigate('/exam');
      break;
    case 'jwxt':
      requireLogin('/jwxt');
      break;
    case 'email_apply':
      requireLogin('/email_apply');
      break;
    case 'deepseek':
      requireLogin('/deepseek');
      break;
    case 'vpn':
      navigate('/vpn');
      break;
    case 'campus_card':
      if (isLoggedIn) {
        final campusCardTitle = context.l10n.funcCampusCard;
        await [Permission.camera, Permission.photos, Permission.storage]
            .request();
        final url = ref.read(homeCampusCardUrlProvider)?.call() ??
            AppConstants.campusCardUrl;

        if (!context.mounted) return;
        navigate(
          '/webview',
          extra: {
            'title': campusCardTitle,
            'url': url,
            'userAgent': AppConstants.campusCardUA,
            'showWebBack': false,
            'showAppBar': false,
            'appBarColor': const Color(0xFF008268),
          },
        );
      } else {
        _showLoginDialog(context, ref);
      }
      break;
    case 'keychain':
      if (isLoggedIn) {
        final keychainTitle = context.l10n.funcKeychain;
        await [
          Permission.bluetoothScan,
          Permission.bluetoothConnect,
          Permission.locationWhenInUse,
        ].request();
        final launch = await ref.read(homeKeychainLaunchProvider)?.call();

        if (!context.mounted) return;
        if (launch == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.l10n.loadTimeoutCampusNetworkSlow),
              behavior: SnackBarBehavior.floating,
            ),
          );
          break;
        }
        navigate(
          '/webview',
          extra: {
            'title': keychainTitle,
            'url': launch.url,
            'userAgent': launch.userAgent,
            'showWebBack': true,
            'showAppBar': true,
            'enableWanxiaoBleBridge': true,
          },
        );
      } else {
        _showLoginDialog(context, ref);
      }
      break;
    case 'bus':
      navigate('/bus');
      break;
    case 'campus_bus_route':
      navigate('/campus_bus_route');
      break;
    case 'cs_bus':
      if (kIsWeb) {
        await launchUrl(
          Uri.parse(AppConstants.changshaBusUrl),
          mode: LaunchMode.externalApplication,
        );
        break;
      }
      final csBusTitle = context.l10n.funcCsBus;
      final needLocationMsg = context.l10n.needLocationForBus;
      final hasPermission = await LocationHelper.requestPermission();
      if (hasPermission) {
        if (!context.mounted) return;
        navigate(
          '/webview',
          extra: {
            'title': csBusTitle,
            'url': AppConstants.changshaBusUrl,
            'showWebBack': true,
            'showAppBar': true,
            'appBarColor': const Color(0xFFF4F4F4),
          },
        );
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(needLocationMsg),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
      break;
  }
}

void _showLoginDialog(BuildContext context, WidgetRef ref) {
  if (ref.read(authStateProvider).status == AuthStatus.authenticating) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.loggingInWait),
        behavior: SnackBarBehavior.floating,
      ),
    );
    return;
  }
  context.push('/login');
}
