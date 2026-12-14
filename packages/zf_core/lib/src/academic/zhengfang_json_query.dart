import 'dart:convert';

import 'package:html/parser.dart' as html;

import '../auth/login_html_parser.dart';
import '../auth/login_models.dart';

enum ZhengfangQueryErrorKind {
  invalidResponse,
  invalidValue,
  schoolRejected,
  identityMismatch,
}

typedef ZhengfangQueryErrorFactory = Exception Function(
  ZhengfangQueryErrorKind kind,
  String message, {
  String? field,
  int? recordIndex,
});

/// Normalized case-insensitive row from a new-Zhengfang JSON response.
final class ZhengfangJsonRow {
  ZhengfangJsonRow(
    Object? value, {
    required ZhengfangQueryErrorFactory fail,
    required String invalidStructureMessage,
    required String duplicateFieldMessage,
    required this.invalidFieldTypeMessage,
    this.index,
  }) : _fail = fail {
    if (value is! Map<String, Object?>) {
      throw fail(
        ZhengfangQueryErrorKind.invalidResponse,
        invalidStructureMessage,
        field: 'record',
        recordIndex: index,
      );
    }
    for (final entry in value.entries) {
      final key = entry.key.toLowerCase();
      if (values.containsKey(key) && values[key] != entry.value) {
        throw fail(
          ZhengfangQueryErrorKind.invalidValue,
          duplicateFieldMessage,
          field: key,
          recordIndex: index,
        );
      }
      values[key] = entry.value;
    }
  }

  final int? index;
  final ZhengfangQueryErrorFactory _fail;
  final String invalidFieldTypeMessage;
  final values = <String, Object?>{};

  Object? value(String key) => values[key];

  String? text(List<String> keys, {bool allowBoolean = false}) {
    for (final key in keys) {
      final raw = values[key];
      if (raw == null) continue;
      if (raw is! String && raw is! num && !(allowBoolean && raw is bool)) {
        throw _fail(
          ZhengfangQueryErrorKind.invalidValue,
          invalidFieldTypeMessage,
          field: key,
          recordIndex: index,
        );
      }
      var result = raw.toString().trim();
      if (result.contains('<') || result.contains('&')) {
        final fragment = html.parseFragment(result);
        for (final element in fragment.querySelectorAll('script, style')) {
          element.remove();
        }
        result = fragment.text?.trim() ?? '';
      }
      if (result.isNotEmpty && result.toLowerCase() != 'null') return result;
    }
    return null;
  }
}

final class ParsedZhengfangPage {
  const ParsedZhengfangPage({
    required this.envelopes,
    required this.rows,
    this.studentId,
  });

  final List<ZhengfangJsonRow> envelopes;
  final List<ZhengfangJsonRow> rows;
  final String? studentId;
}

/// Shared HTTP response, envelope, rejection, identity, and fingerprint helpers
/// for new-Zhengfang AJAX JSON endpoints (grades, exams, etc.).
abstract final class ZhengfangJsonQuery {
  static final _loginRedirect = RegExp(
    r'''location(?:\.href)?\s*=\s*['"][^'"]*(?:login_slogin|cas/login)''',
    caseSensitive: false,
  );
  static final _loginMessage = RegExp(
    r'请先登[录陆]|未登[录陆]|请重新登[录陆]|登[录陆].{0,8}(?:超时|失效|过期)|会话.{0,8}(?:失效|过期)|notlogin',
    caseSensitive: false,
  );

  static String readHttpText(
    AuthHttpResponse response, {
    required String subject,
    required ZhengfangQueryErrorFactory fail,
  }) {
    final status = response.statusCode;
    if (status == 401) {
      throw LoginFailure(LoginFailureCode.expired, '教务登录已失效，请重新登录后更新$subject');
    }
    if (status == 429 || status >= 500) {
      throw LoginFailure(
        LoginFailureCode.network,
        '学校暂时无法提供$subject查询（HTTP $status），请稍后重试',
      );
    }
    if (status < 200 || status >= 300) {
      throw fail(
        ZhengfangQueryErrorKind.schoolRejected,
        '学校未允许读取$subject（HTTP $status）',
      );
    }
    try {
      return response.text;
    } on FormatException {
      throw fail(
        ZhengfangQueryErrorKind.invalidResponse,
        '学校$subject响应的文字编码无法识别',
      );
    }
  }

