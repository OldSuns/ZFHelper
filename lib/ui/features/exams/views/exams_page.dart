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
  late final TextEditingController _search;
  PendingEmptyExamReplacement? _confirming;
  (AccountScope, String)? _selected;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: model.query);
    model.addListener(_syncSearch);
  }

  @override
  void didUpdateWidget(ExamsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active || oldWidget.viewModel != model) {
      _cancelDialog(oldWidget.viewModel);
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
    if (await model.clearCurrentCache()) _message('该账号的本机考试已清除');
  }

  Future<void> chooseAccount() async {
    final scope = await showAdaptiveSheet<AccountScope>(
      context: context,
      builder: (context) => ListView(
        shrinkWrap: true,
        primary: false,
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        children: [
          const ListTile(title: Text('本机保存的考试')),
          for (final saved in model.data.library.accounts)
            ListTile(
              title: Text(
                '${saved.account.schoolName} · ${saved.account.accountName}',
              ),
              subtitle: Text(
                '${saved.account.loginName} · ${saved.snapshot == null ? '尚未查询' : '${saved.snapshot!.records.length} 场考试'}',
              ),
              selected: saved.account.scope == model.account?.account.scope,
              onTap: () => Navigator.pop(context, saved.account.scope),
            ),
        ],
      ),
    );
    if (mounted && scope != null && await model.selectAccount(scope)) _top();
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
              onTap: () => Navigator.pop(context, (key: term?.key)),
            ),
        ],
      ),
    );
    if (!mounted || selection == null) return;
    if (model.account?.account.scope != scope) return _message('账号已切换，请重新选择学期');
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
      builder: (context) => ListenableBuilder(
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
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: records.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) return _controls(records.isEmpty);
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
                if (split && selected != null)
                  SizedBox(
                    width: AppLayout.detailPaneWidth * scale,
                    height: double.infinity,
                    child: Card.filled(
                      margin: const EdgeInsets.fromLTRB(0, 8, 24, 24),
                      child: ExamDetailsPane(
                        key: ValueKey((scope, selected.id)),
                        record: selected,
                        fetchedAt: model.snapshot!.fetchedAt,
                      ),
                    ),
                  ),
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

  Widget _controls(bool empty) {
    final data = model.data;
    final snapshot = model.snapshot;
    final failure = data.failure;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data.loading || data.refreshing)
          const LinearProgressIndicator(semanticsLabel: '正在读取考试'),
        if (failure != null) _failure(failure),
        if (snapshot != null && !model.canRefresh) const Text('正在离线查看本机保存的考试'),
        if (snapshot != null && snapshot.records.isNotEmpty) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _chooseTerm,
              icon: const Icon(Icons.keyboard_arrow_down_rounded),
              label: Text(model.termLabel),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: ValueKey(('exams-search', model.account?.account.scope)),
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onChanged: model.setQuery,
                  decoration: InputDecoration(
                    labelText: '搜索考试',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: model.query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: '清空搜索',
                            onPressed: () => model.setQuery(''),
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
              ),
              PopupMenuButton<ExamSort>(
                tooltip: '考试排序',
                initialValue: model.sort,
                onSelected: model.setSort,
                icon: const Icon(Icons.sort_rounded),
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: ExamSort.schoolOrder,
                    child: Text('学校顺序'),
                  ),
                  PopupMenuItem(value: ExamSort.time, child: Text('考试时间')),
                ],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Wrap(
              spacing: 8,
              children: [
                for (final filter in ExamFilter.values)
                  ChoiceChip(
                    label: Text(switch (filter) {
                      ExamFilter.all => '全部',
                      ExamFilter.upcoming => '待考',
                      ExamFilter.ended => '已结束',
                    }),
                    selected: model.filter == filter,
                    onSelected: (_) => model.setFilter(filter),
                  ),
              ],
            ),
          ),
        ],
        if (empty && !data.loading && failure == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                if (!data.initialized)
                  TextButton(
                    onPressed: model.retryLocalLoad,
                    child: const Text('重新读取本机考试'),
                  )
                else if (snapshot != null) ...[
                  Text(snapshot.records.isEmpty ? '学校暂无考试安排' : '没有符合条件的考试'),
                  if (snapshot.records.isNotEmpty)
                    TextButton(
                      onPressed: () {
                        model.setQuery('');
                        model.setFilter(ExamFilter.all);
                      },
                      child: const Text('清空搜索与筛选'),
                    ),
                ] else ...[
                  const Icon(Icons.event_note_outlined, size: 40),
                  const SizedBox(height: 12),
                  const Text('尚未查询考试'),
                  const SizedBox(height: 16),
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
