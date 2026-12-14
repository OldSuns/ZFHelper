import '../schedule/academic_term.dart';

enum ExamPhase { upcoming, ongoing, ended, unknown }

final class ExamTimeRange {
  const ExamTimeRange._(this.startAt, this.endAt);
  final DateTime startAt;
  final DateTime endAt;

  static final _pattern = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})(\(| )(\d{2}):(\d{2})-(\d{2}):(\d{2})(\)?)$',
  );

  static ExamTimeRange? tryParse(String? raw) {
    if (raw == null) return null;
    final match = _pattern.firstMatch(raw);
    if (match == null || (match[4] == '(') != (match[9] == ')')) return null;
    int number(int index) => int.parse(match[index]!);
    final year = number(1);
    final month = number(2);
    final day = number(3);
    DateTime? time(int index) {
      final hour = number(index);
      final minute = number(index + 1);
      final value = DateTime(year, month, day, hour, minute);
      if (year == 0 ||
          value.year != year ||
          value.month != month ||
          value.day != day ||
          value.hour != hour ||
          value.minute != minute) {
        return null;
      }
      return value;
    }

    final start = time(5);
    final end = time(7);
    if (start == null || end == null || !end.isAfter(start)) return null;
    return ExamTimeRange._(start, end);
  }
}

const unassignedExamTermKey = 'unassigned';

final class ExamRecord {
  ExamRecord({
    required this.id,
    required this.name,
    this.term,
    this.rawTime,
    this.campus,
    this.location,
    this.roomShortName,
    this.seatNumber,
    this.examName,
    this.examNature,
    this.examMethod,
    this.assessmentMethod,
    this.courseCode,
    this.teachingClassId,
    this.teachingClassName,
    this.teachingClassComposition,
    this.college,
    this.teacher,
    this.credits,
    this.retake,
    this.deferred,
    this.remark,
    Map<String, String> details = const {},
  }) : timeRange = ExamTimeRange.tryParse(rawTime),
       details = Map.unmodifiable(details) {
    if (id.trim().isEmpty || name.trim().isEmpty) {
      throw const FormatException('Invalid exam identity.');
    }
  }

  final String id;
  final String name;
  final AcademicTerm? term;
  final String? rawTime;
  final ExamTimeRange? timeRange;
  final String? campus, location, roomShortName, seatNumber;
  final String? examName, examNature, examMethod, assessmentMethod;
  final String? courseCode,
      teachingClassId,
      teachingClassName,
      teachingClassComposition;
  final String? college, teacher, credits, retake, deferred, remark;
  final Map<String, String> details;

  String get termKey => term?.key ?? unassignedExamTermKey;

  ExamPhase phaseAt(DateTime now) {
    final range = timeRange;
    if (range == null) return ExamPhase.unknown;
    if (now.isBefore(range.startAt)) return ExamPhase.upcoming;
    return now.isBefore(range.endAt) ? ExamPhase.ongoing : ExamPhase.ended;
  }
}
