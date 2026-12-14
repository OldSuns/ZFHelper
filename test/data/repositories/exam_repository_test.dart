import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zf_core/zf_core.dart';
import 'package:zfhelper/data/repositories/exam_repository.dart';
import 'package:zfhelper/data/storage/exam_store.dart';

import '../../support/exam_fixtures.dart';
import '../../support/grade_fakes.dart';

void main() {
  final first = gradeAccount(),
      second = gradeAccount(school: 'https://other.example/');
  final saved = examSnapshot();

  test('empty snapshots require current confirmation and write survives account switch', () async {
    final store = MemoryExamStore(
      ExamLibrary(
        accounts: [
          StoredExamAccount(account: first, snapshot: saved),
          StoredExamAccount(account: second),
        ],
        selectedAccount: first.scope,
      ),
    );
    final source = ExamInput(first)
      ..next = () async => examSnapshot(empty: true);
    final repo = testExamRepository(store: store, source: source);
    await repo.initialize();
    expect(await repo.refresh(), ExamRefreshStatus.needsConfirmation);
    final canceled = repo.state.pending!;
    repo.cancelEmptyReplacement(canceled);
    expect(await repo.confirmEmptyReplacement(canceled), isFalse);
    expect(repo.state.snapshot, same(saved));
    await repo.refresh();
    source.isCurrent = false;
    expect(await repo.confirmEmptyReplacement(repo.state.pending!), isFalse);
    expect(repo.state.pending, isNull);
    source.isCurrent = true;
    await repo.refresh();
    final pending = repo.state.pending!;
    final started = Completer<void>(), release = Completer<void>();
    store.beforeWrite = () {
      started.complete();
      return release.future;
    };
    final confirming = repo.confirmEmptyReplacement(pending);
    await started.future;
    store.beforeWrite = null;
    final switching = repo.selectAccount(second.scope);
    release.complete();
    expect(await confirming, isTrue);
    expect(await switching, isTrue);
    expect(repo.state.library.selectedAccount, second.scope);
    expect(
      store.library.accounts
          .singleWhere((a) => a.account.scope == first.scope)
          .snapshot!
          .records,
      isEmpty,
    );
    await repo.dispose();
  });

  test(
    'school scopes isolate accounts and failures preserve saved snapshot',
    () async {
      final store = MemoryExamStore(
        ExamLibrary(
          accounts: [
            StoredExamAccount(account: first, snapshot: saved),
            StoredExamAccount(account: second),
          ],
          selectedAccount: first.scope,
        ),
      );
      final source = ExamInput(first)
        ..next = () async => throw const ExamParseException(
          ExamParseCode.incompleteResponse,
          '分页异常',
        );
      final repo = testExamRepository(store: store, source: source);
      await repo.initialize();
      expect(await repo.refresh(), ExamRefreshStatus.failed);
      expect(repo.state.snapshot, same(saved));
      expect(repo.state.failure!.kind, ExamFailureKind.protocol);
      source.next = () async => examSnapshot();
      store.unavailable = true;
      expect(await repo.refresh(), ExamRefreshStatus.failed);
      expect(repo.state.snapshot, same(saved));
      store.unavailable = false;
      expect(await repo.removeAccount(first.scope), isTrue);
      expect(repo.state.library.accounts.single.account.scope, second.scope);
      expect(repo.state.snapshot, isNull);
      await repo.dispose();
    },
  );
}
