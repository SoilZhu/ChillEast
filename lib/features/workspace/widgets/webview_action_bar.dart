import 'package:flutter/material.dart';

/// Shared pill-shaped capsule container used by WebView navigation/action bars.
class WebViewCapsuleContainer extends StatelessWidget {
  const WebViewCapsuleContainer({
    super.key,
    required this.child,
    required this.backgroundColor,
    required this.borderColor,
    this.width,
    this.shadows,
  });

  final Widget child;
  final Color backgroundColor;
  final Color borderColor;
  final double? width;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      width: width,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 0.5),
        boxShadow: shadows,
      ),
      child: child,
    );
  }
}

/// Top AppBar with mini-program style navigation (back/home) and action
/// (refresh/close) capsules.
class WebViewAppBar extends StatelessWidget implements PreferredSizeWidget {
  const WebViewAppBar({
    super.key,
    required this.backgroundColor,
    required this.shouldShowHomeCapsule,
    required this.showWebBack,
    required this.onBack,
    required this.onHome,
    required this.onReload,
    required this.onClose,
  });

  final Color backgroundColor;
  final bool shouldShowHomeCapsule;
  final bool showWebBack;
  final VoidCallback onBack;
  final VoidCallback onHome;
  final VoidCallback onReload;
  final VoidCallback onClose;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final isDarkBackground = backgroundColor.computeLuminance() < 0.5;
    final iconColor = isDarkBackground ? Colors.white : Colors.black87;
    final dividerColor = isDarkBackground ? Colors.white24 : Colors.black12;
    final capsuleBg = isDarkBackground
        ? Colors.white.withValues(alpha: 0.15)
        : Colors.white;

    Widget? leading;
    if (shouldShowHomeCapsule) {
      leading = Padding(
        padding: const EdgeInsets.only(left: 16),
        child: Center(
          child: WebViewCapsuleContainer(
            backgroundColor: capsuleBg,
            borderColor: dividerColor,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onBack,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Icon(Icons.arrow_back_ios_new_rounded,
                        size: 16, color: iconColor),
                  ),
                ),
                Container(width: 0.5, height: 16, color: dividerColor),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onHome,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Icon(Icons.home_rounded, size: 18, color: iconColor),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } else if (showWebBack) {
      leading = Padding(
        padding: const EdgeInsets.only(left: 16),
        child: Center(
          child: WebViewCapsuleContainer(
            width: 44,
            backgroundColor: capsuleBg,
            borderColor: dividerColor,
            child: IconButton(
              padding: EdgeInsets.zero,
              icon: Icon(Icons.arrow_back_ios_new_rounded,
                  size: 16, color: iconColor),
              onPressed: onBack,
            ),
          ),
        ),
      );
    }

    return AppBar(
      backgroundColor: backgroundColor,
      foregroundColor: iconColor,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      title: const Text(''),
      centerTitle: true,
      leadingWidth: shouldShowHomeCapsule ? 96 : (showWebBack ? 70 : 0),
      leading: leading,
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: WebViewCapsuleContainer(
            backgroundColor: capsuleBg,
            borderColor: dividerColor,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onReload,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child:
                        Icon(Icons.refresh_rounded, size: 18, color: iconColor),
                  ),
                ),
                Container(width: 0.5, height: 16, color: dividerColor),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onClose,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Icon(Icons.close_rounded, size: 18, color: iconColor),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Floating left/right capsules shown when [WebViewDetailScreen.showAppBar] is false.
class WebViewFloatingCapsules extends StatelessWidget {
  const WebViewFloatingCapsules({
    super.key,
    required this.shouldShowHomeCapsule,
    required this.showWebBack,
    required this.onBack,
    required this.onHome,
    required this.onReload,
    required this.onClose,
  });

  final bool shouldShowHomeCapsule;
  final bool showWebBack;
  final VoidCallback onBack;
  final VoidCallback onHome;
  final VoidCallback onReload;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final bgColor = Colors.white.withValues(alpha: 0.9);
    const borderColor = Colors.black12;
    final shadows = [
      BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10),
    ];

    return Stack(
      children: [
        if (shouldShowHomeCapsule)
          Positioned(
            top: 8,
            left: 16,
            child: WebViewCapsuleContainer(
              backgroundColor: bgColor,
              borderColor: borderColor,
              shadows: shadows,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onBack,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 11),
                      child: Icon(Icons.arrow_back_ios_new_rounded,
                          size: 16, color: Colors.black87),
                    ),
                  ),
                  Container(width: 0.5, height: 16, color: Colors.black12),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onHome,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 11),
                      child: Icon(Icons.home_rounded,
                          size: 18, color: Colors.black87),
                    ),
                  ),
                ],
              ),
            ),
          )
        else if (showWebBack)
          Positioned(
            top: 8,
            left: 16,
            child: WebViewCapsuleContainer(
              width: 44,
              backgroundColor: bgColor,
              borderColor: borderColor,
              shadows: shadows,
              child: IconButton(
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    size: 16, color: Colors.black87),
                onPressed: onBack,
              ),
            ),
          ),
        Positioned(
          top: 8,
          right: 16,
          child: WebViewCapsuleContainer(
            backgroundColor: bgColor,
            borderColor: borderColor,
            shadows: shadows,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onReload,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Icon(Icons.refresh_rounded,
                        size: 18, color: Colors.black87),
                  ),
                ),
                Container(width: 0.5, height: 16, color: Colors.black12),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onClose,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Icon(Icons.close_rounded,
                        size: 18, color: Colors.black87),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
