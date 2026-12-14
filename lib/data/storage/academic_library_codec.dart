import 'dart:convert';

import 'package:zf_core/zf_core.dart';

import 'academic_account.dart';

/// Shared JSON codec for version-1 account-scoped snapshot libraries.
abstract final class AcademicLibraryCodec {
  static String encode<A, S>({
    required AccountScope? selectedAccount,
    required List<A> accounts,
    required AcademicAccountRecord Function(A) accountOf,
    required String? Function(A) termKeyOf,
    required S? Function(A) snapshotOf,
    required String Function(S) encodeSnapshot,
  }) {
    final scopes = <AccountScope>{};
    final encoded = <Map<String, Object?>>[];
    for (final item in accounts) {
      final account = accountOf(item);
      final scope = _writeScope(account.scope);
      if (!scopes.add(account.scope)) {
        throw const FormatException('Duplicate saved academic account.');
      }
      final snapshot = snapshotOf(item);
      encoded.add({
        'scope': scope,
        'schoolName': _text(account.schoolName),
        'accountName': _text(account.accountName),
        'loginName': _text(account.loginName),
        'selectedTermKey': termKeyOf(item),
        'snapshot': snapshot == null
            ? null
            : jsonDecode(encodeSnapshot(snapshot)),
      });
    }
    if (selectedAccount != null && !scopes.contains(selectedAccount)) {
      throw const FormatException('Selected academic account is missing.');
    }
    return jsonEncode({
      'version': 1,
      'selected': selectedAccount == null ? null : _writeScope(selectedAccount),
      'accounts': encoded,
    });
  }

  static ({AccountScope? selected, List<A> accounts}) decode<A, S>(
    String source, {
    required S Function(String) decodeSnapshot,
    required A Function(
      AcademicAccountRecord account,
      S? snapshot,
      String? selectedTermKey,
    )
    buildAccount,
  }) {
    final data = _map(jsonDecode(source));
    final rawAccounts = data['accounts'];
    if (data['version'] is! int ||
        data['version'] != 1 ||
        rawAccounts is! List<Object?> ||
        !data.containsKey('selected')) {
      throw const FormatException('Unsupported academic library.');
    }
    final scopes = <AccountScope>{};
    final accounts = <A>[];
    for (final value in rawAccounts) {
      final entry = _map(value);
      if (!entry.containsKey('snapshot') ||
          !entry.containsKey('selectedTermKey')) {
        throw const FormatException('Incomplete academic account.');
      }
      final scope = _readScope(entry['scope']);
      if (!scopes.add(scope)) {
        throw const FormatException('Duplicate saved academic account.');
      }
      accounts.add(
        buildAccount(
          AcademicAccountRecord(
            scope: scope,
            schoolName: _text(entry['schoolName']),
            accountName: _text(entry['accountName']),
            loginName: _text(entry['loginName']),
          ),
          entry['snapshot'] == null
              ? null
              : decodeSnapshot(jsonEncode(entry['snapshot'])),
          entry['selectedTermKey'] == null
              ? null
              : _text(entry['selectedTermKey']),
        ),
      );
    }
    final selected = data['selected'] == null
        ? null
        : _readScope(data['selected']);
    if (selected != null && !scopes.contains(selected)) {
      throw const FormatException('Selected academic account is missing.');
    }
    return (selected: selected, accounts: accounts);
  }

  static Map<String, String> _writeScope(AccountScope scope) => {
    'schoolId': _text(scope.schoolId),
    'accountId': _text(scope.accountId),
  };

  static AccountScope _readScope(Object? value) {
    final data = _map(value);
    return AccountScope(
      schoolId: _text(data['schoolId']),
      accountId: _text(data['accountId']),
    );
  }

  static Map<String, Object?> _map(Object? value) {
    if (value is! Map<String, Object?>) {
      throw const FormatException('Invalid saved academic data.');
    }
    return value;
  }

  static String _text(Object? value) {
    if (value is! String || value.trim().isEmpty) {
      throw const FormatException('Invalid saved academic field.');
    }
    return value;
  }
}
