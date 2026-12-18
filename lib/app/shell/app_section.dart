import 'package:material_ui/material_ui.dart';

/// Top-level sections from the information architecture.
///
/// Declaration order is the navigation order. Mobile shows the first four
/// in the bottom bar; statistics and settings live under "更多".
enum AppSection {
  today(
    label: '今日',
    title: '今日',
    icon: Icons.today_outlined,
    showInMobileBar: true,
  ),
  plans(
    label: '计划',
    title: '学习计划',
    icon: Icons.flag_outlined,
    showInMobileBar: true,
  ),
  review(
    label: '复习',
    title: '复习',
    icon: Icons.style_outlined,
    showInMobileBar: true,
  ),
  knowledge(
    label: '知识库',
    title: '知识库',
    icon: Icons.menu_book_outlined,
    showInMobileBar: true,
  ),
  insights(
    label: '统计',
    title: '统计',
    icon: Icons.insights_outlined,
    showInMobileBar: false,
  ),
  settings(
    label: '设置',
    title: '设置',
    icon: Icons.settings_outlined,
    showInMobileBar: false,
  );

  const AppSection({
    required this.label,
    required this.title,
    required this.icon,
    required this.showInMobileBar,
  });

  final String label;
  final String title;
  final IconData icon;
  final bool showInMobileBar;

  String get path => '/$name';
  Key get navKey => Key('nav-$name');
  Key get pageKey => Key('page-$name');

  static const moreNavKey = Key('nav-more');
  static const sidebarKey = Key('sidebar');
  static const syncStatusKey = Key('sync-status');
}
