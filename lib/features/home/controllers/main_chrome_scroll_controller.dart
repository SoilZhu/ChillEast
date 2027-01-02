import 'package:flutter/material.dart';

/// Tracks vertical user scroll gestures on narrow screens and drives the
/// collapse/expand animation for the global top and bottom navigation chrome.
class MainChromeScrollController {
  MainChromeScrollController({required TickerProvider vsync})
      : _controller = AnimationController(
          vsync: vsync,
          duration: const Duration(milliseconds: 220),
          reverseDuration: const Duration(milliseconds: 200),
          value: 1.0,
        ) {
    animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
  }

  static const double _minScrollOffsetBeforeHide = 120.0;
  static const double _hideChromeScrollThreshold = 80.0;
  static const double _showChromeScrollThreshold = 32.0;
  static const double _minScrollableExtentForChromeCollapse = 160.0;
  static const double _alwaysShowNearTopOffset = 40.0;

  final AnimationController _controller;
  late final Animation<double> animation;

  bool _visible = true;
  bool _isUserScrolling = false;
  double _scrollDeltaAccumulator = 0.0;

  void setVisible(bool visible) {
    _scrollDeltaAccumulator = 0.0;
    if (_visible == visible) return;
    _visible = visible;
    if (visible) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  bool handleScrollNotification(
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
      setVisible(true);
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
      setVisible(false);
    } else if (_scrollDeltaAccumulator <= -_showChromeScrollThreshold) {
      setVisible(true);
    }
    return false;
  }

  void dispose() {
    _controller.dispose();
  }
}
