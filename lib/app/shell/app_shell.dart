import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/shell/app_section.dart';
import 'package:studyflow/app/theme/studyflow_colors.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/app/widgets/sync_status_chip.dart';
import 'package:studyflow/app/widgets/theme_mode_button.dart';
import 'package:studyflow/application/services/reminder_expander.dart';
import 'package:studyflow/application/services/sync_status.dart';

/// Adaptive frame: sidebar at tablet and desktop, bottom bar on a phone.
class AppShell extends ConsumerWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = layoutForWidth(MediaQuery.widthOf(context));
    final section = AppSection.values[navigationShell.currentIndex];
    final sidebar = layout == StudyFlowLayout.mobile
        ? null
        : _Sidebar(layout: layout, current: section, onSelect: _goTo);

    ref.listen<AsyncValue<ReminderOccurrence>>(reminderFiresProvider, (
      _,
      next,
    ) {
      final occurrence = next.asData?.value;
      if (occurrence == null) {
        return;
      }
      final snapshot = ref.read(studyRepositoryProvider).read();
      final task = snapshot.tasks.firstWhereOrNull(
        (item) => item.id == occurrence.taskId,
      );
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            key: const Key('reminder-snackbar'),
            content: Text('提醒：${task?.title ?? '学习计划'}'),
            action: SnackBarAction(
              label: '去完成',
              onPressed: () => navigationShell.goBranch(AppSection.today.index),
            ),
          ),
        );
    });

    return Scaffold(
      body: SafeArea(
        bottom: layout != StudyFlowLayout.mobile,
        child: Row(
          children: [
            ?sidebar,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(
                    section: section,
                    layout: layout,
                    onOpenSettings: () =>
                        navigationShell.goBranch(AppSection.settings.index),
                  ),
                  Expanded(child: navigationShell),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: layout == StudyFlowLayout.mobile
          ? _MobileBar(current: section, onSelect: _goTo)
          : null,
    );
  }

  void _goTo(AppSection section) {
    navigationShell.goBranch(section.index);
  }
}

class _Header extends ConsumerWidget {
  const _Header({
    required this.section,
    required this.layout,
    required this.onOpenSettings,
  });

  final AppSection section;
  final StudyFlowLayout layout;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.studyColors;
    final status = ref.watch(syncStatusProvider);
    final mobile = layout == StudyFlowLayout.mobile;
    if (mobile) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: colors.bg,
          border: Border(bottom: BorderSide(color: colors.border)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: StudyFlowTokens.space16,
          ),
          child: SizedBox(
            height: 56,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    section.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                if (status == SyncStatus.needsAttention)
                  IconButton(
                    key: AppSection.syncStatusKey,
                    tooltip: status.label,
                    onPressed: onOpenSettings,
                    icon: Icon(Icons.error_outline, color: colors.danger),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    final title = Text(
      section.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.headlineMedium,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: StudyFlowTokens.space16,
          vertical: StudyFlowTokens.space12,
        ),
        child: Row(
          children: [
            Expanded(child: title),
            const SizedBox(width: StudyFlowTokens.space12),
            SyncStatusChip(key: AppSection.syncStatusKey, status: status),
            const ThemeModeButton(),
          ],
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.layout,
    required this.current,
    required this.onSelect,
  });

  final StudyFlowLayout layout;
  final AppSection current;
  final ValueChanged<AppSection> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.studyColors;
    final narrow = layout == StudyFlowLayout.tablet;
    final width = narrow
        ? StudyFlowTokens.narrowSidebarWidth
        : StudyFlowTokens.sidebarWidth;
    return Semantics(
      label: '主导航',
      container: true,
      child: DecoratedBox(
        key: AppSection.sidebarKey,
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(right: BorderSide(color: colors.border)),
        ),
        child: SizedBox(
          width: width,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: StudyFlowTokens.space8,
              vertical: StudyFlowTokens.space16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!narrow)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      StudyFlowTokens.space8,
                      0,
                      StudyFlowTokens.space8,
                      StudyFlowTokens.space24,
                    ),
                    child: Text(
                      'StudyFlow',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                for (final section in AppSection.values)
                  _SectionButton(
                    buttonKey: section.navKey,
                    icon: section.icon,
                    label: section.label,
                    selected: section == current,
                    narrow: narrow,
                    onPressed: () => onSelect(section),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MobileBar extends StatelessWidget {
  const _MobileBar({required this.current, required this.onSelect});

  final AppSection current;
  final ValueChanged<AppSection> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.studyColors;
    final primary = AppSection.values.where(
      (section) => section.showInMobileBar,
    );
    final moreSelected = !current.showInMobileBar;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              for (final section in primary)
                Expanded(
                  child: _SectionButton(
                    buttonKey: section.navKey,
                    icon: section.icon,
                    label: section.label,
                    selected: section == current,
                    narrow: true,
                    inBottomBar: true,
                    onPressed: () => onSelect(section),
                  ),
                ),
              Expanded(
                child: _SectionButton(
                  buttonKey: AppSection.moreNavKey,
                  icon: Icons.more_horiz,
                  label: '更多',
                  selected: moreSelected,
                  narrow: true,
                  inBottomBar: true,
                  onPressed: () => _openSheet(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final section in AppSection.values)
                if (!section.showInMobileBar)
                  ListTile(
                    key: section.navKey,
                    leading: Icon(section.icon),
                    title: Text(section.label),
                    selected: section == current,
                    onTap: () {
                      Navigator.of(context).pop();
                      onSelect(section);
                    },
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionButton extends StatelessWidget {
  const _SectionButton({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.selected,
    required this.narrow,
    required this.onPressed,
    this.inBottomBar = false,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final bool selected;
  final bool narrow;
  final bool inBottomBar;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.studyColors;
    final foreground = selected ? colors.textPrimary : colors.textSecondary;
    final labelWidget = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style:
          (inBottomBar
                  ? Theme.of(context).textTheme.bodySmall
                  : Theme.of(context).textTheme.bodyMedium)
              ?.copyWith(
                color: foreground,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
    );
    final iconWidget = Icon(
      icon,
      size: inBottomBar ? 22 : 24,
      color: inBottomBar && selected ? colors.brand : foreground,
    );

    return Semantics(
      selected: selected,
      child: Padding(
        padding: EdgeInsets.only(bottom: narrow ? 0 : StudyFlowTokens.space4),
        child: TextButton(
          key: buttonKey,
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: foreground,
            backgroundColor: selected && !narrow
                ? colors.brandSoft
                : Colors.transparent,
            minimumSize: const Size(0, StudyFlowTokens.buttonHeight),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: inBottomBar
                ? EdgeInsets.zero
                : EdgeInsets.symmetric(
                    horizontal: narrow
                        ? StudyFlowTokens.space4
                        : StudyFlowTokens.space12,
                    vertical: narrow ? 0 : StudyFlowTokens.space8,
                  ),
          ),
          child: narrow
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (inBottomBar)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: selected
                              ? colors.brandSoft
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(
                            StudyFlowTokens.radiusControl,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: StudyFlowTokens.space12,
                            vertical: 2,
                          ),
                          child: iconWidget,
                        ),
                      )
                    else
                      iconWidget,
                    const SizedBox(height: StudyFlowTokens.space4),
                    labelWidget,
                  ],
                )
              : Row(
                  children: [
                    iconWidget,
                    const SizedBox(width: StudyFlowTokens.space12),
                    Expanded(child: labelWidget),
                  ],
                ),
        ),
      ),
    );
  }
}
