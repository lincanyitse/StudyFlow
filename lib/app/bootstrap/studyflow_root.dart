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
import 'package:studyflow/platform/backup/file_picker_gateways.dart';
import 'package:studyflow/platform/notifications/local_notification_scheduler.dart';
import 'package:studyflow/platform/tray/tray_controller.dart';

class StudyFlowRoot extends StatefulWidget {
  const StudyFlowRoot({
    this.directory,
    this.enableSystemIntegrations = true,
    this.bootstrapper,
    super.key,
  });

  /// Overrides the storage directory in tests.
  final Directory? directory;

  /// Disables native notification/tray adapters in widget tests.
  final bool enableSystemIntegrations;

  /// Overrides storage bootstrap in widget tests.
  final Future<BootstrapResult> Function()? bootstrapper;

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
      final result =
          await (widget.bootstrapper?.call() ??
              bootstrap(directory: widget.directory));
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
      return _ReadyScope(
        ready: result,
        enableSystemIntegrations: widget.enableSystemIntegrations,
      );
    }
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: Center(child: CircularProgressIndicator())),
    );
  }
}

class _ReadyScope extends ConsumerWidget {
  const _ReadyScope({
    required this.ready,
    required this.enableSystemIntegrations,
  });

  final BootstrapReady ready;
  final bool enableSystemIntegrations;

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
        if (enableSystemIntegrations &&
            !kIsWeb &&
            capabilities.hasSystemScheduleQueue)
          reminderSchedulerProvider.overrideWith((ref) {
            final scheduler = LocalNotificationScheduler(
              clock: ref.watch(clockProvider),
              platform: capabilities,
            );
            ref.onDispose(scheduler.dispose);
            return scheduler;
          }),
        backupGatewayProvider.overrideWith(
          (ref) => enableSystemIntegrations
              ? FilePickerBackupGateway(DirectoryBackupGateway(backups))
              : DirectoryBackupGateway(backups),
        ),
        if (enableSystemIntegrations)
          planFileGatewayProvider.overrideWith(
            (ref) => const FilePickerPlanGateway(),
          ),
        backupVaultProvider.overrideWith(
          (ref) => DirectoryBackupVault(backups),
        ),
      ],
      child: enableSystemIntegrations
          ? const _TrayHost(child: StudyFlowApp())
          : const StudyFlowApp(),
    );
  }
}

class _TrayHost extends ConsumerStatefulWidget {
  const _TrayHost({required this.child});

  final Widget child;

  @override
  ConsumerState<_TrayHost> createState() => _TrayHostState();
}

class _TrayHostState extends ConsumerState<_TrayHost> {
  TrayController? _tray;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb && Platform.isWindows) {
      _tray = TrayController(
        repository: ref.read(studyRepositoryProvider),
        clock: ref.read(clockProvider),
        zone: ref.read(zoneIdProvider),
        onReschedule: () => ref.read(reminderCoordinatorProvider).refresh(),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_tray?.start().catchError((Object _) {}));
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
