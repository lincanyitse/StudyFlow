import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/shell/app_section.dart';
import 'package:studyflow/app/theme/studyflow_colors.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/app/widgets/sync_status_chip.dart';
import 'package:studyflow/app/widgets/theme_mode_button.dart';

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

    return Scaffold(
      body: SafeArea(
        bottom: layout != StudyFlowLayout.mobile,
        child: Row(
          children: [
            ?sidebar,
            Expanded(
              child: Column(
                children: [
                  _Header(section: section, layout: layout),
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
  const _Header({required this.section, required this.layout});

  final AppSection section;
  final StudyFlowLayout layout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.studyColors;
    final status = ref.watch(syncStatusProvider);
    final mobile = layout == StudyFlowLayout.mobile;
    final title = Text(
      section.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleLarge,
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SyncStatusChip(key: AppSection.syncStatusKey, status: status),
        ),
        const ThemeModeButton(),
      ],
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
        child: mobile
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [title, actions],
              )
            : Row(
                children: [
                  Expanded(child: title),
                  const SizedBox(width: StudyFlowTokens.space12),
                  actions,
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
          height: StudyFlowTokens.mobileBarHeight,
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
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final bool selected;
  final bool narrow;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.studyColors;
    final foreground = selected ? colors.textPrimary : colors.textSecondary;
    final labelWidget = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: foreground,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
      ),
    );
    final iconWidget = Icon(icon, color: foreground);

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
            padding: EdgeInsets.symmetric(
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
