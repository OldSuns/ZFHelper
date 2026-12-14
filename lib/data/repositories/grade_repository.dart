import 'dart:async';

import 'package:zf_core/zf_core.dart';

import '../storage/grade_store.dart';
import 'academic_snapshot_repository.dart';
import 'grade_source.dart';

enum GradeFailureKind { authentication, network, protocol, storage }

final class GradeFailure {
  const GradeFailure(this.kind, this.message);
  final GradeFailureKind kind;
  final String message;
}

final class GradeRepositoryState {
  const GradeRepositoryState({
    required this.library,
    this.initialized = false,
    this.loading = false,
    this.refreshing = false,
    this.failure,
  });

  final GradeLibrary library;
  final bool initialized;
  final bool loading;
  final bool refreshing;
  final GradeFailure? failure;

  StoredGradeAccount? get account => library.accounts
      .where((item) => item.account.scope == library.selectedAccount)
      .firstOrNull;
  GradeSnapshot? get snapshot => account?.snapshot;
}

/// Owns complete grade snapshots; filtering never creates another cache copy.
final class GradeRepository {
  GradeRepository({required GradeStore store, required GradeSource source})
    : _source = source,
      _core = AcademicSnapshotCoordinator(
        initialLibrary: GradeLibrary(),
        readStore: store.read,
        writeStore: store.write,
        closeStore: store.close,
        connectedAccount: () => source.connectedAccount,
        accountChanges: source.accountChanges,
        accountsOf: (library) => library.accounts,
        selectedAccountOf: (library) => library.selectedAccount,
        accountRecordOf: (stored) => stored.account,
        snapshotOf: (stored) => stored.snapshot,
        selectedTermKeyOf: (stored) => stored.selectedTermKey,
        buildStored: ({required account, snapshot, selectedTermKey}) =>
            StoredGradeAccount(
              account: account,
              snapshot: snapshot,
              selectedTermKey: selectedTermKey,
            ),
        buildLibrary: ({required accounts, selectedAccount}) =>
            GradeLibrary(accounts: accounts, selectedAccount: selectedAccount),
        buildState:
            ({
              required library,
              required initialized,
              required loading,
              required refreshing,
              required failure,
            }) => GradeRepositoryState(
              library: library,
              initialized: initialized,
              loading: loading,
              refreshing: refreshing,
              failure: failure,
            ),
        isStorageError: (error) => error is GradeStorageException,
        storageErrorMessage: (error) =>
            (error as GradeStorageException).message,
        storageFailure: (message) =>
            GradeFailure(GradeFailureKind.storage, message),
        loginFailure: (error) => GradeFailure(switch (error.code) {
          LoginFailureCode.network => GradeFailureKind.network,
          LoginFailureCode.protocol => GradeFailureKind.protocol,
          _ => GradeFailureKind.authentication,
        }, error.message),
        formatFailure: (error) => GradeFailure(
          GradeFailureKind.protocol,
          error is GradeParseException
              ? error.message
              : '学校返回的成绩格式无法识别，请核对成绩接口后重试',
        ),
        missingAccountMessage: '此账号的本地成绩已移除，请重新选择。',
        missingTermMessage: '成绩学期列表已更新，请重新选择。',
        resolveTermKey: (snapshot, key) => snapshot.resolveTermKey(key),
      );

  final GradeSource _source;
  final AcademicSnapshotCoordinator<
    GradeLibrary,
    StoredGradeAccount,
    GradeSnapshot,
    GradeFailure,
    GradeRepositoryState
  >
  _core;

  GradeRepositoryState get state => _core.state;
  Stream<GradeRepositoryState> get changes => _core.changes;
  bool canRefresh(AccountScope scope) => _core.canRefresh(scope);

  Future<void> initialize() => _core.initialize();
  Future<void> retryLocalLoad() => _core.retryLocalLoad();

  Future<bool> refresh() => _core.runRefresh<GradeReadSession, bool>(
    openSession: _source.open,
    isSessionCurrent: (session) => session.isCurrent,
    readSnapshot: (session) => session.read(),
    applySnapshot: (scope, session, generation, previous, snapshot) async {
      final selected = previous.selectedTermKey;
      await _core.save(
        StoredGradeAccount(
          account: previous.account,
          snapshot: snapshot,
          selectedTermKey: selected == null
              ? null
              : snapshot.resolveTermKey(selected),
        ),
      );
      return true;
    },
    failedResult: false,
  );

  Future<bool> selectTerm(String? key) => _core.selectTerm(key);
  Future<bool> selectAccount(AccountScope scope) => _core.selectAccount(scope);
  Future<bool> clearCurrentCache() => _core.clearCurrentCache();
  void dismissFailure() => _core.dismissFailure();
  Future<bool> removeAccount(AccountScope scope) => _core.removeAccount(scope);
  Future<void> dispose() => _core.dispose();
}
