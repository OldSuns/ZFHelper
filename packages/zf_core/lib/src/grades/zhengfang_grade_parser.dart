import '../academic/zhengfang_json_query.dart';
import '../schedule/academic_term.dart';
import 'grade_parse_exception.dart';
import 'grade_record.dart';
import 'grade_term_group.dart';

/// One verified page; pagination metadata is separate from grade values.
final class GradeQueryPage {
  GradeQueryPage({
    required List<Map<String, Object?>> rows,
    this.totalRecords,
    this.studentId,
  }) : rows = List.unmodifiable(rows.map(Map<String, Object?>.unmodifiable));

  final List<Map<String, Object?>> rows;
  final int? totalRecords;
  final String? studentId;

  String get fingerprint => ZhengfangJsonQuery.fingerprint(rows);
}

/// Parses the new-Zhengfang grade query used by zhengfang-apk v1.0.76.
final class ZhengfangGradeParser {
  const ZhengfangGradeParser();

  static Exception fail(
    ZhengfangQueryErrorKind kind,
    String message, {
    String? field,
    int? recordIndex,
  }) => GradeParseException(
    switch (kind) {
      ZhengfangQueryErrorKind.invalidResponse => GradeParseCode.invalidResponse,
      ZhengfangQueryErrorKind.invalidValue => GradeParseCode.invalidValue,
      ZhengfangQueryErrorKind.schoolRejected => GradeParseCode.schoolRejected,
      ZhengfangQueryErrorKind.identityMismatch =>
        GradeParseCode.identityMismatch,
    },
    message,
    field: field,
    recordIndex: recordIndex,
  );

  GradeQueryPage parsePage(String source, {String? expectedStudentId}) {
    final page = ZhengfangJsonQuery.parseEnvelope(
      source,
      subject: '成绩',
      fail: fail,
      expectedStudentId: expectedStudentId,
      rejectionMessage: (message) =>
          message != null && RegExp(r'评教|教学评价').hasMatch(message)
          ? '学校要求完成教学评价后才能查询成绩，请先到教务页面处理'
          : '学校未接受本次成绩查询，请在教务页面查看原因',
    );
    return GradeQueryPage(
      rows: page.rows.map((row) => row.values).toList(),
      totalRecords: _totalRecords(page.envelopes.firstOrNull),
      studentId: page.studentId,
    );
  }

  List<GradeRecord> parseRecords(List<Map<String, Object?>> rows) {
    final occurrences = <String, int>{};
    final records = <GradeRecord>[];
    for (var index = 0; index < rows.length; index++) {
      final row = ZhengfangJsonRow(
        rows[index],
        index: index,
        fail: fail,
        invalidStructureMessage: '学校返回的成绩记录结构无法识别',
        duplicateFieldMessage: '学校返回了重复且内容矛盾的成绩字段',
        invalidFieldTypeMessage: '学校成绩字段的类型无法识别',
      );
      final name = row.text(const ['kc_mc', 'kcmc', 'coursename']);
      if (name == null) {
        throw GradeParseException(
          GradeParseCode.missingField,
          '一条成绩缺少课程名称，未保存不完整的查询结果',
          field: 'kcmc',
          recordIndex: index,
        );
      }
      final term = _term(row);
      final courseCode = row.text(const ['kch', 'kch_id']);
      final sectionId = row.text(const ['jxb_id', 'jx0404id']);
      final examNature = row.text(const ['ksxzmc', 'ksxz']);
      final retake = row.text(const [
        'sfcxmc',
        'cxbj',
        'sfcx',
      ], allowBoolean: true);
      final identity = [
        term?.yearCode,
        term?.termCode,
        courseCode,
        sectionId,
        name,
        examNature,
        retake,
      ].map((part) => '${part?.length ?? 0}:${part ?? ''}').join();
      final occurrence = occurrences.update(
        identity,
        (n) => n + 1,
        ifAbsent: () => 0,
      );
      final details = <String, String>{};
      for (final field in _detailFields.entries) {
        final value = row.text(field.value, allowBoolean: true);
        if (value != null) details[field.key] = value;
      }
      if (term == null) {
        final year = row.text(const ['xnm', 'xn', 'xnmc']);
        final semester = row.text(const [
          'xqm',
          'xq',
          'xqmc',
          'xnxqid',
          'xnxq01id',
          'xnxq',
        ]);
        if (year != null) details['学年'] = year;
        if (semester != null) details['学期'] = semester;
      }
      records.add(
        GradeRecord(
          id: 'grade:$identity#$occurrence',
          name: name,
          term: term,
          score: row.text(const ['zcjstr', 'cj', 'zcj']),
          credits: row.text(const ['xf']),
          gradePoint: row.text(const ['jd']),
          courseCode: courseCode,
          teachingClassId: sectionId,
          courseNature: row.text(const ['kcxzmc', 'kcxz', 'kcsx']),
          courseCategory: row.text(const ['kclbmc', 'kclb']),
          examNature: examNature,
          assessmentMethod: row.text(const [
            'ksfsmc',
            'ksfs',
            'khfsmc',
            'khfs',
          ]),
          gradeStatus: row.text(const ['cjbs', 'cjzt']),
          retake: retake,
          college: row.text(const ['kkbmmc', 'ksdw', 'jgmc']),
          teacher: row.text(const ['jsxm', 'jsmc']),
          passed: _passed(row),
          details: details,
        ),
      );
    }
    return List.unmodifiable(records);
  }
}

