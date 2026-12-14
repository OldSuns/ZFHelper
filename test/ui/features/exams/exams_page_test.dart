import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zf_core/zf_core.dart';
import 'package:zfhelper/data/repositories/exam_repository.dart';
import 'package:zfhelper/data/storage/exam_store.dart';
import 'package:zfhelper/ui/core/app_theme.dart';
import 'package:zfhelper/ui/features/exams/view_models/exams_view_model.dart';
import 'package:zfhelper/ui/features/exams/views/exams_page.dart';
import 'package:zfhelper/ui/features/grades/view_models/grades_view_model.dart';
import 'package:zfhelper/ui/features/grades/views/academic_records_page.dart';

import '../../../support/exam_fixtures.dart';
import '../../../support/grade_fakes.dart';

void main() {
  testWidgets(
    'academic tabs preserve search and exam controls follow the clock',
    (t) async {
      final h = await _Page.create(t);
      expect(find.text('考试与成绩'), findsOneWidget);
      expect(find.text('示例大学 · 学生'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      await t.enterText(find.byType(TextField), '数学');
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text('成绩'));
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text('考试'));
      await t.pump(const Duration(milliseconds: 500));
      expect(h.exams.query, '数学');
      expect(find.text('待定'), findsNothing);
      h.exams.setQuery('');
      h.exams.setSort(ExamSort.time);
      expect(h.exams.visibleRecords.map((e) => e.name), ['美术', '数学', '音乐']);
      h.exams.setFilter(ExamFilter.upcoming);
      await t.pump(const Duration(milliseconds: 500));
      h.now = DateTime(2026, 6, 2, 10);
      _Page.activeNow = h.now;
      h.exams.refreshClock();
      await t.pump(const Duration(milliseconds: 500));
      expect(h.exams.upcomingCount, 1);
      expect(find.text('进行中'), findsOneWidget);
      await t.tap(find.text('数学'));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('携带文具'), findsOneWidget);
      await t.tap(find.byTooltip('关闭考试详情'));
      await t.pump(const Duration(milliseconds: 500));
      expect(h.exams.visibleRecords.map((e) => e.name), ['数学']);
      await h.dispose();
    },
  );

  testWidgets(
    'empty confirmation, cancellation and failed refresh preserve cache',
    (t) async {
      final h = await _Page.create(t, empty: true);
      for (final action in ['保留', '清空并同步']) {
        await h.refresh();
        expect(find.textContaining('3 条记录'), findsOneWidget);
        await t.tap(find.text(action));
        await t.pump(const Duration(milliseconds: 500));
        await t.runAsync(() => Future<void>.delayed(Duration.zero));
        await t.pump(const Duration(milliseconds: 500));
        expect(h.exams.snapshot!.records.isEmpty, action == '清空并同步');
      }
      expect(find.text('学校暂无考试安排'), findsOneWidget);
      await h.dispose();

      final failed = await _Page.create(t);
      failed.source.next = () async => throw const ExamParseException(
        ExamParseCode.incompleteResponse,
        '分页失败',
      );
      await t.runAsync(failed.exams.refresh);
      await t.pump(const Duration(milliseconds: 500));
      expect(failed.exams.snapshot, same(failed.saved));
      expect(find.textContaining('分页失败'), findsOneWidget);
      await failed.dispose();
    },
  );
}

final class _Page {
  _Page(
    this.t,
    this.store,
    this.source,
    this.repository,
    this.exams,
    this.grades,
  );
  final WidgetTester t;
  final MemoryExamStore store;
  final ExamInput source;
  final ExamRepository repository;
  final ExamsViewModel exams;
  final GradesViewModel grades;
  DateTime now = DateTime(2026, 6, 1);
  AcademicSection section = AcademicSection.exams;
  ExamSnapshot get saved => store.library.accounts.single.snapshot!;
  static Future<_Page> create(WidgetTester t, {bool empty = false}) async {
    final account = gradeAccount(),
        store = MemoryExamStore(
          ExamLibrary(
            accounts: [
              StoredExamAccount(account: account, snapshot: examSnapshot()),
            ],
            selectedAccount: account.scope,
          ),
        );
    final source = ExamInput(account)
      ..next = () async => examSnapshot(empty: empty);
    final gradeRepo = testGradeRepository();
    final repo = (await t.runAsync(() async {
      final repo = testExamRepository(store: store, source: source);
      await repo.initialize();
      return repo;
    }))!;
    activeNow = DateTime(2026, 6, 1);
    final page = _Page(
      t,
      store,
      source,
      repo,
      ExamsViewModel(repository: repo, clock: () => activeNow),
      GradesViewModel(repository: gradeRepo),
    );
    await page.mount();
    return page;
  }

  Future<void> mount() => t.pumpWidget(
    MaterialApp(
      theme: AppTheme.build(Brightness.light),
      home: Scaffold(
        body: StatefulBuilder(
          builder: (_, set) => AcademicRecordsPage(
            grades: grades,
            exams: exams,
            section: section,
            onChanged: (v) => set(() => section = v),
            schoolName: '示例学校',
            onOpenSettings: () {},
          ),
        ),
      ),
    ),
  );
  Future<void> refresh() async {
    await t.runAsync(() async {
      unawaited(t.state<ExamsPageState>(find.byType(ExamsPage)).refresh());
      await Future<void>.delayed(Duration.zero);
    });
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
  }

  Future<void> dispose() async {
    await t.pumpWidget(const SizedBox.shrink());
    exams.dispose();
    grades.dispose();
    unawaited(repository.dispose());
  }

  static DateTime activeNow = DateTime(2026, 6, 1);
}
