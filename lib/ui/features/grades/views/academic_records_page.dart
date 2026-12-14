import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';
import '../../exams/view_models/exams_view_model.dart';
import '../../exams/views/exams_page.dart';
import '../view_models/grades_view_model.dart';
import 'grades_page.dart';

enum AcademicSection { exams, grades }

enum _GradeMenuAction { accounts, clear }

enum _ExamMenuAction { search, sortTime, sortSchoolOrder, clear }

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
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppLayout.workspaceMaxWidth,
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    wide ? AppLayout.workspacePadding : 16,
                    wide ? 16 : 12,
                    wide ? AppLayout.workspacePadding : 16,
                    8,
                  ),
                  child: ListenableBuilder(
                    listenable: Listenable.merge([widget.exams, widget.grades]),
                    builder: (context, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _header(context, wide),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: wide ? 280 : double.infinity,
                          child: _AcademicSectionSwitcher(
                            section: widget.section,
                            upcomingCount: widget.exams.upcomingCount,
                            onChanged: (next) {
                              if (next == widget.section) return;
                              FocusManager.instance.primaryFocus?.unfocus();
                              widget.onChanged(next);
                            },
                          ),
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

  Widget _header(BuildContext context, bool wide) {
    final exams = widget.exams;
    final grades = widget.grades;
    final account = _exams ? exams.account?.account : grades.account?.account;
    final label = account == null
        ? widget.schoolName
        : '${account.schoolName} · ${account.accountName}';
    final title = _exams ? '考试' : '成绩';
    final loading = _exams ? exams.data.loading : grades.data.loading;
    final busy =
        loading || (_exams ? exams.data.refreshing : grades.data.refreshing);
    final connected = _exams ? exams.canRefresh : grades.canRefresh;
    final saved = _exams ? exams.snapshot != null : grades.snapshot != null;
    final hasExamRecords = exams.snapshot?.records.isNotEmpty ?? false;
    final hasGradeAccounts = grades.data.library.accounts.isNotEmpty;
    final action = connected ? '更新$title' : '登录后更新$title';
    final theme = Theme.of(context);
    void refresh() {
      if (!connected) return widget.onOpenSettings();
      if (_exams) {
        _examKey.currentState?.refresh();
      } else {
        _gradeKey.currentState?.refresh();
      }
    }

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
              Tooltip(
                message: account == null
                    ? label
                    : '$label · ${account.loginName}',
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (wide)
          FilledButton.tonalIcon(
            onPressed: busy ? null : refresh,
            icon: const Icon(Icons.sync_rounded),
            label: Text(action),
          )
        else
          IconButton(
            tooltip: action,
            visualDensity: VisualDensity.compact,
            onPressed: busy ? null : refresh,
            icon: const Icon(Icons.sync_rounded),
          ),
        if (_exams)
          PopupMenuButton<_ExamMenuAction>(
            tooltip: '考试菜单',
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            onSelected: (choice) {
              switch (choice) {
                case _ExamMenuAction.search:
                  _examKey.currentState?.openSearch();
                case _ExamMenuAction.sortTime:
                  exams.setSort(ExamSort.time);
                case _ExamMenuAction.sortSchoolOrder:
                  exams.setSort(ExamSort.schoolOrder);
                case _ExamMenuAction.clear:
                  _examKey.currentState?.clearCache();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _ExamMenuAction.search,
                enabled: !loading && hasExamRecords,
                child: const Row(
                  children: [
                    Icon(Icons.search_rounded, size: 19),
                    SizedBox(width: 10),
                    Text('搜索考试'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              CheckedPopupMenuItem(
                value: _ExamMenuAction.sortTime,
                enabled: !loading && hasExamRecords,
                checked: exams.sort == ExamSort.time,
                child: const Text('按考试时间排序'),
              ),
              CheckedPopupMenuItem(
                value: _ExamMenuAction.sortSchoolOrder,
                enabled: !loading && hasExamRecords,
                checked: exams.sort == ExamSort.schoolOrder,
                child: const Text('按学校顺序排序'),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: _ExamMenuAction.clear,
                enabled: !busy && saved,
                child: const Text('清除本机考试'),
              ),
            ],
          )
        else
          PopupMenuButton<_GradeMenuAction>(
            tooltip: '成绩菜单',
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            onSelected: (choice) {
              if (choice == _GradeMenuAction.accounts) {
                _gradeKey.currentState?.chooseAccount();
              } else {
                _gradeKey.currentState?.clearCache();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _GradeMenuAction.accounts,
                enabled: !loading && hasGradeAccounts,
                child: const Text('本机保存的成绩'),
              ),
              PopupMenuItem(
                value: _GradeMenuAction.clear,
                enabled: !busy && saved,
                child: const Text('清除本机成绩'),
              ),
            ],
          ),
      ],
    );
  }
}

class _AcademicSectionSwitcher extends StatelessWidget {
  const _AcademicSectionSwitcher({
    required this.section,
    required this.upcomingCount,
    required this.onChanged,
  });

  final AcademicSection section;
  final int upcomingCount;
  final ValueChanged<AcademicSection> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isExams = section == AcademicSection.exams;
    final showCount =
        upcomingCount > 0 && MediaQuery.textScalerOf(context).scale(14) < 21;
    final thumbColor = Color.alphaBlend(
      Colors.white.withValues(alpha: isDark ? 0.05 : 0.75),
      colors.surface,
    );

    Widget tab(AcademicSection value, String label, {bool withCount = false}) {
      final selected = section == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              splashFactory: NoSplash.splashFactory,
              overlayColor: WidgetStateProperty.resolveWith((states) {
                if (selected) return Colors.transparent;
                if (states.contains(WidgetState.pressed)) {
                  return colors.onSurface.withValues(
                    alpha: isDark ? 0.06 : 0.05,
                  );
                }
                if (states.contains(WidgetState.hovered)) {
                  return colors.onSurface.withValues(alpha: 0.03);
                }
                return Colors.transparent;
              }),
              onTap: () => onChanged(value),
              child: Container(
                constraints: const BoxConstraints(minHeight: 38),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        style: (theme.textTheme.labelLarge ?? const TextStyle())
                            .copyWith(
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: selected
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    if (withCount && showCount) ...[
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
                          '$upcomingCount',
                          semanticsLabel: '$upcomingCount 场待考',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.primary,
                            height: 1.15,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedAlign(
                alignment: isExams
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                child: FractionallySizedBox(
                  widthFactor: 0.5,
                  heightFactor: 1,
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: isExams ? 2 : 0,
                      left: isExams ? 0 : 2,
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: thumbColor,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: colors.primary.withValues(
                            alpha: isDark ? 0.30 : 0.24,
                          ),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: colors.shadow.withValues(
                              alpha: isDark ? 0.30 : 0.08,
                            ),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                tab(AcademicSection.exams, '考试', withCount: true),
                const SizedBox(width: 4),
                tab(AcademicSection.grades, '成绩'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
