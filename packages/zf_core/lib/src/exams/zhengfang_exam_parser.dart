import '../academic/zhengfang_json_query.dart';
import '../schedule/academic_term.dart';
import 'exam_parse_exception.dart';
import 'exam_record.dart';

final class ExamQueryPage {
  ExamQueryPage({
    required List<Map<String, Object?>> rows,
    this.totalRecords,
    this.totalPages,
    this.studentId,
  }) : rows = List.unmodifiable(rows.map(Map<String, Object?>.unmodifiable));
  final List<Map<String, Object?>> rows;
  final int? totalRecords;
  final int? totalPages;
  final String? studentId;
  String get fingerprint => ZhengfangJsonQuery.fingerprint(rows);
}

final class ZhengfangExamParser {
  const ZhengfangExamParser();

  static Exception fail(
    ZhengfangQueryErrorKind kind,
    String message, {
    String? field,
    int? recordIndex,
  }) => ExamParseException(
    switch (kind) {
      ZhengfangQueryErrorKind.invalidResponse => ExamParseCode.invalidResponse,
      ZhengfangQueryErrorKind.invalidValue => ExamParseCode.invalidValue,
      ZhengfangQueryErrorKind.schoolRejected => ExamParseCode.schoolRejected,
      ZhengfangQueryErrorKind.identityMismatch =>
        ExamParseCode.identityMismatch,
    },
    message,
    field: field,
    recordIndex: recordIndex,
  );

  ExamQueryPage parsePage(String source, {String? expectedStudentId}) {
    final page = ZhengfangJsonQuery.parseEnvelope(
      source,
      subject: '考试',
      fail: fail,
      expectedStudentId: expectedStudentId,
    );
    int? total(List<String> keys) {
      int? result;
      for (final row in page.envelopes) {
        for (final key in keys) {
          final raw = row.value(key);
          if (raw == null || raw == '') continue;
          final count =
              raw is num && raw.isFinite && raw == raw.truncateToDouble()
              ? raw.toInt()
              : int.tryParse(raw.toString().trim(), radix: 10);
          if (count == null ||
              count < 0 ||
              (result != null && count != result)) {
            throw ExamParseException(
              ExamParseCode.invalidValue,
              '学校返回的考试分页信息异常',
              field: key,
            );
          }
          result = count;
        }
      }
      return result;
    }

    return ExamQueryPage(
      rows: page.rows.map((row) => row.values).toList(),
      totalRecords: total(const [
        'count',
        'totalcount',
        'totalresult',
        'records',
      ]),
      totalPages: total(const ['totalpage', 'totalpages']),
      studentId: page.studentId,
    );
  }

  List<ExamRecord> parseRecords(List<Map<String, Object?>> rows) {
    final occurrences = <String, int>{};
    final records = <ExamRecord>[];
    for (final (index, value) in rows.indexed) {
      final row = ZhengfangJsonRow(
        value,
        index: index,
        fail: fail,
        invalidStructureMessage: '学校返回的考试数据结构无法识别',
        duplicateFieldMessage: '考试字段相互矛盾',
        invalidFieldTypeMessage: '考试字段类型无法识别',
      );
      final name = row.text(const ['kcmc', 'kskcmc', 'kc_mc']);
      if (name == null) {
        throw ExamParseException(
          ExamParseCode.missingField,
          '学校返回的考试缺少课程名',
          field: 'kcmc',
          recordIndex: index,
        );
      }
      final term = _term(row);
      final code = row.text(const ['kch', 'kch_id']);
      final classId = row.text(const ['jxb_id', 'jx0404id']);
      final exam = row.text(const ['ksmc', 'ksccmc']);
      final nature = row.text(const ['ksxzmc', 'ksxz']);
      final time = row.text(const ['kssj', 'ksrq', 'kssjms']);
      final location = row.text(const ['cdmc', 'js_mc', 'ksdd']);
      final seat = row.text(const ['zwh', 'zwh_mc']);
      final session = row.text(const ['ksccmc']);
      final identity = [
        term?.key,
        code,
        classId,
        name,
        exam,
        session,
        nature,
        time,
        location,
        seat,
      ].map((part) => '${part?.length ?? 0}:${part ?? ''}').join();
      final occurrence = occurrences.update(
        identity,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
      records.add(
        ExamRecord(
          id: 'exam:$identity#$occurrence',
          name: name,
          term: term,
          rawTime: time,
          campus: row.text(const ['cdxqmc', 'ksxq', 'xqmc']),
          location: location,
          roomShortName: row.text(const ['cdjc']),
          seatNumber: seat,
          examName: exam,
          examNature: nature,
          examMethod: row.text(const ['ksfsmc', 'ksfs']),
          assessmentMethod: row.text(const ['khfsmc', 'khfs']),
          courseCode: code,
          teachingClassId: classId,
          teachingClassName: row.text(const ['jxbmc']),
          teachingClassComposition: row.text(const ['jxbzc']),
          college: row.text(const ['kkxy', 'kkbmmc', 'jgmc']),
          teacher: row.text(const ['jsxm', 'jsmc', 'jsxx']),
          credits: row.text(const ['xf']),
          retake: row.text(const [
            'cxbj',
            'sfcxmc',
            'sfcx',
          ], allowBoolean: true),
          deferred: row.text(const ['zxbj'], allowBoolean: true),
          remark: row.text(const ['ksbz', 'bz']),
          details: {if (session != null && session != exam) '考试场次': session},
        ),
      );
    }
    return records;
  }
}

AcademicTerm? _term(ZhengfangJsonRow row) {
  final yearCode = row.text(const ['xnm']);
  final yearName = row.text(const ['xnmc', 'xn']);
  final semesterCode = row.text(const ['xqm']);
  final semesterName = row.text(const ['xqmmc']);
  final startYears = [yearCode, yearName].nonNulls
      .map((value) => _academicYear.firstMatch(value)?.group(1))
      .nonNulls
      .toSet();
  final coded = ZhengfangSemester.values
      .where((item) => item.code == semesterCode)
      .firstOrNull;
  final named = switch (semesterName?.replaceAll(' ', '')) {
    '1' || '第1学期' || '第一学期' => ZhengfangSemester.first,
    '2' || '第2学期' || '第二学期' => ZhengfangSemester.second,
    '3' || '第3学期' || '第三学期' || '小学期' || '夏季学期' => ZhengfangSemester.third,
    _ => null,
  };
  if (startYears.length > 1 ||
      (coded != null && named != null && coded != named)) {
    throw ExamParseException(
      ExamParseCode.invalidValue,
      '同一条考试的学年或学期字段相互矛盾',
      field: 'xnm/xqm',
      recordIndex: row.index,
    );
  }
  final year = yearCode ?? startYears.firstOrNull ?? yearName;
  final semester = semesterCode ?? named?.code ?? semesterName;
  if (year == null || semester == null) return null;
  final start = int.tryParse(year);
  final yearLabel =
      yearName ??
      (start != null && year.length == 4 ? '$start–${start + 1}' : year);
  final semesterLabel = switch (semesterName) {
    '1' || '2' || '3' => '第 $semesterName 学期',
    null => coded == null ? '学期 $semester' : '第 ${coded.index + 1} 学期',
    _ => semesterName,
  };
  return AcademicTerm(
    yearCode: year,
    termCode: semester,
    label:
        '${yearLabel.endsWith('学年') ? yearLabel : '$yearLabel 学年'} $semesterLabel',
  );
}

final _academicYear = RegExp(r'^(\d{4})(?:\s*[-–—/]\s*\d{4})?(?:\s*学年)?$');
