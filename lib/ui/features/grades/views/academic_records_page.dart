import 'package:flutter/material.dart';

import '../../../core/academic_controls.dart';
import '../../../core/app_theme.dart';
import '../../../core/sliding_segmented_control.dart';
import '../../exams/view_models/exams_view_model.dart';
import '../../exams/views/exams_page.dart';
import '../view_models/grades_view_model.dart';
import 'grades_page.dart';

enum AcademicSection { exams, grades }

class AcademicRecordsPage extends StatefulWidget {
  const AcademicRecordsPage({
    required this.grades,
    required this.exams,
    required this.section,
    required this.onChanged,
    required this.schoolName,
    required this.onOpenSettings,
    super.key,
  });

  final GradesViewModel grades;
  final ExamsViewModel exams;
  final AcademicSection section;
  final ValueChanged<AcademicSection> onChanged;
  final String schoolName;
  final VoidCallback onOpenSettings;

  @override
  State<AcademicRecordsPage> createState() => _AcademicRecordsPageState();
}

class _AcademicRecordsPageState extends State<AcademicRecordsPage> {
  final _examKey = GlobalKey<ExamsPageState>();
  final _gradeKey = GlobalKey<GradesPageState>();
  bool get _exams => widget.section == AcademicSection.exams;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final wide =
                constraints.maxWidth >= AppLayout.workspaceListMinWidth * scale;
            final horizontal = wide ? AppLayout.workspacePadding : 16.0;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppLayout.workspaceMaxWidth,
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontal,
                    wide ? 16 : 12,
                    horizontal,
                    8,
                  ),
                  child: ListenableBuilder(
                    listenable: Listenable.merge([widget.exams, widget.grades]),
                    builder: (context, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _header(context),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: wide ? 280 : double.infinity,
                          child: _switcher(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        Expanded(
          child: IndexedStack(
            index: widget.section.index,
            children: [
              ExamsPage(
                key: _examKey,
                viewModel: widget.exams,
                active: _exams,
                onOpenSettings: widget.onOpenSettings,
              ),
              GradesPage(
                key: _gradeKey,
                viewModel: widget.grades,
                embedded: true,
                active: !_exams,
                schoolName: widget.schoolName,
                onOpenSettings: widget.onOpenSettings,
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _switcher(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final count = widget.exams.upcomingCount;
    final showCount =
        count > 0 && MediaQuery.textScalerOf(context).scale(14) < 21;
    return SlidingSegmentedControl<AcademicSection>(
      values: AcademicSection.values,
      selected: widget.section,
      onChanged: (next) {
        if (next == widget.section) return;
        FocusManager.instance.primaryFocus?.unfocus();
        widget.onChanged(next);
      },
      itemBuilder: (context, value, selected) {
        final label = value == AcademicSection.exams ? '考试' : '成绩';
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            if (value == AcademicSection.exams && showCount) ...[
              const SizedBox(width: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(
                    alpha: selected ? 0.20 : 0.13,
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 6.5,
                  vertical: 1.5,
                ),
                child: Text(
                  '$count',
                  semanticsLabel: '$count 场待考',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _header(BuildContext context) {
    final exams = widget.exams;
    final grades = widget.grades;
    final account = _exams ? exams.account?.account : grades.account?.account;
    final label = account == null
        ? widget.schoolName
        : '${account.schoolName} · ${account.accountName}';
    final theme = Theme.of(context);

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '考试与成绩',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        AcademicPopoverButton(
          key: ValueKey(_exams ? 'exams-menu-btn' : 'grades-menu-btn'),
          tooltip: _exams ? '考试菜单' : '成绩菜单',
          listenable: _exams ? exams : grades,
          menuBuilder: _exams ? _examMenuItems : _gradeMenuItems,
        ),
      ],
    );
  }

  List<Widget> _examMenuItems(BuildContext context, VoidCallback close) {
    final exams = widget.exams;
    final loading = exams.data.loading;
    final busy = loading || exams.data.refreshing;
    final connected = exams.canRefresh;
    final saved = exams.snapshot != null;
    final hasRecords = exams.snapshot?.records.isNotEmpty ?? false;
    final sortEnabled = !loading && hasRecords;
    return [
      AcademicPopoverItem(
        icon: Icons.sync_rounded,
        label: connected ? '更新考试' : '登录后更新考试',
        trailing: _updatedLabel(exams.snapshot?.fetchedAt, exams.now),
        accent: true,
        onTap: busy
            ? null
            : () {
                close();
                if (!connected) {
                  widget.onOpenSettings();
                } else {
                  _examKey.currentState?.refresh();
                }
              },
      ),
      AcademicPopoverItem(
        icon: Icons.search_rounded,
        label: '搜索考试',
        trailing: '课程 / 考场',
        onTap: sortEnabled
            ? () {
                close();
                _examKey.currentState?.openSearch();
              }
            : null,
      ),
      const AcademicPopoverDivider(),
      const AcademicPopoverSectionLabel('排序方式'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: IgnorePointer(
          ignoring: !sortEnabled,
          child: Opacity(
            opacity: sortEnabled ? 1 : 0.45,
            child: SlidingSegmentedControl<ExamSort>(
              values: const [ExamSort.time, ExamSort.schoolOrder],
              selected: exams.sort,
              onChanged: exams.setSort,
              compact: true,
              outlined: true,
              itemBuilder: (_, sort, _) => Text(
                sort == ExamSort.time ? '按考试时间' : '按学校顺序',
                maxLines: 1,
                softWrap: false,
              ),
            ),
          ),
        ),
      ),
      const AcademicPopoverDivider(),
      AcademicPopoverItem(
        icon: Icons.delete_outline_rounded,
        label: '清除本机考试',
        danger: true,
        onTap: !busy && saved
            ? () {
                close();
                _examKey.currentState?.clearCache();
              }
            : null,
      ),
    ];
  }

  List<Widget> _gradeMenuItems(BuildContext context, VoidCallback close) {
    final grades = widget.grades;
    final loading = grades.data.loading;
    final busy = loading || grades.data.refreshing;
    final connected = grades.canRefresh;
    final saved = grades.snapshot != null;
    final hasAccounts = grades.data.library.accounts.isNotEmpty;
    return [
      AcademicPopoverItem(
        icon: Icons.sync_rounded,
        label: connected ? '更新成绩' : '登录后更新成绩',
        trailing: _updatedLabel(grades.snapshot?.fetchedAt, widget.exams.now),
        accent: true,
        onTap: busy
            ? null
            : () {
                close();
                if (!connected) {
                  widget.onOpenSettings();
                } else {
                  _gradeKey.currentState?.refresh();
                }
              },
      ),
      AcademicPopoverItem(
        icon: Icons.people_outline_rounded,
        label: '本机保存的成绩',
        trailing: '切换账号',
        onTap: !loading && hasAccounts
            ? () {
                close();
                _gradeKey.currentState?.chooseAccount();
              }
            : null,
      ),
      AcademicPopoverItem(
        icon: Icons.info_outline_rounded,
        label: '成绩与统计说明',
        onTap: loading
            ? null
            : () {
                close();
                _gradeKey.currentState?.showInformation();
              },
      ),
      const AcademicPopoverDivider(),
      AcademicPopoverItem(
        icon: Icons.delete_outline_rounded,
        label: '清除本机成绩',
        danger: true,
        onTap: !busy && saved
            ? () {
                close();
                _gradeKey.currentState?.clearCache();
              }
            : null,
      ),
    ];
  }
}

String _updatedLabel(DateTime? fetchedAt, DateTime now) {
  if (fetchedAt == null) return '尚未查询';
  final local = fetchedAt.toLocal();
  final today = now.toLocal();
  String pad(int n) => n.toString().padLeft(2, '0');
  if (local.year == today.year &&
      local.month == today.month &&
      local.day == today.day) {
    return '${pad(local.hour)}:${pad(local.minute)} 更新';
  }
  return '${pad(local.month)}/${pad(local.day)} 更新';
}
