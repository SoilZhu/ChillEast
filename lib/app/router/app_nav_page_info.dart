/// 页面基本信息
class AppNavPageInfo {
  final String id;
  final String title;
  final String description;
  final bool isTab;
  final int? tabIndex;

  const AppNavPageInfo({
    required this.id,
    required this.title,
    required this.description,
    this.isTab = false,
    this.tabIndex,
  });
}
