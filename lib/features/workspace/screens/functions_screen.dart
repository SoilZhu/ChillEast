import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../../core/utils/location_helper.dart';
import '../../../core/widgets/embedded_detail_pane.dart';
import '../providers/workspace_functions_provider.dart';
import '../services/campus_card_service.dart';
import '../services/wanxiao_ble_bridge.dart';

/// 功能页 - 展示各种功能入口
class FunctionsScreen extends ConsumerStatefulWidget {
  const FunctionsScreen({super.key});

  @override
  ConsumerState<FunctionsScreen> createState() => _FunctionsScreenState();
}

class _FunctionsScreenState extends ConsumerState<FunctionsScreen> {
  bool _isPreparingNavigation = false;
  Widget? _embeddedScreen;
  String? _selectedFunctionId;
  Map<String, dynamic>? _selectedExtra;
  bool _isTransitioningToRoute = false;

  @override
  void initState() {
    super.initState();
    // 预热付款码：功能页可见时后台拉一次 openVirtualcard，
    // 命中服务层 55s 缓存，点进付款码页直接秒开；失败静默忽略。
    // 缓存本身会去重，重复进页不会多打请求。
    final svc = ref.read(campusCardServiceProvider);
    Future(() async {
      try {
        await svc.fetchPaymentCode();
      } catch (_) {}
    });
  }

  bool _canSplitScreen() {
    final size = MediaQuery.sizeOf(context);
    final orientation = MediaQuery.orientationOf(context);
    final isTabletOrLandscape = size.width >= 600 ||
        (orientation == Orientation.landscape && size.width >= 500);
    final pageWidth = isTabletOrLandscape ? (size.width - 76.0) : size.width;
    return pageWidth >= 600;
  }

  String _resolveRouteId(String id) =>
      id == 'ele_recharge' ? 'electricity_recharge' : id;

  void _navigateToRoute(
    String routePath, {
    String? id,
    Map<String, dynamic>? extra,
  }) {
    if (_canSplitScreen()) {
      final builder = ref.read(functionEmbeddedBuilderProvider);
      final embedded = builder?.call(
        routePath.startsWith('/') ? routePath.substring(1) : routePath,
        extra,
      );
      if (embedded != null) {
        setState(() {
          _embeddedScreen = embedded;
          _selectedFunctionId = id;
          _selectedExtra = extra;
        });
        return;
      }
    }

    // 仅在根导航器无已压栈子页面时推进，避免双击重复入栈且不依赖 Future 完成解锁。
    if (Navigator.of(context, rootNavigator: true).canPop()) return;
    unawaited(context.push(routePath, extra: extra));
  }

