import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/app/widgets/confirm_dialog.dart';
import 'package:studyflow/data/repositories/snapshot_store.dart';
import 'package:studyflow/data/repositories/study_snapshot_codec.dart';

/// Shown instead of the study shell when the snapshot cannot be decoded.
class StorageProblemApp extends StatelessWidget {
  const StorageProblemApp({
    required this.failure,
    required this.exportFiles,
    required this.restoreBackup,
    required this.quarantineFiles,
    required this.onRetry,
    super.key,
  });

  final SnapshotDecodeFailure failure;
  final Future<int> Function() exportFiles;
  final Future<SnapshotDecodeFailure?> Function() restoreBackup;
  final Future<void> Function() quarantineFiles;
  final VoidCallback onRetry;

  /// Builds the app straight from a failed bootstrap's recovery handle.
  factory StorageProblemApp.fromRecovery({
    required SnapshotDecodeFailure failure,
    required SnapshotRecovery recovery,
    required Directory exports,
    required VoidCallback onRetry,
    Key? key,
  }) {
    return StorageProblemApp(
      key: key,
      failure: failure,
      exportFiles: () => recovery.copySnapshotFiles(exports),
      restoreBackup: recovery.promoteBackup,
      quarantineFiles: recovery.quarantine,
      onRetry: onRetry,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: _StorageProblemBody(
        failure: failure,
        exportFiles: exportFiles,
        restoreBackup: restoreBackup,
        quarantineFiles: quarantineFiles,
        onRetry: onRetry,
      ),
    );
  }
}

class _StorageProblemBody extends StatefulWidget {
  const _StorageProblemBody({
    required this.failure,
    required this.exportFiles,
    required this.restoreBackup,
    required this.quarantineFiles,
    required this.onRetry,
  });

  final SnapshotDecodeFailure failure;
  final Future<int> Function() exportFiles;
  final Future<SnapshotDecodeFailure?> Function() restoreBackup;
  final Future<void> Function() quarantineFiles;
  final VoidCallback onRetry;

  @override
  State<_StorageProblemBody> createState() => _StorageProblemBodyState();
}

class _StorageProblemBodyState extends State<_StorageProblemBody> {
  String? _notice;

  @override
  Widget build(BuildContext context) {
    final newer = widget.failure == SnapshotDecodeFailure.newerVersion;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(StudyFlowTokens.space24),
          children: [
            Text(
              newer ? '本地数据来自更新版本' : '本地数据无法打开',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: StudyFlowTokens.space12),
            Text(
              newer
                  ? '这些文件来自更新版本的应用。当前版本没有打开它们，也没有改动文件。'
                  : '主文件和备份都读不出来。文件保持原样，没有被覆盖。',
            ),
            if (_notice != null) ...[
              const SizedBox(height: StudyFlowTokens.space12),
              Text(_notice!),
            ],
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('export-snapshot-copy'),
              onPressed: _export,
              child: const Text('导出原文件副本'),
            ),
            FilledButton.tonal(
              key: const Key('restore-snapshot-backup'),
              onPressed: _restore,
              child: const Text('从备份恢复'),
            ),
            TextButton(
              key: const Key('restart-empty'),
              onPressed: _restart,
              child: const Text('重新开始'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _export() async {
    final copied = await widget.exportFiles();
    if (!mounted) {
      return;
    }
    setState(() {
      _notice = copied == 0 ? '没有可导出的文件。' : '已复制 $copied 个文件';
    });
  }

  Future<void> _restore() async {
    final failure = await widget.restoreBackup();
    if (!mounted) {
      return;
    }
    if (failure != null) {
      setState(() => _notice = '备份文件也无法读取，原文件没有改动。');
      return;
    }
    widget.onRetry();
  }

  Future<void> _restart() async {
    final confirmed = await showConfirmDialog(
      context: context,
      title: '重新开始',
      content: '旧文件会改名保留，然后打开一份空的学习数据。',
      confirmLabel: '保留旧文件并重新开始',
      confirmKey: const Key('confirm-restart'),
    );
    if (confirmed != true) {
      return;
    }
    await widget.quarantineFiles();
    widget.onRetry();
  }
}