  static ParsedZhengfangPage parseEnvelope(
    String source, {
    required String subject,
    required ZhengfangQueryErrorFactory fail,
    String? expectedStudentId,
    String Function(String? serverMessage)? rejectionMessage,
  }) {
    final text = source.replaceFirst(RegExp(r'^\uFEFF'), '').trim();
    if (text.startsWith('<') &&
        (isLoginDocument(html.parse(text)) || _loginRedirect.hasMatch(text))) {
      _expired(subject);
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw fail(
        ZhengfangQueryErrorKind.invalidResponse,
        '学校没有返回有效的$subject JSON 数据，请在教务页面核对',
      );
    }
    if (decoded is String && _loginMessage.hasMatch(decoded)) {
      _expired(subject);
    }

    ZhengfangJsonRow wrap(Object? value, [int? index]) => ZhengfangJsonRow(
      value,
      index: index,
      fail: fail,
      invalidStructureMessage: '学校返回的$subject记录结构无法识别',
      duplicateFieldMessage: '学校返回了重复且内容矛盾的$subject字段',
      invalidFieldTypeMessage: '学校$subject字段的类型无法识别',
    );

    final envelopes = <ZhengfangJsonRow>[];
    List<Object?>? rawRows;
    if (decoded is List<Object?>) {
      rawRows = decoded;
    } else {
      final root = wrap(decoded);
      envelopes.add(root);
      for (final key in const ['data', 'result']) {
        if (root.value(key) is Map<String, Object?>) {
          envelopes.add(wrap(root.value(key)));
        }
      }
      for (final envelope in envelopes) {
        _checkAccepted(
          envelope,
          subject: subject,
          fail: fail,
          rejectionMessage: rejectionMessage,
        );
        if (rawRows != null) continue;
        for (final key in const ['items', 'data', 'aadata', 'rows', 'list']) {
          final value = envelope.value(key);
          if (value is List<Object?>) {
            rawRows = value;
            break;
          }
        }
      }
    }
    if (rawRows == null) {
      throw fail(
        ZhengfangQueryErrorKind.invalidResponse,
        '学校没有返回可识别的$subject列表，请在教务页面核对',
      );
    }

    final rows = [for (var i = 0; i < rawRows.length; i++) wrap(rawRows[i], i)];
    final identities = <String>{};
    for (final scope in [...envelopes, ...rows]) {
      final info = scope.value('xsxx');
      for (final entry in [scope, if (info != null) wrap(info)]) {
        for (final key in const ['xh', 'studentid']) {
          final id = entry.text([key]);
          if (id != null) identities.add(id);
        }
      }
    }
    final expected = expectedStudentId?.trim();
    if (identities.length > 1 ||
        (expected != null &&
            expected.isNotEmpty &&
            identities.any((id) => id != expected))) {
      throw fail(
        ZhengfangQueryErrorKind.identityMismatch,
        '学校返回的$subject不属于当前账号，未保存这次查询',
        field: 'xh',
      );
    }
    return ParsedZhengfangPage(
      envelopes: envelopes,
      rows: rows,
      studentId: identities.firstOrNull,
    );
  }

  static String fingerprint(List<Map<String, Object?>> rows) =>
      jsonEncode(_canonical(rows));

  static Object? _canonical(Object? value) {
    if (value is List<Object?>) return value.map(_canonical).toList();
    if (value is! Map<String, Object?>) return value;
    final keys = value.keys.toList()..sort();
    return {for (final key in keys) key: _canonical(value[key])};
  }

  static void _checkAccepted(
    ZhengfangJsonRow row, {
    required String subject,
    required ZhengfangQueryErrorFactory fail,
    String Function(String? serverMessage)? rejectionMessage,
  }) {
    final message = row.text(const ['message', 'msg', 'msgcontent']);
    if (message != null && _loginMessage.hasMatch(message)) _expired(subject);
    final code = row.value('code')?.toString();
    if (code == '401') _expired(subject);
    const falseValues = {false, 0, '0', 'false'};
    final error = row.value('error');
    final rejected =
        falseValues.contains(row.value('success')) ||
        falseValues.contains(row.value('flag')) ||
        (code != null && !const {'', '0', '200'}.contains(code)) ||
        const {
          'error',
          'failed',
          'failure',
          'forbidden',
          'false',
        }.contains(row.value('status')?.toString().toLowerCase()) ||
        error == true ||
        (error is String &&
            error.trim().isNotEmpty &&
            !const {'false', '0'}.contains(error.trim().toLowerCase())) ||
        (error is Map<String, Object?> && error.isNotEmpty);
    if (!rejected) return;
    throw fail(
      ZhengfangQueryErrorKind.schoolRejected,
      rejectionMessage?.call(message) ?? '学校未接受本次$subject查询，请在教务页面查看原因',
    );
  }

  static Never _expired(String subject) =>
      throw LoginFailure(LoginFailureCode.expired, '教务登录已失效，请重新登录后更新$subject');
}
