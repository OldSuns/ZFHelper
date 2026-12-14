import 'exam_record.dart';

final class ExamTermGroup {
  const ExamTermGroup(this.key, this.label);
  final String key;
  final String label;
}

final class ExamSnapshot {
  ExamSnapshot({
    required List<ExamRecord> records,
    required this.fetchedAt,
    required this.sourceLabel,
  }) : records = List.unmodifiable(records) {
    if (sourceLabel.trim().isEmpty ||
        records.map((record) => record.id).toSet().length != records.length) {
      throw const FormatException('Invalid exam snapshot.');
    }
  }

  final List<ExamRecord> records;
  final DateTime fetchedAt;
  final String sourceLabel;
  late final List<ExamTermGroup> terms = List.unmodifiable(
    {
      for (final record in records)
        record.termKey: ExamTermGroup(
          record.termKey,
          record.term?.label ?? '未标明学期',
        ),
    }.values,
  );

  String? resolveTermKey(String key) =>
      terms.any((term) => term.key == key) ? key : null;
}
