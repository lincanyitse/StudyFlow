import 'package:flutter_riverpod/flutter_riverpod.dart';

/// User-visible sync state.
///
/// Labels follow docs/docs/05-ui-design-guidelines.md. Every state has words,
/// so the interface does not rely on color alone. There is no sync engine yet;
/// [syncStatusProvider] stays on [SyncStatus.localHealthy] until POC-01.
enum SyncStatus {
  localHealthy('本机运行正常', '离线可用，数据保存在此设备'),
  offlineSaved('离线，已保存在本机', '本机已保存，等待设备连接'),
  discovering('正在查找附近设备', '正在查找附近可同步的设备'),
  syncing('正在同步', '正在与附近设备交换变更'),
  synced('已同步', '附近设备上的数据已经一致'),
  needsAttention('同步遇到问题（可查看详情）', '本机修改仍然保留，可以查看具体原因');

  const SyncStatus(this.label, this.detail);

  final String label;
  final String detail;
}

/// The shell reads this provider and does not talk to a sync SDK.
final syncStatusProvider = Provider<SyncStatus>(
  (ref) => SyncStatus.localHealthy,
);
