import 'package:zf_core/zf_core.dart';

import 'academic_account.dart';

final class StoredExamAccount {
  StoredExamAccount({
    required this.account,
    this.snapshot,
    this.selectedTermKey,
  }) {
    final key = selectedTermKey;
    if (key != null && snapshot?.resolveTermKey(key) == null) {
      throw const FormatException('Selected exam term is missing.');
    }
  }
  final AcademicAccountRecord account;
  final ExamSnapshot? snapshot;
  final String? selectedTermKey;
}

final class ExamLibrary {
  ExamLibrary({
    List<StoredExamAccount> accounts = const [],
    this.selectedAccount,
  }) : accounts = List.unmodifiable(accounts) {
    final scopes = accounts.map((item) => item.account.scope).toSet();
    if (scopes.length != accounts.length ||
        (selectedAccount != null && !scopes.contains(selectedAccount))) {
      throw const FormatException(
        'Invalid exam account selection or duplicate account.',
      );
    }
  }
  final List<StoredExamAccount> accounts;
  final AccountScope? selectedAccount;
}

abstract interface class ExamStore {
  Future<ExamLibrary> read();
  Future<void> write(ExamLibrary library);
  Future<void> reset();
  Future<void> close();
}

final class ExamStorageException implements Exception {
  const ExamStorageException(this.message);
  final String message;
  @override
  String toString() => 'ExamStorageException: $message';
}
