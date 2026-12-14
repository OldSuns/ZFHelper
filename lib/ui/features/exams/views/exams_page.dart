import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zf_core/zf_core.dart';

import '../../../../data/repositories/exam_repository.dart';
import '../../../core/adaptive_sheet.dart';
import '../../../core/app_theme.dart';
import '../view_models/exams_view_model.dart';
import 'exam_details_pane.dart';
import 'exam_record_tile.dart';

class ExamsPage extends StatefulWidget {
  const ExamsPage({
    required this.viewModel,
    required this.onOpenSettings,
    this.active = true,
    super.key,
  });

  final ExamsViewModel viewModel;
  final VoidCallback onOpenSettings;
  final bool active;

  @override
  State<ExamsPage> createState() => ExamsPageState();
}

class ExamsPageState extends State<ExamsPage> {
  ExamsViewModel get model => widget.viewModel;
  final _scroll = ScrollController();
  final _searchFocus = FocusNode();
  late final TextEditingController _search;
  PendingEmptyExamReplacement? _confirming;
  (AccountScope, String)? _selected;
  bool _searchOpen = false;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: model.query);
    _searchOpen = model.query.isNotEmpty;
    model.addListener(_syncSearch);
  }

  @override
  void didUpdateWidget(ExamsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active || oldWidget.viewModel != model) {
      _cancelDialog(oldWidget.viewModel);
      if (!widget.active && model.query.isEmpty && _searchOpen) {
        _searchOpen = false;
      }
    }
    if (oldWidget.viewModel == model) return;
    oldWidget.viewModel.removeListener(_syncSearch);
    model.addListener(_syncSearch);
    _syncSearch();
  }

  void _syncSearch() {
    if (_search.text == model.query) return;
    _search.value = TextEditingValue(
      text: model.query,
      selection: TextSelection.collapsed(offset: model.query.length),
    );
  }

  void openSearch() {
    if (!mounted) return;
    setState(() => _searchOpen = true);
    _top();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _searchOpen) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    _searchFocus.unfocus();
    if (model.query.isNotEmpty) model.setQuery('');
    if (_searchOpen) setState(() => _searchOpen = false);
  }

  void _cancelDialog(ExamsViewModel owner) {
    final pending = _confirming;
    if (pending == null) return;
    _confirming = null;
    scheduleMicrotask(() => owner.cancelEmptyReplacement(pending));
  }

  @override
  void dispose() {
    _cancelDialog(model);
    model.removeListener(_syncSearch);
    _searchFocus.dispose();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _message(String message) {
    if (mounted && widget.active) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<bool> _confirm(String title, String message, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('保留'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  bool _isCurrent(ExamsViewModel owner, AccountScope? scope) =>
      mounted &&
      widget.active &&
      model == owner &&
      model.account?.account.scope == scope;

  Future<void> refresh() async {
    final owner = model;
    final scope = owner.account?.account.scope;
    final status = await owner.refresh();
    final pending = status == ExamRefreshStatus.needsConfirmation
        ? owner.data.pending
        : null;
    if (!_isCurrent(owner, scope)) {
      if (pending != null) owner.cancelEmptyReplacement(pending);
      return;
    }
    if (status == ExamRefreshStatus.updated) _message('考试已更新');
    if (pending == null) return;
    _confirming = pending;
    final confirmed = await _confirm(
      '同步空结果？',
      '学校本次未返回考试安排，是否清空本机已保存的 ${pending.count} 条记录？',
      '清空并同步',
    );
    if (_confirming != pending) return;
    _confirming = null;
    if (!confirmed || !_isCurrent(owner, pending.scope)) {
      owner.cancelEmptyReplacement(pending);
      return;
    }
    final applied = await owner.confirmEmptyReplacement(pending);
    if (!_isCurrent(owner, pending.scope)) return;
    if (applied) {
      _message('考试已更新');
    } else if (owner.data.failure == null) {
      _message('账号或考试数据已变化，请重新查询');
    }
  }

  Future<void> clearCache() async {
    final previous = model.account;
    if (previous == null || previous.snapshot == null) return;
    if (!await _confirm(
          '清除本机考试？',
          '将移除 ${previous.account.schoolName} · ${previous.account.accountName} 的本机考试安排。学校记录不受影响。',
          '清除本机考试',
        ) ||
        !mounted) {
      return;
    }
    if (model.account != previous) return _message('账号或考试数据已变化，请重新确认');
    if (await model.clearCurrentCache()) {
      _closeSearch();
      _message('该账号的本机考试已清除');
    }
  }

  void _top() {
    if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _chooseTerm() async {
    final scope = model.account?.account.scope;
    final selection = await showAdaptiveSheet<({String? key})>(
      context: context,
      builder: (context) => ListView(
        shrinkWrap: true,
        primary: false,
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        children: [
          for (final term in <ExamTermGroup?>[null, ...model.terms])
            ListTile(
              title: Text(term?.label ?? '全部学期'),
              selected: model.selectedTermKey == term?.key,
              trailing: model.selectedTermKey == term?.key
                  ? const Icon(Icons.check_rounded, size: 19)
                  : null,
              onTap: () => Navigator.pop(context, (key: term?.key)),
            ),
        ],
      ),
    );
    if (!mounted || selection == null) return;
    if (model.account?.account.scope != scope) {
      return _message('账号已切换，请重新选择学期');
    }
    if (await model.selectTerm(selection.key)) _top();
  }

  void _open(ExamRecord record, bool split) {
    final scope = model.account!.account.scope;
    if (split) {
      setState(() => _selected = (scope, record.id));
      return;
    }
    final owner = model;
    showAdaptiveSheet<void>(
      context: context,
      maxWidth: 640,
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .85,
        ),
        child: ListenableBuilder(
          listenable: owner,
          builder: (context, _) {
            final current = owner.snapshot?.records
                .where((item) => item.id == record.id)
                .firstOrNull;
            if (current == null || owner.account?.account.scope != scope) {
              return const ListTile(title: Text('考试数据已变化，请重新选择'));
            }
            return ExamDetailsPane(
              record: current,
              fetchedAt: owner.snapshot!.fetchedAt,
              onClose: () => Navigator.pop(context),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) => LayoutBuilder(
      builder: (context, constraints) {
        final scale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
          1.0,
          double.infinity,
        );
        final width = constraints.maxWidth.clamp(
          0.0,
          AppLayout.workspaceMaxWidth,
        );
        final wide = width >= AppLayout.workspaceListMinWidth * scale;
        final horizontal = wide ? AppLayout.workspacePadding : 16.0;
        final split =
            width >= AppLayout.workspaceMinWidth * scale &&
            constraints.maxHeight >= 360 * scale;
        final records = model.visibleRecords;
        final scope = model.account?.account.scope;
        final selected =
            records
                .where((item) => _selected == (scope, item.id))
                .firstOrNull ??
            records.firstOrNull;
        final list = ListView.builder(
          key: PageStorageKey(('exams-list', scope)),
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(
            horizontal,
            4,
            split && selected != null ? 0 : horizontal,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: records.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) return _controls(records.isEmpty, scale);
            final record = records[index - 1];
            return ExamRecordTile(
              key: ValueKey((scope, record.id)),
              record: record,
              now: model.now,
              onTap: () => _open(record, split),
              selected: split && record == selected,
            );
          },
        );
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppLayout.workspaceMaxWidth,
            ),
            child: Row(
              children: [
                Expanded(
                  child: model.canRefresh
                      ? RefreshIndicator(onRefresh: refresh, child: list)
                      : list,
                ),
                if (split && selected != null) ...[
                  const SizedBox(width: AppLayout.paneGap),
                  SizedBox(
                    width: AppLayout.detailPaneWidth * scale,
                    height: double.infinity,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        0,
                        4,
                        AppLayout.workspacePadding,
                        AppLayout.workspacePadding,
                      ),
                      child: Material(
                        color: Theme.of(context).colorScheme.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ExamDetailsPane(
                          key: ValueKey((scope, selected.id)),
                          record: selected,
                          fetchedAt: model.snapshot!.fetchedAt,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _failure(ExamFailure failure) {
    final colors = Theme.of(context).colorScheme;
    return Card.filled(
      color: colors.errorContainer,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      '${failure.message}${model.snapshot == null ? '' : '\n仍显示上次保存的考试。'}',
                      style: TextStyle(color: colors.onErrorContainer),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '关闭考试错误提示',
                  onPressed: model.dismissFailure,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            if (failure.kind == ExamFailureKind.storage)
              TextButton(
                onPressed: model.data.loading ? null : model.retryLocalLoad,
                child: const Text('重新读取本机考试'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _searchBar() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: ValueKey(('exams-search', model.account?.account.scope)),
              controller: _search,
              focusNode: _searchFocus,
              textInputAction: TextInputAction.search,
              onChanged: model.setQuery,
              style: theme.textTheme.bodyMedium?.copyWith(fontSize: 14),
              decoration: InputDecoration(
                hintText: '搜索课程、考场或考试名称',
                hintStyle: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 13.5,
                  color: colors.onSurfaceVariant.withValues(alpha: 0.78),
                ),
                isDense: true,
                filled: true,
                fillColor: colors.surfaceContainer,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 36,
                  minHeight: 36,
                ),
                suffixIcon: model.query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: '清空搜索',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => model.setQuery(''),
                        icon: const Icon(Icons.close_rounded, size: 17),
                      ),
                suffixIconConstraints: const BoxConstraints(
                  minWidth: 34,
                  minHeight: 34,
                ),
                border: border,
                enabledBorder: border,
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: colors.primary, width: 1.5),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: _closeSearch,
            child: const Text('取消'),
          ),
        ],
      ),
    );
  }

  Widget _toolbarRow(double scale) {
    final termButton = _TermPillButton(
      label: model.compactTermLabel,
      tooltip: model.termLabel,
      highlighted: model.selectedTermKey != null,
      onTap: _chooseTerm,
    );
    final filterBar = _ExamFilterBar(
      selected: model.filter,
      onChanged: model.setFilter,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 280 * scale) {
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [termButton, filterBar],
            );
          }
          return Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: termButton,
                ),
              ),
              const SizedBox(width: 10),
              filterBar,
            ],
          );
        },
      ),
    );
  }

  Widget _controls(bool empty, double scale) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final data = model.data;
    final snapshot = model.snapshot;
    final failure = data.failure;
    final showSearch = _searchOpen || model.query.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data.loading || data.refreshing)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: LinearProgressIndicator(
              minHeight: 2,
              semanticsLabel: '正在读取考试',
            ),
          ),
        if (failure != null) _failure(failure),
        if (snapshot != null && snapshot.records.isNotEmpty) ...[
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: showSearch ? _searchBar() : const SizedBox.shrink(),
          ),
          _toolbarRow(scale),
          if (!model.canRefresh)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.cloud_off_outlined,
                    size: 14,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '离线查看本机保存的考试',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
        ] else if (snapshot != null && !model.canRefresh)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Icon(
                  Icons.cloud_off_outlined,
                  size: 14,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(
                  '正在离线查看本机保存的考试',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        if (empty && !data.loading && failure == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
            child: Column(
              children: [
                if (!data.initialized)
                  TextButton(
                    onPressed: model.retryLocalLoad,
                    child: const Text('重新读取本机考试'),
                  )
                else if (snapshot != null) ...[
                  _EmptyIcon(
                    snapshot.records.isEmpty
                        ? Icons.event_available_outlined
                        : Icons.search_off_rounded,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    snapshot.records.isEmpty ? '学校暂无考试安排' : '没有符合条件的考试',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (snapshot.records.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: () {
                        model.setQuery('');
                        model.setFilter(ExamFilter.all);
                        if (model.selectedTermKey != null) {
                          unawaited(model.selectTerm(null));
                        }
                      },
                      child: const Text('查看全部考试'),
                    ),
                  ],
                ] else ...[
                  const _EmptyIcon(Icons.event_note_outlined),
                  const SizedBox(height: 14),
                  Text(
                    '尚未查询考试',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    model.canRefresh
                        ? '主动查询后将保存在本机，随时离线查看。'
                        : '连接教务账号后即可查询并离线查看考试安排。',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: data.refreshing
                        ? null
                        : model.canRefresh
                        ? refresh
                        : widget.onOpenSettings,
                    child: Text(model.canRefresh ? '查询考试' : '登录后查询考试'),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _TermPillButton extends StatelessWidget {
  const _TermPillButton({
    required this.label,
    required this.tooltip,
    required this.highlighted,
    required this.onTap,
  });

  final String label;
  final String tooltip;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: colors.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 34),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(11, 5, 7, 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: highlighted ? colors.primary : colors.onSurface,
                        height: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: highlighted
                        ? colors.primary
                        : colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ExamFilterBar extends StatelessWidget {
  const _ExamFilterBar({required this.selected, required this.onChanged});

  final ExamFilter selected;
  final ValueChanged<ExamFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final scale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
      1.0,
      1.6,
    );
    final thumbColor = Color.alphaBlend(
      Colors.white.withValues(alpha: isDark ? 0.06 : 0.78),
      colors.surface,
    );
    final index = selected.index;

    return SizedBox(
      width: 156 * scale,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainer,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedAlign(
                  alignment: Alignment(index - 1.0, 0),
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: FractionallySizedBox(
                    widthFactor: 1 / 3,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: thumbColor,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: colors.primary.withValues(
                            alpha: isDark ? 0.28 : 0.22,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final filter in ExamFilter.values)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: selected == filter,
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            splashFactory: NoSplash.splashFactory,
                            overlayColor: WidgetStateProperty.resolveWith((
                              states,
                            ) {
                              if (selected == filter) return Colors.transparent;
                              if (states.contains(WidgetState.pressed)) {
                                return colors.onSurface.withValues(alpha: 0.05);
                              }
                              return Colors.transparent;
                            }),
                            onTap: () => onChanged(filter),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 26),
                              child: Center(
                                child: AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeOutCubic,
                                  style:
                                      (theme.textTheme.labelMedium ??
                                              const TextStyle())
                                          .copyWith(
                                            fontSize: 12,
                                            fontWeight: selected == filter
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: selected == filter
                                                ? colors.primary
                                                : colors.onSurfaceVariant,
                                            height: 1.2,
                                          ),
                                  child: Text(
                                    switch (filter) {
                                      ExamFilter.all => '全部',
                                      ExamFilter.upcoming => '待考',
                                      ExamFilter.ended => '已结束',
                                    },
                                    maxLines: 1,
                                    softWrap: false,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyIcon extends StatelessWidget {
  const _EmptyIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Icon(icon, size: 28, color: colors.primary),
      ),
    );
  }
}
