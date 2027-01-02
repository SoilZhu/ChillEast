import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ai/ai_provider.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/state/widget_action_provider.dart';
import '../../../core/utils/l10n_extension.dart';
import '../controllers/main_lifecycle_coordinator.dart';
import '../providers/home_hooks.dart';
import '../widgets/ai_assistant_overlay.dart';
import '../widgets/main_navigation_chrome.dart';
import '../widgets/md2_top_indicator.dart';
import 'home_screen.dart';

export '../widgets/md2_top_indicator.dart';

class MainScaffold extends ConsumerStatefulWidget {
  const MainScaffold({super.key, this.navigationShell});

  final StatefulNavigationShell? navigationShell;

  @override
  ConsumerState<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends ConsumerState<MainScaffold>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const double _minScrollOffsetBeforeHide = 120.0;
  static const double _hideChromeScrollThreshold = 80.0;
  static const double _showChromeScrollThreshold = 32.0;
  static const double _minScrollableExtentForChromeCollapse = 160.0;
  static const double _alwaysShowNearTopOffset = 40.0;

  late TabController _tabController;
  late AnimationController _aiAnimController;
  late AnimationController _chromeAnimController;
  late Animation<double> _chromeAnimation;
  late final MainLifecycleCoordinator _coordinator;

  bool _isAiMode = false;
  bool _chromeVisible = true;
  bool _isUserScrolling = false;
  double _scrollDeltaAccumulator = 0.0;
  String? _hitokoto;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _tabController = TabController(
      length: 5,
      vsync: this,
      initialIndex: widget.navigationShell?.currentIndex ?? 0,
    );
    // 无条件重绘：点击帧 controller 就同步翻 index 并 notify，
    // 顶栏要和这一帧一起重绘，一言动画才能与页面动画严格并行。
    // （作业页同款写法，见 homework_screen.dart）
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });

    _aiAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 220),
    );

    _chromeAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 200),
      value: 1.0,
    );
    _chromeAnimation = CurvedAnimation(
      parent: _chromeAnimController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    _coordinator = MainLifecycleCoordinator(
      ref: ref,
      getContext: () => context,
      isMounted: () => mounted,
      onSwitchTab: switchToTab,
      onHitokotoChanged: (hitokoto) {
        if (mounted) {
          setState(() {
            _hitokoto = hitokoto;
          });
        }
      },
    )..init();
  }

  @override
  void didUpdateWidget(covariant MainScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    final shellIndex = widget.navigationShell?.currentIndex;
    if (shellIndex != null && _tabController.index != shellIndex) {
      _tabController.animateTo(shellIndex);
      _setChromeVisible(true);
    }
  }

  void _setChromeVisible(bool visible) {
    _scrollDeltaAccumulator = 0.0;
    if (_chromeVisible == visible) return;
    _chromeVisible = visible;
    if (visible) {
      _chromeAnimController.forward();
    } else {
      _chromeAnimController.reverse();
    }
  }

  bool _handleContentScrollNotification(
    ScrollNotification notification, {
    required bool isTabletOrLandscape,
  }) {
    if (isTabletOrLandscape || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null) {
        _isUserScrolling = true;
      }
      return false;
    }
    if (notification is UserScrollNotification) {
      if (notification.direction.index != 0) {
        _isUserScrolling = true;
      }
      return false;
    }
    if (notification is ScrollEndNotification) {
      _isUserScrolling = false;
      _scrollDeltaAccumulator = 0.0;
      return false;
    }
    if (notification is! ScrollUpdateNotification) {
      return false;
    }

    if (notification.dragDetails != null) {
      _isUserScrolling = true;
    }

    final metrics = notification.metrics;
    if (metrics.pixels <= _alwaysShowNearTopOffset) {
      _setChromeVisible(true);
      return false;
    }
    if (!_isUserScrolling) {
      return false;
    }
    if (metrics.maxScrollExtent < _minScrollableExtentForChromeCollapse ||
        metrics.pixels > metrics.maxScrollExtent) {
      return false;
    }

    final delta = notification.scrollDelta ?? 0.0;
    if (delta == 0.0) return false;

    if ((delta > 0 && _scrollDeltaAccumulator < 0) ||
        (delta < 0 && _scrollDeltaAccumulator > 0)) {
      _scrollDeltaAccumulator = 0.0;
    }
    _scrollDeltaAccumulator += delta;

    if (_scrollDeltaAccumulator >= _hideChromeScrollThreshold &&
        metrics.pixels >= _minScrollOffsetBeforeHide) {
      _setChromeVisible(false);
    } else if (_scrollDeltaAccumulator <= -_showChromeScrollThreshold) {
      _setChromeVisible(true);
    }
    return false;
  }

  void _enterAiMode() {
    ref.read(aiOverlayOpenProvider.notifier).setOpen(true);
  }

  void _exitAiMode() {
    ref.read(aiOverlayOpenProvider.notifier).setOpen(false);
  }

  void _handleAiOverlayChange(bool isOpen) {
    if (isOpen) {
      setState(() {
        _isAiMode = true;
      });
      _aiAnimController.forward();
    } else if (_isAiMode) {
      FocusManager.instance.primaryFocus?.unfocus();
      _aiAnimController.reverse().then((_) {
        if (mounted && !ref.read(aiOverlayOpenProvider)) {
          setState(() {
            _isAiMode = false;
          });
          ref.read(aiAssistantProvider.notifier).clearSession();
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _coordinator.handleAppLifecycleState(state);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _coordinator.dispose();
    _tabController.dispose();
    _aiAnimController.dispose();
    _chromeAnimController.dispose();
    super.dispose();
  }

  // 提供切换 Tab 的方法
  void switchToTab(int index) {
    final authState = ref.read(authStateProvider);

    // 如果正在登录中，拦截通知页的访问 (index 3)
    if (authState.status == AuthStatus.authenticating && index == 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.loggingInPleaseWait),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (widget.navigationShell != null) {
      widget.navigationShell!.goBranch(
        index,
        initialLocation: index == widget.navigationShell!.currentIndex,
      );
    }
    if (_tabController.index != index) {
      _tabController.animateTo(index);
    }
    _setChromeVisible(true);
  }

  // 根据登录状态动态生成页面列表
  List<Widget> _getPages(AuthStatus status) {
    final extraTabs = ref.read(homeTabWidgetsProvider);
    return [
      HomeScreen(onNavigateToTab: switchToTab),
      if (extraTabs != null && extraTabs.length == 4)
        ...extraTabs
      else ...[
        const SizedBox.shrink(),
        const SizedBox.shrink(),
        const SizedBox.shrink(),
        const SizedBox.shrink(),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final currentIndex = widget.navigationShell?.currentIndex ?? _tabController.index;

    ref.listen<bool>(aiOverlayOpenProvider, (previous, next) {
      _handleAiOverlayChange(next);
    });

    // 桌面小组件点击动作（原生侧透出一次，消费后清空）
    ref.listen<String?>(widgetActionProvider, (previous, next) {
      if (next != null && next.isNotEmpty) {
        _coordinator.handleWidgetAction(next);
      }
    });

    // 登录成功接力：小组件点的是需登录功能且当时未登录时，
    // 动作会保留到这里，登录一完成立刻跳转进去
    ref.listen<AuthState>(authStateProvider, (previous, next) {
      if (previous?.status != AuthStatus.authenticated &&
          next.status == AuthStatus.authenticated) {
        final pending = ref.read(widgetActionProvider);
        if (pending != null && pending.isNotEmpty && mounted) {
          _coordinator.handleWidgetAction(pending);
        }
      }
    });

    // 登录后同步推荐：以顶层弹窗盖在主页之上，同一会话只推一次
    ref.listen<bool>(homeCloudSyncPromptPendingProvider, (previous, next) {
      if (next == true) {
        _coordinator.pushCloudSyncPrompt();
      } else {
        _coordinator.resetPromptPushed();
      }
    });
    if (ref.watch(homeCloudSyncPromptPendingProvider) &&
        !_coordinator.isPromptPushed) {
      _coordinator.pushCloudSyncPrompt();
    }

    return PopScope(
      canPop: !_isAiMode,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_isAiMode) {
          _exitAiMode();
        }
      },
      child: Stack(
        children: [
          Builder(
            builder: (context) {
              final isDark = Theme.of(context).brightness == Brightness.dark;
              final size = MediaQuery.sizeOf(context);
              final orientation = MediaQuery.orientationOf(context);
              final isTabletOrLandscape = size.width >= 600 ||
                  (orientation == Orientation.landscape && size.width >= 500);

              final topPadding = MediaQuery.paddingOf(context).top;
              return Scaffold(
                resizeToAvoidBottomInset: false,
                drawer: _buildDrawer(context),
                body: Row(
                  children: [
                    if (isTabletOrLandscape)
                      MainLeftRail(
                        selectedIndex: currentIndex,
                        authState: authState,
                        isDark: isDark,
                        onSelectTab: switchToTab,
                        onEnterAiMode: _enterAiMode,
                      ),
                    Expanded(
                      child: Column(
                        children: [
                          if (isTabletOrLandscape)
                            SizedBox(height: topPadding > 0 ? topPadding : 4.0)
                          else ...[
                            if (topPadding > 0)
                              ColoredBox(
                                color:
                                    Theme.of(context).scaffoldBackgroundColor,
                                child: SizedBox(
                                  width: double.infinity,
                                  height: topPadding,
                                ),
                              ),
                            SizeTransition(
                              axisAlignment: 1.0,
                              sizeFactor: _chromeAnimation,
                              child: MediaQuery.removePadding(
                                context: context,
                                removeTop: true,
                                child: ColoredBox(
                                  color:
                                      Theme.of(context).scaffoldBackgroundColor,
                                  child: MainGlobalTopBar(
                                    authState: authState,
                                    isHomeTab: currentIndex == 0,
                                    hitokoto: _hitokoto,
                                    onEnterAiMode: _enterAiMode,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          Expanded(
                            child: MediaQuery.removePadding(
                              context: context,
                              removeTop: true,
                              child: NotificationListener<ScrollNotification>(
                                onNotification: (notification) =>
                                    _handleContentScrollNotification(
                                  notification,
                                  isTabletOrLandscape: isTabletOrLandscape,
                                ),
                                child: Container(
                                  color:
                                      Theme.of(context).scaffoldBackgroundColor,
                                  child: widget.navigationShell ??
                                      AnimatedBuilder(
                                        animation: _tabController,
                                        builder: (context, _) {
                                          return AnimatedSwitcher(
                                            duration: const Duration(
                                                milliseconds: 300),
                                            layoutBuilder: (currentChild,
                                                previousChildren) {
                                              return Stack(
                                                fit: StackFit.expand,
                                                alignment: Alignment.topCenter,
                                                children: [
                                                  ...previousChildren,
                                                  if (currentChild != null)
                                                    currentChild,
                                                ],
                                              );
                                            },
                                            transitionBuilder: (Widget child,
                                                Animation<double> animation) {
                                              return FadeTransition(
                                                opacity: animation,
                                                child: SlideTransition(
                                                  position: Tween<Offset>(
                                                    begin: const Offset(
                                                        0.0, 0.05), // 从下方稍微偏移
                                                    end: Offset.zero,
                                                  ).animate(CurvedAnimation(
                                                    parent: animation,
                                                    curve: Curves.easeOutCubic,
                                                  )),
                                                  child: child,
                                                ),
                                              );
                                            },
                                            child: KeyedSubtree(
                                              key: ValueKey<int>(
                                                  _tabController.index),
                                              child: _getPages(
                                                      authState.status)[
                                                  _tabController.index],
                                            ),
                                          );
                                        },
                                      ),
                                ),
                              ),
                            ),
                          ),
                          if (!isTabletOrLandscape)
                            SizeTransition(
                              axisAlignment: -1.0,
                              sizeFactor: _chromeAnimation,
                              child: _buildBottomNavBar(context, authState),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          // AI 模式下：全屏统一暗色背景遮罩 + 底部悬浮卡片与输入底栏
          if (_isAiMode)
            AiAssistantOverlay(
              animation: _aiAnimController,
              onExit: _exitAiMode,
            ),
        ],
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      child: Column(
        children: [
          UserAccountsDrawerHeader(
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withValues(alpha: 0.8),
            ),
            accountName: Text(context.l10n.appTitle),
            accountEmail: const Text('v1.0.0'),
            currentAccountPicture: CircleAvatar(
              backgroundColor: Theme.of(context).cardColor,
              child: Icon(Icons.school, color: Theme.of(context).primaryColor),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.settings),
            title: Text(context.l10n.settings),
            onTap: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavBar(BuildContext context, AuthState authState) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Theme.of(context).bottomNavigationBarTheme.backgroundColor,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Container(
          height: 60,
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : const Color(0x0D000000),
                width: 0.5,
              ),
            ),
          ),
          child: TabBar(
            controller: _tabController,
            indicator: const MD2TopIndicator(
              color: Color(0xFF09C489),
              indicatorHeight: 3,
              radius: 3,
            ),
            indicatorSize: TabBarIndicatorSize.label,
            // 这里不再需要 hacky 的 padding，因为自定义指示器就在顶部绘制
            indicatorPadding: EdgeInsets.zero,
            labelColor: const Color(0xFF09C489),
            unselectedLabelColor: isDark ? Colors.white54 : Colors.grey,
            labelPadding: EdgeInsets.zero,
            labelStyle:
                const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
            unselectedLabelStyle: const TextStyle(fontSize: 10),
            onTap: (index) {
              // 如果正在登录中，拦截通知页的访问 (index 3)
              if (authState.status == AuthStatus.authenticating && index == 3) {
                _tabController.index = _tabController.previousIndex;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(context.l10n.loggingInWait),
                    duration: const Duration(seconds: 2),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
                return;
              }
              if (widget.navigationShell != null) {
                widget.navigationShell!.goBranch(
                  index,
                  initialLocation: index == widget.navigationShell!.currentIndex,
                );
              }
            },
            tabs: [
              Tab(
                icon: const Icon(Icons.home_outlined),
                text: context.l10n.tabHome,
                iconMargin: const EdgeInsets.only(bottom: 4),
              ),
              Tab(
                icon: const Icon(Icons.calendar_month_outlined),
                text: context.l10n.tabTimetable,
                iconMargin: const EdgeInsets.only(bottom: 4),
              ),
              Tab(
                icon: const Icon(Icons.assignment_outlined),
                text: context.l10n.tabHomework,
                iconMargin: const EdgeInsets.only(bottom: 4),
              ),
              Tab(
                icon: const Icon(Icons.inbox_outlined),
                text: context.l10n.tabNotice,
                iconMargin: const EdgeInsets.only(bottom: 4),
              ),
              Tab(
                icon: const Icon(Icons.dashboard_outlined),
                text: context.l10n.tabFunctions,
                iconMargin: const EdgeInsets.only(bottom: 4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
