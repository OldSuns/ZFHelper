import 'dart:convert';

import '../schedule/academic_term.dart';
import 'exam_record.dart';
import 'exam_snapshot.dart';

abstract final class ExamSnapshotCodec {
  static String encode(ExamSnapshot snapshot) => jsonEncode({
    'version': 1,
    'fetchedAt': snapshot.fetchedAt.toUtc().toIso8601String(),
    'sourceLabel': snapshot.sourceLabel,
    'records': [
      for (final record in snapshot.records)
        {
          'id': record.id,
          'name': record.name,
          'term': record.term == null
              ? null
              : {
                  'yearCode': record.term!.yearCode,
                  'termCode': record.term!.termCode,
                  'label': record.term!.label,
                },
          'rawTime': record.rawTime,
          'campus': record.campus,
          'location': record.location,
          'roomShortName': record.roomShortName,
          'seatNumber': record.seatNumber,
          'examName': record.examName,
          'examNature': record.examNature,
          'examMethod': record.examMethod,
          'assessmentMethod': record.assessmentMethod,
          'courseCode': record.courseCode,
          'teachingClassId': record.teachingClassId,
          'teachingClassName': record.teachingClassName,
          'teachingClassComposition': record.teachingClassComposition,
          'college': record.college,
          'teacher': record.teacher,
          'credits': record.credits,
          'retake': record.retake,
          'deferred': record.deferred,
          'remark': record.remark,
          'details': record.details,
        },
    ],
  });

  static ExamSnapshot decode(String source) {
    try {
      final data = _map(jsonDecode(source));
      final records = data['records'];
      final stamp = _text(data['fetchedAt']);
      final fetchedAt = DateTime.tryParse(stamp);
      if (data['version'] is! int ||
          data['version'] != 1 ||
          records is! List<Object?> ||
          fetchedAt == null ||
          fetchedAt.toIso8601String() != stamp) {
        throw const FormatException('Invalid exam snapshot.');
      }
      return ExamSnapshot(
        records: records.map(_record).toList(),
        fetchedAt: fetchedAt,
        sourceLabel: _text(data['sourceLabel']),
      );
    } on FormatException catch (error) {
      if (error.source != null) {
        throw const FormatException('Invalid exam JSON.');
      }
      rethrow;
    }
  }

  static ExamRecord _record(Object? value) {
    final data = _map(value);
    String? optional(String key) =>
        data[key] == null ? null : _string(data[key]);
    final term = data['term'] == null ? null : _map(data['term']);
    return ExamRecord(
      id: _text(data['id']),
      name: _text(data['name']),
      term: term == null
          ? null
          : AcademicTerm(
              yearCode: _text(term['yearCode']),
              termCode: _text(term['termCode']),
              label: _text(term['label']),
            ),
      rawTime: optional('rawTime'),
      campus: optional('campus'),
      location: optional('location'),
      roomShortName: optional('roomShortName'),
      seatNumber: optional('seatNumber'),
      examName: optional('examName'),
      examNature: optional('examNature'),
      examMethod: optional('examMethod'),
      assessmentMethod: optional('assessmentMethod'),
      courseCode: optional('courseCode'),
      teachingClassId: optional('teachingClassId'),
      teachingClassName: optional('teachingClassName'),
      teachingClassComposition: optional('teachingClassComposition'),
      college: optional('college'),
      teacher: optional('teacher'),
      credits: optional('credits'),
      retake: optional('retake'),
      deferred: optional('deferred'),
      remark: optional('remark'),
      details: _map(data['details'])
          .map((key, item) => MapEntry(key, _string(item))),
    );
  }

  static Map<String, Object?> _map(Object? value) {
    if (value is! Map<String, Object?>) {
      throw const FormatException('Invalid exam data.');
    }
    return value;
  }

  static String _string(Object? value) {
    if (value is! String) {
      throw const FormatException('Invalid exam field.');
    }
    return value;
  }

  static String _text(Object? value) {
    final text = _string(value);
    if (text.trim().isEmpty) {
      throw const FormatException('Invalid exam field.');
    }
    return text;
  }
}
