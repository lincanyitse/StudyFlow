import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/bootstrap.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/bootstrap/storage_problem_page.dart';
import 'package:studyflow/app/bootstrap/studyflow_app.dart';
import 'package:studyflow/data/repositories/local_settings_store.dart';
import 'package:studyflow/platform/backup/directory_backup.dart';
import 'package:studyflow/platform/notifications/local_notification_scheduler.dart';
import 'package:studyflow/platform/tray/tray_controller.dart';

class StudyFlowRoot extends StatefulWidget {
  const StudyFlowRoot({super.key});

  @override
  State<StudyFlowRoot> createState() => _StudyFlowRootState();
}

class _StudyFlowRootState extends State<StudyFlowRoot> {
  BootstrapResult? _result;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final result = await bootstrap();
      if (!mounted) {
        return;
      }
      setState(() {
        _result = result;
        _error = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error;
        _result = null;
      });
    }
  }

  void _retry() {
    setState(() {
      _result = null;
      _error = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    if (error != null) {
      return MaterialApp(
        home: Scaffold(body: Center(child: Text('启动失败：$error'))),
      );
    }
    final result = _result;
    if (result is BootstrapStorageFailure) {
      return StorageProblemApp.fromRecovery(
        failure: result.failure,
        recovery: result.recovery,
        exports: Directory('${result.directory.path}/exports'),
        onRetry: _retry,
      );
    }
    if (result is BootstrapReady) {
      return _ReadyScope(ready: result);
    }
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: Center(child: CircularProgressIndicator())),
    );
  }
}

class _ReadyScope extends ConsumerWidget {
  const _ReadyScope({required this.ready});

  final BootstrapReady ready;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final backups = Directory('${ready.directory.path}/backups');
    final capabilities = ref.watch(platformCapabilitiesProvider);
    return ProviderScope(
      overrides: [
        studyRepositoryProvider.overrideWith((ref) {
          ref.onDispose(ready.repository.dispose);
          return ready.repository;
        }),
        localSettingsProvider.overrideWith(
          () => LocalSettingsController(
            store: LocalSettingsStore(
              File('${ready.directory.path}/settings.json'),
            ),
            initial: ready.settings,
          ),
        ),
        if (!kIsWeb && capabilities.hasSystemScheduleQueue)
          reminderSchedulerProvider.overrideWith((ref) {
            final scheduler = LocalNotificationScheduler(
              clock: ref.watch(clockProvider),
              platform: capabilities,
            );
            ref.onDispose(scheduler.dispose);
            return scheduler;
          }),
        backupGatewayProvider.overrideWith(
          (ref) => DirectoryBackupGateway(backups),
        ),
        backupVaultProvider.overrideWith(
          (ref) => DirectoryBackupVault(backups),
        ),
      ],
      child: _TrayHost(
        logFile: File('${ready.directory.path}/tray_debug.log'),
        child: const StudyFlowApp(),
      ),
    );
  }
}

class _TrayHost extends ConsumerStatefulWidget {
  const _TrayHost({required this.child, required this.logFile});

  final Widget child;
  final File logFile;

  @override
  ConsumerState<_TrayHost> createState() => _TrayHostState();
}

class _TrayHostState extends ConsumerState<_TrayHost> {
  TrayController? _tray;

  void _log(String message) {
    try {
      widget.logFile.writeAsStringSync(
        '${DateTime.now().toIso8601String()} $message\n',
        mode: FileMode.append,
        flush: true,
      );
    } on Object {
      // Debug logging only.
    }
  }

  @override
  void initState() {
    super.initState();
    if (!kIsWeb && Platform.isWindows) {
      _tray = TrayController(
        repository: ref.read(studyRepositoryProvider),
        clock: ref.read(clockProvider),
        zone: ref.read(zoneIdProvider),
        onReschedule: () => ref.read(reminderCoordinatorProvider).refresh(),
        onLog: _log,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(
          _tray?.start().catchError((Object error) {
            _log('ERROR: $error');
          }),
        );
      });
    }
  }

  @override
  void dispose() {
    unawaited(_tray?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
