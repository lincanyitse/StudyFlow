import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/storage_problem_page.dart';
import 'package:studyflow/data/repositories/study_snapshot_codec.dart';

void main() {
  testWidgets('storage problem page keeps files until restart is confirmed', (
    tester,
  ) async {
    var retries = 0;
    var quarantined = false;
    await tester.pumpWidget(
      StorageProblemApp(
        failure: SnapshotDecodeFailure.corrupt,
        onRetry: () => retries += 1,
        exportFiles: () async => 2,
        restoreBackup: () async => SnapshotDecodeFailure.corrupt,
        quarantineFiles: () async => quarantined = true,
      ),
    );

    expect(find.text('本地数据无法打开'), findsOneWidget);
    await tester.tap(find.byKey(const Key('restore-snapshot-backup')));
    await tester.pump();
    expect(find.textContaining('备份文件也无法读取'), findsOneWidget);
    expect(retries, 0);

    await tester.tap(find.byKey(const Key('export-snapshot-copy')));
    await tester.pump();
    expect(find.textContaining('已复制 2 个文件'), findsOneWidget);

    await tester.tap(find.byKey(const Key('restart-empty')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('confirm-restart')));
    await tester.pump();
    expect(quarantined, isTrue);
    expect(retries, 1);
  });

  testWidgets('a newer snapshot uses a different explanation', (tester) async {
    await tester.pumpWidget(
      StorageProblemApp(
        failure: SnapshotDecodeFailure.newerVersion,
        exportFiles: () async => 0,
        restoreBackup: () async => null,
        quarantineFiles: () async {},
        onRetry: () {},
      ),
    );
    expect(find.text('本地数据来自更新版本'), findsOneWidget);
    expect(find.textContaining('没有改动文件'), findsOneWidget);
  });
}
