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
    'exam defaults to time sort and current term, menu owns search and sort',
    (t) async {
      final earlierTerm = AcademicTerm(
        yearCode: '2025',
        termCode: '3',
        label: '2025-2026 学年 第 1 学期',
      );
      final latestTerm = AcademicTerm.zhengfang(
        startYear: '2025',
        semester: ZhengfangSemester.second,
      );
      final multiTerm = ExamSnapshot(
        sourceLabel: '示例学校',
        fetchedAt: DateTime(2026, 6, 1),
        records: [
          ExamRecord(
            id: 'old',
            name: '物理',
            rawTime: '2026-01-10(09:00-11:00)',
            term: earlierTerm,
          ),
          ...examSnapshot().records,
        ],
      );
      final h = await _Page.create(
        t,
        initial: multiTerm,
        preferredTerm: (_) => earlierTerm,
      );
      expect(h.exams.sort, ExamSort.time);
      expect(h.exams.selectedTermKey, earlierTerm.key);
      expect(h.exams.compactTermLabel, '2025-2026 第1学期');
      expect(h.exams.visibleRecords.map((e) => e.name), ['物理']);
      await h.dispose();

      final latest = await _Page.create(t, initial: multiTerm);
      expect(latest.exams.sort, ExamSort.time);
      expect(latest.exams.selectedTermKey, latestTerm.key);
      expect(latest.exams.compactTermLabel, '2025–2026 第2学期');
      expect(latest.exams.visibleRecords.map((e) => e.name), ['数学']);
      expect(find.text('考试与成绩'), findsOneWidget);
      expect(find.text('示例大学 · 学生'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);

      await latest.exams.selectTerm(null);
      await t.pump(const Duration(milliseconds: 500));
      expect(latest.exams.selectedTermKey, isNull);
      expect(latest.exams.visibleRecords.map((e) => e.name), [
        '物理',
        '美术',
        '数学',
        '音乐',
      ]);

      await t.tap(find.byKey(const ValueKey('exams-menu-btn')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('本机保存的考试'), findsNothing);
      expect(find.text('更新考试'), findsOneWidget);
      expect(find.text('按考试时间'), findsOneWidget);
      expect(find.text('按学校顺序'), findsOneWidget);
      await t.tap(find.text('搜索考试'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.enterText(find.byType(TextField), '数学');
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text('成绩'));
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.byKey(const ValueKey('grades-menu-btn')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('登录后更新成绩'), findsOneWidget);
      expect(find.text('本机保存的成绩'), findsOneWidget);
      expect(find.text('成绩与统计说明'), findsOneWidget);
      await t.tapAt(const Offset(10, 10));
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text('考试'));
      await t.pump(const Duration(milliseconds: 500));
      expect(latest.exams.query, '数学');
      expect(find.text('待定'), findsNothing);

      latest.exams.setQuery('');
      latest.exams.setFilter(ExamFilter.upcoming);
      await t.pump(const Duration(milliseconds: 500));
      latest.now = DateTime(2026, 6, 2, 10);
      _Page.activeNow = latest.now;
      latest.exams.refreshClock();
      await t.pump(const Duration(milliseconds: 500));
      expect(latest.exams.upcomingCount, 1);
      expect(find.text('进行中'), findsOneWidget);
      await t.tap(find.text('数学'));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('携带文具'), findsOneWidget);
      await t.tap(find.byTooltip('关闭考试详情'));
      await t.pump(const Duration(milliseconds: 500));
      expect(latest.exams.visibleRecords.map((e) => e.name), ['数学']);
      await latest.dispose();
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
  static Future<_Page> create(
    WidgetTester t, {
    bool empty = false,
    ExamSnapshot? initial,
    PreferredExamTermResolver? preferredTerm,
  }) async {
    final account = gradeAccount(),
        store = MemoryExamStore(
          ExamLibrary(
            accounts: [
              StoredExamAccount(
                account: account,
                snapshot: initial ?? examSnapshot(),
              ),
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
      ExamsViewModel(
        repository: repo,
        clock: () => activeNow,
        preferredTerm: preferredTerm,
      ),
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
