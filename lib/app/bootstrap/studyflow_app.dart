import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/router/app_router.dart';
import 'package:studyflow/app/theme/studyflow_theme.dart';
import 'package:studyflow/app/theme/theme_mode_controller.dart';
import 'package:studyflow/features/companion/windows_companion_shell.dart';

class StudyFlowApp extends ConsumerWidget {
  const StudyFlowApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    final companion = ref.watch(companionModeProvider);
    const localizationsDelegates = [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ];
    if (companion) {
      return MaterialApp(
        title: 'StudyFlow',
        debugShowCheckedModeBanner: false,
        theme: StudyFlowTheme.light,
        darkTheme: StudyFlowTheme.dark,
        themeMode: themeMode,
        locale: const Locale('zh', 'CN'),
        supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
        localizationsDelegates: localizationsDelegates,
        home: const WindowsCompanionShell(),
      );
    }
    return MaterialApp.router(
      title: 'StudyFlow',
      debugShowCheckedModeBanner: false,
      theme: StudyFlowTheme.light,
      darkTheme: StudyFlowTheme.dark,
      themeMode: themeMode,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
      localizationsDelegates: localizationsDelegates,
      routerConfig: router,
    );
  }
}
