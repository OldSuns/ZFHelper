import 'dart:convert';

import 'package:test/test.dart';
import 'package:zf_core/zf_core.dart';

void main() {
  const parser = ZhengfangExamParser();
  final base = {
    'kcmc': '课程',
    'xh': 'student',
    'xm': '考生甲',
    'xnm': '2026',
    'xnmc': '2026-2027',
    'xqm': '3',
    'xqmmc': '1',
    'xqmc': '北校区',
  };

  test('school fields, student/teacher identity, terms and codec', () {
    final records = parser.parseRecords([
      {...base, 'jsxm': null, 'ksrq': '待定', 'ksdd': '实验楼'},
      {...base, 'jsxx': '教师甲'},
    ]);
    final exam = records.first;
    expect(
      [exam.name, exam.term!.label, exam.campus, exam.teacher],
      ['课程', '2026-2027 学年 第 1 学期', '北校区', null],
    );
    expect(records.last.teacher, '教师甲');
    final snapshot = ExamSnapshot(
      records: records,
      fetchedAt: DateTime.utc(2026),
      sourceLabel: '示例学校',
    );
    final encoded = ExamSnapshotCodec.encode(snapshot);
    expect(
      ExamSnapshotCodec.encode(ExamSnapshotCodec.decode(encoded)),
      encoded,
    );
    final invalid = jsonDecode(encoded) as Map<String, dynamic>;
    (invalid['records'] as List).first['name'] = 3;
    expect(
      () => ExamSnapshotCodec.decode(jsonEncode(invalid)),
      throwsFormatException,
    );
  });

  test(
    'semester conflicts and unknown times are rejected or remain unknown',
    () {
      for (final row in [
        {...base, 'xnm': '2025'},
        {...base, 'xqmmc': '3'},
        {...base, 'xqm': '12', 'xqmmc': '第一学期'},
      ]) {
        expect(
          () => parser.parseRecords([row]),
          throwsA(isA<ExamParseException>()),
        );
      }
      final named = parser.parseRecords([
        {...base, 'xqm': '12', 'xqmmc': '2'},
        {...base, 'xqm': '16', 'xqmmc': '3'},
      ]);
      expect(named.map((item) => item.term!.label), [
        '2026-2027 学年 第 2 学期',
        '2026-2027 学年 第 3 学期',
      ]);
      for (final raw in [
        null,
        '待定',
        '2026-02-31(09:00-11:00)',
        '2026-02-01',
        '2026-03-01(09:00-10:00',
        '2026-01-01 11:00-10:00',
        '2026-01-01 09:60-11:00',
        '2026-01-01(09:00-24:00)',
      ]) {
        expect(
          ExamRecord(id: 'a', name: '课', rawTime: raw).phaseAt(DateTime(2030)),
          ExamPhase.unknown,
        );
      }
      final leap = ExamRecord(
        id: 'a',
        name: '课',
        rawTime: '2028-02-29(09:00-11:00)',
      );
      expect(leap.phaseAt(DateTime(2028, 2, 29, 9)), ExamPhase.ongoing);
    },
  );
}