  void _showLoginDialog() {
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

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final isLoggedIn = authState.status == AuthStatus.authenticated;
    final config = ref.watch(workspaceFunctionsConfigProvider);
    const webHiddenIds = <String>{
      'recharge',
      'ehall',
      'xgxt',
      'teaching_eval',
      'gym',
      'campus_card',
      'keychain',
      'physical_test',
      'info_portal',
    };
    final currentAcademicWeek =
        ref.watch(currentAcademicWeekFutureProvider).valueOrNull;
    final visibleItems = config.functionItems
        .where((item) =>
            item.isVisible &&
            (!kIsWeb || !webHiddenIds.contains(item.id)) &&
            (item.id != 'semester_report' ||
                (currentAcademicWeek != null && currentAcademicWeek >= 14)))
        .toList();
    final hiddenGroups = config.hiddenFunctionGroups.toSet();
    final groupOrder = config.functionGroupOrder;
    final allGroups = config.groups;

    final orderedGroups = allGroups.isEmpty
        ? const <WorkspaceFunctionGroup>[]
        : [
            for (final key in groupOrder)
              allGroups.firstWhere(
                (g) => g.titleKey == key,
                orElse: () => allGroups.first,
              ),
            for (final g in allGroups)
              if (!groupOrder.contains(g.titleKey)) g,
          ];

    final visibleGroups = orderedGroups
        .where((group) => !hiddenGroups.contains(group.titleKey))
        .map((group) => (
              titleKey: group.titleKey,
              items: visibleItems
                  .where((item) => group.ids.contains(item.id))
                  .toList(),
            ))
        .where((group) => group.items.isNotEmpty)
        .toList();

    final isLargeScreen = _canSplitScreen();

    if (!isLargeScreen &&
        _embeddedScreen != null &&
        !_isTransitioningToRoute) {
      _isTransitioningToRoute = true;
      final idToOpen = _selectedFunctionId;
      final extraToOpen = _selectedExtra;
      final routeId =
          idToOpen != null ? _resolveRouteId(idToOpen) : null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _embeddedScreen = null;
          _selectedFunctionId = null;
          _selectedExtra = null;
          _isTransitioningToRoute = false;
        });
        if (routeId != null) {
          context.push('/$routeId', extra: extraToOpen);
        }
      });
    }

    final listContent =
        _buildFunctionsList(context, config, visibleGroups, isLoggedIn);

    if (isLargeScreen && _embeddedScreen != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          setState(() {
            _embeddedScreen = null;
            _selectedFunctionId = null;
            _selectedExtra = null;
          });
        },
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 1,
              child: listContent,
            ),
            VerticalDivider(
              width: 1,
              thickness: 0.5,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            Expanded(
              flex: 1,
              child: EmbeddedDetailPane(
                key: ValueKey(
                    _selectedFunctionId ?? _embeddedScreen.runtimeType),
                onClose: () {
                  setState(() {
                    _embeddedScreen = null;
                    _selectedFunctionId = null;
                    _selectedExtra = null;
                  });
                },
                child: _embeddedScreen!,
              ),
            ),
          ],
        ),
      );
    }

    return listContent;
  }

  Widget _buildFunctionsList(
    BuildContext context,
    WorkspaceFunctionsConfig config,
    List<({List<WorkspaceFunctionItem> items, String titleKey})> visibleGroups,
    bool isLoggedIn,
  ) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (int gi = 0; gi < visibleGroups.length; gi++) ...[
              if (gi > 0) const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  config.resolveGroupTitle(context, visibleGroups[gi].titleKey),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white70
                        : Colors.grey[700],
                  ),
                ),
              ),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 240,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  mainAxisExtent: 52,
                ),
                itemCount: visibleGroups[gi].items.length,
                itemBuilder: (context, index) {
                  final item = visibleGroups[gi].items[index];
                  final isSelected = _selectedFunctionId == item.id;
                  return _buildFunctionGridCard(
                    context,
                    title: item.getLocalizedTitle(context),
                    icon: item.icon,
                    svgAsset: item.svgAsset,
                    color: item.color,
                    isSelected: isSelected,
                    onTap: () =>
                        _handleFunctionTap(context, item.id, isLoggedIn),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _handleFunctionTap(
      BuildContext context, String id, bool isLoggedIn) async {
    if (_isPreparingNavigation) return;
    _isPreparingNavigation = true;
    try {
      switch (id) {
      case 'payment_code':
        isLoggedIn
            ? _navigateToRoute('/payment_code', id: id)
            : _showLoginDialog();
        break;
      case 'recharge':
        if (kIsWeb) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Web 端暂不支持校园卡充值')),
          );
          break;
        }
        isLoggedIn
            ? _navigateToRoute('/recharge', id: id)
            : _showLoginDialog();
        break;
      case 'ele_recharge':
        isLoggedIn
            ? _navigateToRoute('/electricity_recharge', id: id)
            : _showLoginDialog();
        break;
      case 'hot_water':
        isLoggedIn
            ? _navigateToRoute('/hot_water', id: id)
            : _showLoginDialog();
        break;
      case 'library':
        isLoggedIn
            ? _navigateToRoute('/library', id: id)
            : _showLoginDialog();
        break;
      case 'empty_classroom':
        isLoggedIn
            ? _navigateToRoute('/empty_classroom', id: id)
            : _showLoginDialog();
        break;
      case 'sunshine':
        isLoggedIn
            ? _navigateToRoute('/sunshine', id: id)
            : _showLoginDialog();
        break;
      case 'questionnaire':
        isLoggedIn
            ? _navigateToRoute('/questionnaire', id: id)
            : _showLoginDialog();
        break;
      case 'leave':
        isLoggedIn
            ? _navigateToRoute('/leave', id: id)
            : _showLoginDialog();
        break;
      case 'repairs':
        isLoggedIn
            ? _navigateToRoute('/repairs', id: id)
            : _showLoginDialog();
        break;
      case 'dormitory':
        isLoggedIn
            ? _navigateToRoute('/dormitory', id: id)
            : _showLoginDialog();
        break;
      case 'semester_report':
        if (!isLoggedIn) {
          _showLoginDialog();
          break;
        }
        final currentWeek = await ref.read(currentAcademicWeekProvider)();
        if (!mounted) return;
        if (currentWeek != null && currentWeek < 14) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.l10n.semesterReportLockedHint(currentWeek)),
              behavior: SnackBarBehavior.floating,
            ),
          );
          break;
        }
        _navigateToRoute('/semester_report', id: id);
        break;
      case 'gym':
        isLoggedIn
            ? _navigateToRoute(
                '/webview',
                id: id,
                extra: {
                  'title': context.l10n.funcGym,
                  'url': AppConstants.gymReservationUrl,
                  'showWebBack': true,
                },
              )
            : _showLoginDialog();
        break;
      case 'physical_test':
        isLoggedIn
            ? _navigateToRoute(
                '/webview',
                id: id,
                extra: {
                  'title': context.l10n.funcPhysicalTest,
                  'url': AppConstants.physicalTestReservationUrl,
                  'showWebBack': true,
                },
              )
            : _showLoginDialog();
        break;
      case 'ehall':
        isLoggedIn
            ? _navigateToRoute('/ehall', id: id)
            : _showLoginDialog();
        break;
      case 'info_portal':
        isLoggedIn
            ? _navigateToRoute(
                '/webview',
                id: id,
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
              )
            : _showLoginDialog();
        break;
      case 'borrowing_records':
        isLoggedIn
            ? _navigateToRoute('/borrowing_records', id: id)
            : _showLoginDialog();
        break;
      case 'xgxt':
        isLoggedIn
            ? _navigateToRoute(
                '/webview',
                id: id,
                extra: {
                  'title': context.l10n.funcXgxt,
                  'url': AppConstants.xgxtWapUrl,
                  'showAppBar': false,
                  'showWebBack': false,
                  'appBarColor': const Color(0xFF3C8DBC),
                },
              )
            : _showLoginDialog();
        break;
      case 'teaching_eval':
        isLoggedIn
            ? _navigateToRoute(
                '/webview',
                id: id,
                extra: {
                  'title': context.l10n.funcEvaluation,
                  'url': AppConstants.teachingEvalUrl,
                  'showAppBar': false,
                  'showWebBack': false,
                  'appBarColor': Colors.white,
                },
              )
            : _showLoginDialog();
        break;
      case 'score':
        isLoggedIn
            ? _navigateToRoute('/score', id: id)
            : _showLoginDialog();
        break;
      case 'exam':
        _navigateToRoute('/exam', id: id);
        break;
      case 'jwxt':
        isLoggedIn
            ? _navigateToRoute('/jwxt', id: id)
            : _showLoginDialog();
        break;
      case 'email_apply':
        isLoggedIn
            ? _navigateToRoute('/email_apply', id: id)
            : _showLoginDialog();
        break;
      case 'deepseek':
        isLoggedIn
            ? _navigateToRoute('/deepseek', id: id)
            : _showLoginDialog();
        break;
      case 'vpn':
        _navigateToRoute('/vpn', id: id);
        break;
      case 'campus_card':
        if (isLoggedIn) {
          final campusCardTitle = context.l10n.funcCampusCard;
          await [Permission.camera, Permission.photos, Permission.storage]
              .request();
          final service = ref.read(campusCardServiceProvider);
          final url = service.getCampusCardHomeUrl();

          if (!mounted) return;
          _navigateToRoute(
            '/webview',
            id: id,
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
          _showLoginDialog();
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
          final service = ref.read(campusCardServiceProvider);
          if (service.openid == null || service.openid!.isEmpty) {
            await service.ensureCardPayAuthenticated();
          }
          final url = await service.resolveKeychainEntryUrl();
          if (!mounted) return;
          if (url == null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(context.l10n.loadTimeoutCampusNetworkSlow),
                behavior: SnackBarBehavior.floating,
              ),
            );
            break;
          }
          _navigateToRoute(
            '/webview',
            id: id,
            extra: {
              'title': keychainTitle,
              'url': url,
              'userAgent': WanxiaoBleBridge.platformUserAgent,
              'showWebBack': true,
              'showAppBar': true,
              'enableWanxiaoBleBridge': true,
            },
          );
        } else {
          _showLoginDialog();
        }
        break;
      case 'bus':
        if (kIsWeb) {
          await launchUrl(
            Uri.parse(AppConstants.schoolBusUrl),
            mode: LaunchMode.externalApplication,
          );
          break;
        }
        _navigateToRoute('/bus', id: id);
        break;
      case 'campus_bus_route':
        _navigateToRoute('/campus_bus_route', id: id);
        break;
      case 'campus_notice':
        _navigateToRoute('/campus_notice', id: id);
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
        if (!mounted) return;
        if (hasPermission) {
          _navigateToRoute(
            '/webview',
            id: id,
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
    } finally {
      _isPreparingNavigation = false;
    }
  }

  /// 构建网格样式的功能项（与首页快捷功能同款）
  Widget _buildFunctionGridCard(
    BuildContext context, {
    required String title,
    required IconData icon,
    String? svgAsset,
    required Color color,
    bool isSelected = false,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const activeColor = Color(0xFF09C489);

    return Container(
      decoration: BoxDecoration(
        color: isSelected
            ? (isDark
                ? activeColor.withValues(alpha: 0.15)
                : activeColor.withValues(alpha: 0.08))
            : (isDark ? const Color(0xFF1E1E1E) : Colors.white),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isSelected
              ? activeColor
              : (isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : const Color(0xFFE0E0E0)),
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                if (svgAsset != null)
                  SvgPicture.asset(
                    svgAsset,
                    width: 18,
                    height: 18,
                    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                  )
                else
                  Icon(icon, color: color, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w400,
                      color: isSelected
                          ? activeColor
                          : (isDark ? Colors.white : Colors.black87),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