AcademicTerm? _term(ZhengfangJsonRow row) {
  final rawYear = row.text(const ['xnm']);
  final yearName = row.text(const ['xnmc', 'xn']);
  final rawSemester = row.text(const ['xqm']);
  final semesterAlias = row.text(const ['xq']);
  final semesterName = row.text(const ['xqmc']);
  final combined = row.text(const ['xnxqid', 'xnxq01id', 'xnxq', 'term']);
  final match = combined == null
      ? null
      : RegExp(r'^(\d{4})[-–—/](\d{4})[-–—/]([123])$').firstMatch(combined);
  final combinedYear = match?.group(1);
  final combinedSemester = match?.group(3);
  final combinedIdentity = combinedSemester == null
      ? null
      : gradeSemester(combinedSemester);
  final year = rawYear ?? gradeYearCode(yearName) ?? combinedYear;
  final semester =
      rawSemester ?? semesterAlias ?? combinedIdentity?.code ?? semesterName;
  final years = [
    rawYear,
    yearName,
    combinedYear,
  ].nonNulls.map(gradeYearCode).nonNulls.toSet();
  final semesters = <ZhengfangSemester>{
    if (rawSemester != null) ?gradeSemester(rawSemester, zhengfangCode: true),
    if (semesterAlias != null) ?gradeSemester(semesterAlias),
    ?combinedIdentity,
    if (semesterName != null) ?gradeNamedSemester(semesterName),
  };
  if (years.length > 1 || semesters.length > 1) {
    throw GradeParseException(
      GradeParseCode.invalidValue,
      '同一条成绩的学年或学期字段相互矛盾',
      field: 'xnm/xqm',
      recordIndex: row.index,
    );
  }
  if (year == null || semester == null) return null;
  final startYear = int.tryParse(year);
  final yearLabel =
      yearName ??
      (startYear != null && year.length == 4
          ? '$startYear–${startYear + 1}'
          : year);
  final semesterLabel =
      semesterName ??
      gradeSemester(
        semester,
        zhengfangCode: rawSemester != null || combinedSemester != null,
      )?.label ??
      '学期 $semester';
  return AcademicTerm(
    yearCode: year,
    termCode: semester,
    label:
        '${yearLabel.endsWith('学年') ? yearLabel : '$yearLabel 学年'} $semesterLabel',
  );
}

bool? _passed(ZhengfangJsonRow row) =>
    switch (row.text(const ['sfjg'], allowBoolean: true)?.toLowerCase()) {
      '1' || 'true' || '是' || '及格' || '合格' || '通过' => true,
      '0' || 'false' || '否' || '不及格' || '不合格' || '未通过' => false,
      _ => null,
    };

int? _totalRecords(ZhengfangJsonRow? root) {
  if (root == null) return null;
  // zhengfang-apk reads the first numeric count on the response root. Other
  // pagination fields and queryModel may contain unrelated framework defaults.
  for (final key in const ['count', 'totalcount', 'totalresult', 'records']) {
    final source = root.value(key);
    final int? value = source is int
        ? source
        : source is num &&
              source.isFinite &&
              source == source.truncateToDouble()
        ? source.toInt()
        : source is String
        ? int.tryParse(source.trim())
        : null;
    if (value == null) continue;
    if (value < 0) {
      throw GradeParseException(
        GradeParseCode.invalidValue,
        '学校返回了无效的成绩总记录数',
        field: key,
        recordIndex: root.index,
      );
    }
    return value;
  }
  return null;
}

const _detailFields = <String, List<String>>{
  '平时成绩': ['pscj'],
  '期中成绩': ['qzcj'],
  '期末成绩': ['qmcj'],
  '实验成绩': ['sycj'],
  '实践成绩': ['sjcj'],
  '补考成绩': ['bkcj'],
  '重修成绩': ['cxcj'],
  '学分绩点': ['xfjd'],
  '学时': ['zxs', 'xs'],
  '教学班': ['jxbmc'],
  '备注': ['bz', 'cjbz'],
  '是否通过': ['sfjg'],
  '成绩分项': ['xmblmc'],
  '分项成绩': ['xmcj'],
  '分项占比（%）': ['xmbl'],
};
