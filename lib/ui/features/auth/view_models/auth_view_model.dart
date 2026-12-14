import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:zf_core/zf_core.dart';

final class AuthViewModel extends ChangeNotifier {
  AuthViewModel(
    this._repository, {
    this._onRemoveAccountData,
    this._onRemoveSchoolData,
    this._canRecoverCorruptedExamCache,
    this._onResetCorruptedExamCache,
  }) {
    _subscription = _repository.changes.listen((_) => notifyListeners());
  }

  final AuthRepository _repository;
  final Future<void> Function(AccountScope scope)? _onRemoveAccountData;
  final Future<void> Function(String schoolId)? _onRemoveSchoolData;
  final bool Function()? _canRecoverCorruptedExamCache;
  final Future<bool> Function()? _onResetCorruptedExamCache;
  late final StreamSubscription<AuthSnapshot> _subscription;
  bool _managingAccounts = false;
  bool _disposed = false;
  bool _needsExamCacheReset = false;
  String? _accountActionFailure;

  AuthSnapshot get state => _repository.state;
  bool get isManagingAccounts => _managingAccounts;
  String? get accountActionFailure => _accountActionFailure;
  bool get needsExamCacheReset =>
      _needsExamCacheReset && (_canRecoverCorruptedExamCache?.call() ?? false);
  List<AuthAccountSummary> accountsForSchool(String schoolId) => [
    if (state.selectedAccount case final selected?)
      if (selected.scope.schoolId == schoolId) selected,
    for (final account in state.accounts)
      if (account.scope.schoolId == schoolId &&
          account.scope != state.selectedScope)
        account,
  ];
  Future<void> configureSchool(SchoolConnection profile) =>
      _repository.configureSchool(profile);
  List<LoginCookie>? storedCookiesFor(AccountScope scope) =>
      _repository.storedCookiesFor(scope);
  Future<void> restore() => _repository.restore();
  Future<void> checkSession() => _repository.checkSession();
  Future<void> signOut() => _repository.signOut();
  Future<bool> retryStorage() => _repository.retryStorage();
  Future<bool> selectAccount(AccountScope scope) =>
      _manageAccount(() => _repository.selectAccount(scope));
  Future<bool> selectSchool(String schoolId) =>
      _manageAccount(() => _repository.selectSchool(schoolId));
  Future<bool> signOutAccount(AccountScope scope) =>
      _manageAccount(() => _repository.signOutAccount(scope));
  Future<bool> removeAccount(AccountScope scope) => _manageAccount(() async {
    if (!await _repository.signOutAccount(scope)) return false;
    try {
      await _onRemoveAccountData?.call(scope);
    } on LoginFailure {
      _needsExamCacheReset = _canRecoverCorruptedExamCache?.call() ?? false;
      rethrow;
    }
    return _repository.removeAccount(scope);
  });
  Future<bool> resetCorruptedExamCacheAndRemoveAccount(AccountScope scope) =>
      _manageAccount(() async {
        if (!await _repository.signOutAccount(scope)) return false;
        final recovered =
            await (_onResetCorruptedExamCache?.call() ?? Future.value(false));
        if (!recovered) {
          _accountActionFailure = '无法重置损坏的考试缓存，请检查应用数据目录后重试';
          return false;
        }
        await _onRemoveAccountData?.call(scope);
        return _repository.removeAccount(scope);
      });
  Future<bool> removeSchool(String schoolId) => _manageAccount(() async {
    if (!await _repository.signOutSchool(schoolId)) return false;
    try {
      await _onRemoveSchoolData?.call(schoolId);
    } on LoginFailure {
      _needsExamCacheReset = _canRecoverCorruptedExamCache?.call() ?? false;
      rethrow;
    }
    return _repository.removeSchool(schoolId);
  });
  Future<bool> resetCorruptedExamCacheAndRemoveSchool(String schoolId) =>
      _manageAccount(() async {
        if (!await _repository.signOutSchool(schoolId)) return false;
        final recovered =
            await (_onResetCorruptedExamCache?.call() ?? Future.value(false));
        if (!recovered) {
          _accountActionFailure = '无法重置损坏的考试缓存，请检查应用数据目录后重试';
          return false;
        }
        await _onRemoveSchoolData?.call(schoolId);
        return _repository.removeSchool(schoolId);
      });
  void cancelSignIn() => _repository.cancelSignIn();
  Future<void> refreshCaptcha() => _repository.refreshCaptcha();
  Future<bool> submitCaptcha(String value) => _repository.submitCaptcha(value);

  Future<bool> signInPassword(
    SchoolConnection profile,
    LoginCredentials credentials, {
    bool rememberPassword = false,
  }) => _repository.signInPassword(
    profile,
    credentials,
    rememberPassword: rememberPassword,
  );

  Future<bool> signInCookies(
    SchoolConnection profile,
    List<LoginCookie> cookies, {
    required LoginMethod method,
    String usernameHint = '',
  }) => _repository.signInCookies(
    profile,
    cookies,
    method: method,
    usernameHint: usernameHint,
  );

  Future<bool> _manageAccount(Future<bool> Function() operation) async {
    if (_managingAccounts) return false;
    _managingAccounts = true;
    _needsExamCacheReset = false;
    _accountActionFailure = null;
    notifyListeners();
    try {
      return await operation();
    } on LoginFailure catch (failure) {
      _accountActionFailure = failure.message;
      return false;
    } finally {
      _managingAccounts = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
