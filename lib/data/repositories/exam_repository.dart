import 'dart:async';

import 'package:zf_core/zf_core.dart';

import '../storage/exam_store.dart';
import 'academic_snapshot_repository.dart';
import 'exam_source.dart';

enum ExamFailureKind { authentication, network, protocol, storage }

final class ExamFailure {
  const ExamFailure(this.kind, this.message);
  final ExamFailureKind kind;
  final String message;
}

enum ExamRefreshStatus { updated, needsConfirmation, failed }

final class PendingEmptyExamReplacement {
  const PendingEmptyExamReplacement._(
    this.scope,
    this._session,
    this._generation,
    this._previous,
    this._replacement,
  );
  final AccountScope scope;
  final ExamReadSession _session;
  final int _generation;
  final ExamSnapshot _previous;
  final ExamSnapshot _replacement;
  int get count => _previous.records.length;
}

final class ExamRepositoryState {
  const ExamRepositoryState({
    required this.library,
    required this.initialized,
    required this.loading,
    required this.refreshing,
    this.failure,
    this.pending,
  });
  final ExamLibrary library;
  final bool initialized;
  final bool loading;
  final bool refreshing;
  final ExamFailure? failure;
  final PendingEmptyExamReplacement? pending;

  StoredExamAccount? get account => library.accounts
      .where((item) => item.account.scope == library.selectedAccount)
      .firstOrNull;
  ExamSnapshot? get snapshot => account?.snapshot;
}

final class ExamRepository {
  ExamRepository({required ExamStore store, required ExamSource source})
    : _source = source {
    _core = AcademicSnapshotCoordinator(
      initialLibrary: ExamLibrary(),
      readStore: store.read,
      writeStore: store.write,
      resetStore: store.reset,
      closeStore: store.close,
      connectedAccount: () => source.connectedAccount,
      accountChanges: source.accountChanges,
      accountsOf: (library) => library.accounts,
      selectedAccountOf: (library) => library.selectedAccount,
      accountRecordOf: (stored) => stored.account,
      snapshotOf: (stored) => stored.snapshot,
      selectedTermKeyOf: (stored) => stored.selectedTermKey,
      buildStored: ({required account, snapshot, selectedTermKey}) =>
          StoredExamAccount(
            account: account,
            snapshot: snapshot,
            selectedTermKey: selectedTermKey,
          ),
      buildLibrary: ({required accounts, selectedAccount}) =>
          ExamLibrary(accounts: accounts, selectedAccount: selectedAccount),
      buildState:
          ({
            required library,
            required initialized,
            required loading,
            required refreshing,
            required failure,
          }) => ExamRepositoryState(
            library: library,
            initialized: initialized,
            loading: loading,
            refreshing: refreshing,
            failure: failure,
            pending: _pending,
          ),
      isStorageError: (error) => error is ExamStorageException,
      storageErrorMessage: (error) => (error as ExamStorageException).message,
      storageFailure: (message) =>
          ExamFailure(ExamFailureKind.storage, message),
      loginFailure: (error) => ExamFailure(switch (error.code) {
        LoginFailureCode.network => ExamFailureKind.network,
        LoginFailureCode.protocol => ExamFailureKind.protocol,
        _ => ExamFailureKind.authentication,
      }, error.message),
      formatFailure: (error) => ExamFailure(
        ExamFailureKind.protocol,
        error is ExamParseException ? error.message : '考试数据格式无法识别，请核对考试接口后重试',
      ),
      missingAccountMessage: '此账号的本地考试已移除，请重新选择。',
      missingTermMessage: '考试学期列表已更新，请重新选择。',
      resolveTermKey: (snapshot, key) => snapshot.resolveTermKey(key),
      onCancelRead: () => _pending = null,
    );
  }

  final ExamSource _source;
  late final AcademicSnapshotCoordinator<
    ExamLibrary,
    StoredExamAccount,
    ExamSnapshot,
    ExamFailure,
    ExamRepositoryState
  >
  _core;
  PendingEmptyExamReplacement? _pending;

  ExamRepositoryState get state => _core.state;
  Stream<ExamRepositoryState> get changes => _core.changes;
  bool canRefresh(AccountScope scope) => _core.canRefresh(scope);

  Future<void> initialize() => _core.initialize();
  Future<void> retryLocalLoad() => _core.retryLocalLoad();
  Future<bool> resetCorruptedCache() => _core.resetCorruptedStore();

  Future<ExamRefreshStatus> refresh() =>
      _core.runRefresh<ExamReadSession, ExamRefreshStatus>(
        openSession: _source.open,
        isSessionCurrent: (session) => session.isCurrent,
        readSnapshot: (session) => session.read(),
        beforeRefresh: () => _pending = null,
        applySnapshot: (scope, session, generation, previous, snapshot) async {
          final old = previous.snapshot;
          if (snapshot.records.isEmpty &&
              old != null &&
              old.records.isNotEmpty) {
            _pending = PendingEmptyExamReplacement._(
              scope,
              session,
              generation,
              old,
              snapshot,
            );
            return ExamRefreshStatus.needsConfirmation;
          }
          final selected = previous.selectedTermKey;
          await _core.save(
            StoredExamAccount(
              account: previous.account,
              snapshot: snapshot,
              selectedTermKey: selected == null
                  ? null
                  : snapshot.resolveTermKey(selected),
            ),
          );
          return ExamRefreshStatus.updated;
        },
        failedResult: ExamRefreshStatus.failed,
      );

  void dismissFailure() => _core.dismissFailure();

  void cancelEmptyReplacement(PendingEmptyExamReplacement pending) {
    if (_pending != pending) return;
    _pending = null;
    _core.emit();
  }

  Future<bool> confirmEmptyReplacement(
    PendingEmptyExamReplacement pending,
  ) async {
    if (_pending != pending) return false;
    var applied = false;
    await _core.localChange(() async {
      if (_pending != pending ||
          !_core.isValidRead(
            pending._generation,
            pending.scope,
            pending._session.isCurrent,
          ) ||
          !identical(state.snapshot, pending._previous)) {
        if (_pending == pending) _pending = null;
        return;
      }
      await _core.save(
        StoredExamAccount(
          account: state.account!.account,
          snapshot: pending._replacement,
        ),
      );
      if (_pending == pending) _pending = null;
      applied = true;
    });
    return applied;
  }

  Future<bool> selectTerm(String? key) => _core.selectTerm(key);
  Future<bool> selectAccount(AccountScope scope) => _core.selectAccount(scope);
  Future<bool> clearCurrentCache() =>
      _core.clearCurrentCache(staleMessage: '考试数据已更新，请重新确认。');
  Future<bool> removeAccount(AccountScope scope) => _core.removeAccount(scope);
  Future<void> dispose() => _core.dispose();
}
