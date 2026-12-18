import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/shell/app_section.dart';
import 'package:studyflow/app/shell/app_shell.dart';
import 'package:studyflow/features/insights/insights_page.dart';
import 'package:studyflow/features/knowledge/knowledge_page.dart';
import 'package:studyflow/features/plans/plans_page.dart';
import 'package:studyflow/features/review/review_page.dart';
import 'package:studyflow/features/settings/settings_page.dart';
import 'package:studyflow/features/today/today_page.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppSection.today.path,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          for (final section in AppSection.values)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: section.path,
                  builder: (context, state) => _pageFor(section),
                ),
              ],
            ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

Widget _pageFor(AppSection section) {
  return switch (section) {
    AppSection.today => TodayPage(key: section.pageKey),
    AppSection.plans => PlansPage(key: section.pageKey),
    AppSection.review => ReviewPage(key: section.pageKey),
    AppSection.knowledge => KnowledgePage(key: section.pageKey),
    AppSection.insights => InsightsPage(key: section.pageKey),
    AppSection.settings => SettingsPage(key: section.pageKey),
  };
}
