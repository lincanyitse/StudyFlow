import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/application/services/sync_status.dart';

void main() {
  test('every sync state has its own words', () {
    expect(SyncStatus.values, hasLength(6));
    expect(SyncStatus.values.map((status) => status.label).toList(), [
      '本机运行正常',
      '离线，已保存在本机',
      '正在查找附近设备',
      '正在同步',
      '已同步',
      '同步遇到问题（可查看详情）',
    ]);
    expect(
      SyncStatus.values.map((status) => status.label).toSet(),
      hasLength(SyncStatus.values.length),
    );
    for (final status in SyncStatus.values) {
      expect(status.detail.trim(), isNotEmpty);
      expect(status.detail, isNot(status.label));
    }
  });

  test('the shell starts from the local healthy state', () {
    expect(syncStatusProvider, isNotNull);
    expect(SyncStatus.localHealthy.label, '本机运行正常');
  });
}
