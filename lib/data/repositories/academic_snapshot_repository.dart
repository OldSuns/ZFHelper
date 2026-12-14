import 'dart:async';

import 'package:zf_core/zf_core.dart';

import '../storage/academic_account.dart';
import 'academic_source.dart';

/// Shared serialized lifecycle for account-scoped academic snapshot repositories
/// (grades, exams, and future read-only academic modules).
final class AcademicSnapshotCoordinator<
  TLibrary,
  TStored,
  TSnapshot,
  TFailure,
  TState
> {
  AcademicSnapshotCoordinator({
    required this.initialLibrary,
    required this.readStore,
    required this.writeStore,
    required this.closeStore,
    required this.connectedAccount,
    required Stream<AcademicAccountChange> accountChanges,
    required this.accountsOf,
    required this.selectedAccountOf,
    required this.accountRecordOf,
    required this.snapshotOf,
    required this.selectedTermKeyOf,
    required this.buildStored,
    required this.buildLibrary,
    required this.buildState,
    required this.isStorageError,
    required this.storageErrorMessage,
    required this.storageFailure,
    required this.loginFailure,
    required this.formatFailure,
    required this.missingAccountMessage,
    required this.missingTermMessage,
    required this.resolveTermKey,
    this.resetStore,
    this.onCancelRead,
  }) : _library = initialLibrary {
    _subscription = accountChanges.listen(_onAccountChanged);
  }

  final TLibrary initialLibrary;
  final Future<TLibrary> Function() readStore;
  final Future<void> Function(TLibrary library) writeStore;
  final Future<void> Function() closeStore;
  final AcademicAccountRecord? Function() connectedAccount;
  final List<TStored> Function(TLibrary library) accountsOf;
  final AccountScope? Function(TLibrary library) selectedAccountOf;
  final AcademicAccountRecord Function(TStored stored) accountRecordOf;
  final TSnapshot? Function(TStored stored) snapshotOf;
  final String? Function(TStored stored) selectedTermKeyOf;
  final TStored Function({
    required AcademicAccountRecord account,
    TSnapshot? snapshot,
    String? selectedTermKey,
  })
  buildStored;
  final TLibrary Function({
    required List<TStored> accounts,
    AccountScope? selectedAccount,
  })
  buildLibrary;
  final TState Function({
    required TLibrary library,
    required bool initialized,
    required bool loading,
    required bool refreshing,
    required TFailure? failure,
  })
  buildState;
  final bool Function(Object error) isStorageError;
  final String Function(Object error) storageErrorMessage;
  final TFailure Function(String message) storageFailure;
  final TFailure Function(LoginFailure error) loginFailure;
  final TFailure Function(FormatException error) formatFailure;
  final String missingAccountMessage;
  final String missingTermMessage;
  final String? Function(TSnapshot snapshot, String key) resolveTermKey;
  final Future<void> Function()? resetStore;
  final void Function()? onCancelRead;

  final _changes = StreamController<TState>.broadcast(sync: true);
  late final StreamSubscription<AcademicAccountChange> _subscription;
  final _accountChanges = PendingAcademicAccountChanges();
  TLibrary _library;
  bool _loading = true;
  bool _refreshing = false;
  bool _initialized = false;
  bool _closed = false;
  int _generation = 0;
  TFailure? _failure;
  Future<void>? _initializing;
  Future<void> _writes = Future.value();

  TLibrary get library => _library;
  bool get initialized => _initialized;
  bool get loading => _loading;
  bool get refreshing => _refreshing;
  bool get closed => _closed;
  int get generation => _generation;
  TFailure? get failure => _failure;
  Stream<TState> get changes => _changes.stream;

  TState get state => buildState(
    library: _library,
    initialized: _initialized,
    loading: _loading,
    refreshing: _refreshing,
    failure: _failure,
  );

  TStored? get selectedStored => account(selectedAccountOf(_library));

  TStored? account(AccountScope? scope) {
    if (scope == null) return null;
    for (final item in accountsOf(_library)) {
      if (accountRecordOf(item).scope == scope) return item;
    }
    return null;
  }

  bool canRefresh(AccountScope scope) => connectedAccount()?.scope == scope;

  bool isValidRead(int generation, AccountScope scope, bool sessionCurrent) =>
      !_closed &&
      generation == _generation &&
      selectedAccountOf(_library) == scope &&
      sessionCurrent;

  Future<void> initialize() {
    if (_closed || _initialized) return Future.value();
    return _initializing ??= Future<void>.microtask(_initialize)
        .whenComplete(() => _initializing = null);
  }

  Future<void> _initialize() async {
    _loading = true;
    _failure = null;
    emit();
    try {
      await _writes;
      if (_closed || _initialized) return;
      _library = await readStore();
      if (_closed) return;
      final connected = connectedAccount();
      if (_accountChanges.isEmpty && connected != null) {
        await _applyAccountChange(
          AcademicAccountChange(
            connected,
            selectForViewing: selectedAccountOf(_library) == null,
          ),
        );
      }
      while (!_closed && !_accountChanges.isEmpty) {
        await _accountChanges.drain(_applyAccountChange);
      }
      if (!_closed) _initialized = true;
    } on Object catch (error) {
      if (!isStorageError(error)) rethrow;
      _failure = storageFailure(storageErrorMessage(error));
    } finally {
      _loading = false;
      emit();
    }
  }

  Future<void> retryLocalLoad() async {
    if (_loading || _closed) return;
    cancelRead();
    _initialized = false;
    _loading = true;
    emit();
    await initialize();
  }

  Future<bool> resetCorruptedStore() async {
    final reset = resetStore;
    if (reset == null || _closed) return false;
    while (_initializing != null) {
      await _initializing;
    }
    if (_closed || _loading || _initialized) return false;
    cancelRead();
    _loading = true;
    _failure = null;
    emit();
    var succeeded = false;
    final task = Future<void>.microtask(() async {
      try {
        await write(() async {
          if (_closed || _initialized) return;
          await reset();
          if (_closed) return;
          _library = initialLibrary;
          final connected = connectedAccount();
          if (_accountChanges.isEmpty && connected != null) {
            await _applyAccountChange(
              AcademicAccountChange(
                connected,
                selectForViewing: selectedAccountOf(_library) == null,
              ),
            );
          }
          while (!_closed && !_accountChanges.isEmpty) {
            await _accountChanges.drain(_applyAccountChange);
          }
          if (!_closed) {
            _initialized = true;
            succeeded = true;
          }
        });
      } on Object catch (error) {
        if (!isStorageError(error)) rethrow;
        _failure = storageFailure(storageErrorMessage(error));
        succeeded = false;
      } finally {
        _loading = false;
        emit();
      }
    });
    _initializing = task.whenComplete(() => _initializing = null);
    await _initializing;
    return succeeded;
  }

  Future<TResult> runRefresh<TSession, TResult>({
    required TSession Function(AccountScope scope) openSession,
    required bool Function(TSession session) isSessionCurrent,
    required Future<TSnapshot> Function(TSession session) readSnapshot,
    required Future<TResult> Function(
      AccountScope scope,
      TSession session,
      int generation,
      TStored previous,
      TSnapshot snapshot,
    )
    applySnapshot,
    required TResult failedResult,
    void Function()? beforeRefresh,
  }) async {
    await initialize();
    final scope = selectedAccountOf(_library);
    if (!_initialized || _closed || _refreshing || scope == null) {
      return failedResult;
    }
    final generation = ++_generation;
    beforeRefresh?.call();
    _refreshing = true;
    _failure = null;
    emit();
    try {
      final session = openSession(scope);
      final snapshot = await readSnapshot(session);
      if (!isValidRead(generation, scope, isSessionCurrent(session))) {
        return failedResult;
      }
      late TResult result;
      var applied = false;
      await write(() async {
        if (!isValidRead(generation, scope, isSessionCurrent(session))) return;
        result = await applySnapshot(
          scope,
          session,
          generation,
          account(scope) as TStored,
          snapshot,
        );
        applied = true;
      });
      if (!applied ||
          !isValidRead(generation, scope, isSessionCurrent(session))) {
        return failedResult;
      }
      return result;
    } on LoginFailure catch (error) {
      if (generation == _generation &&
          error.code != LoginFailureCode.cancelled) {
        _failure = loginFailure(error);
      }
      return failedResult;
    } on FormatException catch (error) {
      if (generation == _generation) _failure = formatFailure(error);
      return failedResult;
    } on Object catch (error) {
      if (!isStorageError(error)) rethrow;
      if (generation == _generation) {
        _failure = storageFailure(storageErrorMessage(error));
      }
      return failedResult;
    } finally {
      if (generation == _generation) _refreshing = false;
      emit();
    }
  }

  Future<bool> selectTerm(String? key) {
    final scope = selectedAccountOf(_library);
    if (scope == null) return Future.value(false);
    return localChange(() async {
      final previous = account(scope);
      if (previous == null) {
        _failure = storageFailure(missingAccountMessage);
        throw _ManagedFailure();
      }
      final snapshot = snapshotOf(previous);
      final selected = key == null || snapshot == null
          ? null
          : resolveTermKey(snapshot, key);
      if (key != null && selected == null) {
        _failure = storageFailure(missingTermMessage);
        throw _ManagedFailure();
      }
      await save(
        buildStored(
          account: accountRecordOf(previous),
          snapshot: snapshot,
          selectedTermKey: selected,
        ),
      );
    });
  }

  Future<bool> selectAccount(AccountScope scope) {
    cancelRead();
    return localChange(() async {
      final previous = account(scope);
      if (previous == null) {
        _failure = storageFailure(missingAccountMessage);
        throw _ManagedFailure();
      }
      await save(previous, select: true);
    });
  }

  Future<bool> clearCurrentCache({String? staleMessage}) {
    cancelRead();
    final scope = selectedAccountOf(_library);
    final baseline = selectedStored;
    if (scope == null || baseline == null) return Future.value(false);
    return localChange(() async {
      final current = account(scope);
      if (staleMessage != null && current != baseline) {
        _failure = storageFailure(staleMessage);
        throw _ManagedFailure();
      }
      if (current != null) {
        await save(buildStored(account: accountRecordOf(current)));
      }
    });
  }

  Future<bool> removeAccount(AccountScope scope) {
    cancelRead();
    _accountChanges.remove(scope);
    return localChange(() async {
      final remaining = accountsOf(_library)
          .where((item) => accountRecordOf(item).scope != scope)
          .toList();
      final selected = selectedAccountOf(_library);
      await replace(
        buildLibrary(
          accounts: remaining,
          selectedAccount: selected == scope
              ? remaining.firstOrNull == null
                    ? null
                    : accountRecordOf(remaining.first).scope
              : selected,
        ),
      );
    });
  }

  void dismissFailure() {
    _failure = null;
    emit();
  }

  Future<bool> localChange(Future<void> Function() action) async {
    await initialize();
    if (!_initialized || _closed) return false;
    var succeeded = false;
    await write(() async {
      if (_closed) return;
      _failure = null;
      try {
        await action();
        succeeded = true;
      } on _ManagedFailure {
        succeeded = false;
      } on Object catch (error) {
        if (!isStorageError(error)) rethrow;
        _failure = storageFailure(storageErrorMessage(error));
        succeeded = false;
      } finally {
        emit();
      }
    });
    return succeeded;
  }

  Future<void> write(Future<void> Function() action) {
    final operation = _writes.then((_) => action());
    _writes = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  Future<void> save(TStored stored, {bool select = false}) {
    final scope = accountRecordOf(stored).scope;
    return replace(
      buildLibrary(
        accounts: [
          stored,
          ...accountsOf(_library)
              .where((item) => accountRecordOf(item).scope != scope),
        ],
        selectedAccount: select ? scope : selectedAccountOf(_library),
      ),
    );
  }

  Future<void> replace(TLibrary next) async {
    await writeStore(next);
    _library = next;
  }

  void _onAccountChanged(AcademicAccountChange change) {
    if (_closed) return;
    _accountChanges.add(change);
    if (!_initialized) {
      if (!_loading) unawaited(initialize());
      return;
    }
    if (change.selectForViewing ||
        change.account?.scope == selectedAccountOf(_library)) {
      cancelRead();
    }
    emit();
    unawaited(localChange(() => _accountChanges.drain(_applyAccountChange)));
  }

  Future<void> _applyAccountChange(AcademicAccountChange change) async {
    if (_closed) return;
    final record = change.account;
    if (record == null) {
      if (change.selectForViewing) {
        await replace(buildLibrary(accounts: accountsOf(_library)));
      }
      return;
    }
    final connected = canRefresh(record.scope);
    final previous = account(record.scope);
    if (!change.selectForViewing && !connected && previous == null) return;
    await save(
      buildStored(
        account: record,
        snapshot: previous == null ? null : snapshotOf(previous),
        selectedTermKey: previous == null ? null : selectedTermKeyOf(previous),
      ),
      select:
          change.selectForViewing ||
          (connected && selectedAccountOf(_library) == null),
    );
  }

  void cancelRead() {
    _generation++;
    _refreshing = false;
    onCancelRead?.call();
  }

  void emit() {
    if (!_closed) _changes.add(state);
  }

  Future<void> dispose() async {
    if (_closed) return;
    _closed = true;
    cancelRead();
    await _subscription.cancel();
    await _initializing;
    await _writes;
    await closeStore();
    await _changes.close();
  }
}

final class _ManagedFailure implements Exception {}
