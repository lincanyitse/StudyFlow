/// What the operating system can do with notifications.
///
/// The values follow docs/docs/09-reminder-strategy.md. Linux has no system
/// schedule queue, and Windows cannot register a repeating notification.
final class PlatformCapabilities {
  const PlatformCapabilities({
    required this.platform,
    required this.canShowNotifications,
    required this.hasSystemScheduleQueue,
    required this.supportsRepeatingNotifications,
    required this.pendingNotificationLimit,
  });

  final String platform;
  final bool canShowNotifications;
  final bool hasSystemScheduleQueue;
  final bool supportsRepeatingNotifications;
  final int? pendingNotificationLimit;

  static const android = PlatformCapabilities(
    platform: 'android',
    canShowNotifications: true,
    hasSystemScheduleQueue: true,
    supportsRepeatingNotifications: true,
    pendingNotificationLimit: null,
  );

  static const ios = PlatformCapabilities(
    platform: 'ios',
    canShowNotifications: true,
    hasSystemScheduleQueue: true,
    supportsRepeatingNotifications: true,
    pendingNotificationLimit: 64,
  );

  static const macos = PlatformCapabilities(
    platform: 'macos',
    canShowNotifications: true,
    hasSystemScheduleQueue: true,
    supportsRepeatingNotifications: true,
    pendingNotificationLimit: null,
  );

  static const windows = PlatformCapabilities(
    platform: 'windows',
    canShowNotifications: true,
    hasSystemScheduleQueue: true,
    supportsRepeatingNotifications: false,
    pendingNotificationLimit: null,
  );

  static const linux = PlatformCapabilities(
    platform: 'linux',
    canShowNotifications: true,
    hasSystemScheduleQueue: false,
    supportsRepeatingNotifications: false,
    pendingNotificationLimit: null,
  );

  static PlatformCapabilities forOperatingSystem(String name) {
    return switch (name) {
      'android' => android,
      'ios' => ios,
      'macos' => macos,
      'windows' => windows,
      _ => linux,
    };
  }
}
