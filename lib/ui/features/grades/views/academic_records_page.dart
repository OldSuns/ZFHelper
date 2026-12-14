import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';
import '../../exams/view_models/exams_view_model.dart';
import '../../exams/views/exams_page.dart';
import '../view_models/grades_view_model.dart';
import 'grades_page.dart';

enum AcademicSection { exams, grades }

enum _Action { accounts, clear }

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
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? AppLayout.workspacePadding : 16,
                    vertical: 8,
                  ),
                  child: ListenableBuilder(
                    listenable: Listenable.merge([widget.exams, widget.grades]),
                    builder: (context, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _header(context, wide),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: wide ? 280 : double.infinity,
                          child: _segments(context),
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

  Widget _segments(BuildContext context) {
    final count = widget.exams.upcomingCount;
    return SegmentedButton<AcademicSection>(
      expandedInsets: EdgeInsets.zero,
      showSelectedIcon: false,
      segments: [
        ButtonSegment(
          value: AcademicSection.exams,
          label: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: [
              const Text('考试'),
              if (count > 0 && MediaQuery.textScalerOf(context).scale(14) < 21)
                Badge(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  textColor: Theme.of(context).colorScheme.onPrimary,
                  label: Text('$count', semanticsLabel: '$count 场待考'),
                ),
            ],
          ),
        ),
        const ButtonSegment(value: AcademicSection.grades, label: Text('成绩')),
      ],
      selected: {widget.section},
      onSelectionChanged: (selected) {
        FocusManager.instance.primaryFocus?.unfocus();
        widget.onChanged(selected.single);
      },
    );
  }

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
    final hasAccounts = _exams
        ? exams.data.library.accounts.isNotEmpty
        : grades.data.library.accounts.isNotEmpty;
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
              Text('考试与成绩', style: theme.textTheme.headlineSmall),
              Tooltip(
                message: account == null
                    ? label
                    : '$label · ${account.loginName}',
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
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
            onPressed: busy ? null : refresh,
            icon: const Icon(Icons.sync_rounded),
          ),
        PopupMenuButton<_Action>(
          tooltip: '$title菜单',
          onSelected: (action) {
            if (_exams) {
              action == _Action.accounts
                  ? _examKey.currentState?.chooseAccount()
                  : _examKey.currentState?.clearCache();
            } else {
              action == _Action.accounts
                  ? _gradeKey.currentState?.chooseAccount()
                  : _gradeKey.currentState?.clearCache();
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: _Action.accounts,
              enabled: !loading && hasAccounts,
              child: Text('本机保存的$title'),
            ),
            PopupMenuItem(
              value: _Action.clear,
              enabled: !busy && saved,
              child: Text('清除本机$title'),
            ),
          ],
        ),
      ],
    );
  }
}
