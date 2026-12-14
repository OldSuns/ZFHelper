import 'dart:convert';

import 'package:test/test.dart';
import 'package:zf_core/zf_core.dart';

final school = SchoolConnection(
  name: '示例学校',
  baseUri: Uri.parse('https://school.example/portal/'),
);

final class _Client implements AuthenticatedReadClient {
  _Client(this.page);
  final Object Function(int) page;
  int calls = 0;
  @override
  Future<AuthHttpResponse> sendRead(AuthHttpRequest request) async {
    calls++;
    return AuthHttpResponse(
      uri: request.uri,
      statusCode: 200,
      body: utf8.encode(jsonEncode(page(calls))),
    );
  }

  Future<ExamSnapshot> read() => ZhengfangExamGateway(
    profile: school,
    client: this,
    clock: () => DateTime(2026),
  ).readExams();
}

Future<void> _reject(Object Function(int) page) =>
    expectLater(_Client(page).read(), throwsA(isA<ExamParseException>()));

void main() {
  test(
    'paginates from count/page metadata and accepts short final pages',
    () async {
      for (final meta in [
        {'totalResult': 2},
        {'totalPage': 2},
      ]) {
        final c = _Client(
          (page) => {
            ...meta,
            'items': [
              {'kcmc': '$page'},
            ],
          },
        );
        expect((await c.read()).records, hasLength(2));
        expect(c.calls, 2);
      }
      final full = _Client(
        (page) => page == 1 ? List.filled(200, {'kcmc': '课'}) : [],
      );
      expect((await full.read()).records, hasLength(200));
      expect(full.calls, 2);
      final empty = _Client(
        (_) => {'items': <Object>[], 'totalPage': 0, 'count': 0},
      );
      expect((await empty.read()).records, isEmpty);
    },
  );

  test('rejects count/page contradictions, repeats, identity changes and limit overflow', () async {
    await _reject(
      (_) => {
        'count': 2,
        'totalPage': 1,
        'items': [
          {'kcmc': '课'},
        ],
      },
    );
    await _reject(
      (p) => {
        'count': p + 1,
        'items': [
          {'kcmc': '$p'},
        ],
      },
    );
    await _reject((_) => {'count': 2, 'items': <Object>[]});
    await _reject(
      (_) => {
        'totalPages': 2,
        'items': [
          {'kcmc': '课'},
        ],
      },
    );
    await _reject(
      (p) => {
        'totalPages': 2,
        'items': [
          {'kcmc': '课', 'xh': '$p'},
        ],
      },
    );
    final large = _Client(
      (p) => {
        'count': 101,
        'items': [
          {'kcmc': '$p'},
        ],
      },
    );
    await expectLater(large.read(), throwsA(isA<ExamParseException>()));
    expect(large.calls, 100);
  });
}
