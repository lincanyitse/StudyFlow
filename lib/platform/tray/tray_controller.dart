import 'dart:async';
import 'dart:io';

import 'package:studyflow/core/time/clock.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/data/projections/task_projection.dart';
import 'package:studyflow/data/repositories/study_repository.dart';
import 'package:studyflow/domain/study_events/study_event.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

/// Owns the Windows notification-area icon and close-to-tray behavior.
/// Only instantiate on Windows in the real app bootstrap.
final class TrayController {
  TrayController({
    required StudyRepository repository,
    required Clock clock,
    required ZoneId zone,
    required Future<void> Function() onReschedule,
  }) : this._(repository, clock, zone, onReschedule);

  TrayController._(
    this._repository,
    this._clock,
    this._zone,
    this._onReschedule,
  );

  final StudyRepository _repository;
  final Clock _clock;
  final ZoneId _zone;
  final Future<void> Function() _onReschedule;

  late final _TrayListener _trayListener;
  late final _CloseToTrayListener _windowListener;
  late final MenuItem _summaryItem;
  late final Menu _menu;
  StreamSubscription<void>? _snapshotSubscription;
  var _quitting = false;
  var _started = false;

  Future<void> start() async {
    if (!Platform.isWindows || _started) {
      return;
    }
    _started = true;
    await windowManager.ensureInitialized();
    _windowListener = _CloseToTrayListener(
      onClose: () {
        if (!_quitting) {
          unawaited(windowManager.hide());
        }
      },
    );
    await windowManager.setPreventClose(true);
    windowManager.addListener(_windowListener);

    _summaryItem = MenuItem(label: '今日待办', disabled: true);
    _menu = Menu(
      items: [
        _summaryItem,
        MenuItem.separator(),
        MenuItem(label: '显示窗口', onClick: (_) => showWindow()),
        MenuItem(label: '重新排程提醒', onClick: (_) => unawaited(_onReschedule())),
        MenuItem.separator(),
        MenuItem(label: '退出 StudyFlow', onClick: (_) => unawaited(exitApp())),
      ],
    );
    _trayListener = _TrayListener(onShow: showWindow);
    trayManager.addListener(_trayListener);
    await trayManager.setIcon('assets/icons/app_icon.ico');
    await trayManager.setToolTip('StudyFlow');
    await trayManager.setContextMenu(_menu);

    _refreshSummary();
    _snapshotSubscription = _repository.watch().listen(
      (_) => _refreshSummary(),
    );
  }

  Future<void> showWindow() async {
    await windowManager.show();
    await windowManager.restore();
    await windowManager.focus();
  }

  Future<void> exitApp() async {
    if (_quitting) {
      return;
    }
    _quitting = true;
    await dispose();
    await windowManager.setPreventClose(false);
    await windowManager.close();
  }

  void _refreshSummary() {
    final snapshot = _repository.read();
    final today = _zone.localDate(_clock.now());
    final eventsByTask = <String, List<StudyEvent>>{};
    var openCount = 0;
    for (final event in snapshot.studyEvents) {
      eventsByTask.putIfAbsent(event.taskId, () => []).add(event);
    }
    for (final task in snapshot.tasks) {
      if (!task.isDeleted &&
          task.plannedDate == today &&
          projectTask(eventsByTask[task.id] ?? const []).progress ==
              TaskProgress.open) {
        openCount += 1;
      }
    }
    final label = openCount == 0 ? '今日无待办任务' : '今日 $openCount 项待办';
    if (_summaryItem.label != label) {
      _summaryItem.label = label;
      unawaited(trayManager.setContextMenu(_menu));
    }
  }

  Future<void> dispose() async {
    if (!_started) {
      return;
    }
    _started = false;
    await _snapshotSubscription?.cancel();
    _snapshotSubscription = null;
    trayManager.removeListener(_trayListener);
    windowManager.removeListener(_windowListener);
    await trayManager.destroy();
  }
}

final class _TrayListener extends TrayListener {
  _TrayListener({required this.onShow});

  final Future<void> Function() onShow;

  @override
  void onTrayIconMouseDown() {
    unawaited(onShow());
  }
}

final class _CloseToTrayListener extends WindowListener {
  _CloseToTrayListener({required this.onClose});

  final void Function() onClose;

  @override
  void onWindowClose() {
    onClose();
  }
}
