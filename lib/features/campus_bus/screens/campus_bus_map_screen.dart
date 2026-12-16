import 'package:flutter/material.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../../core/widgets/simple_webview_screen.dart';

class CampusBusMapScreen extends StatelessWidget {
  const CampusBusMapScreen({super.key});

  static const String mapUrl =
      'https://eastchill-apk.soilzhu.su/pic/campus-bus-map.png';

  @override
  Widget build(BuildContext context) {
    return SimpleWebViewScreen(
      title: context.l10n.funcCampusBusRoute,
      url: mapUrl,
      isImage: true,
    );
  }
}
