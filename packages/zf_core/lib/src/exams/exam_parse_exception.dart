enum ExamParseCode {
  invalidResponse,
  incompleteResponse,
  missingField,
  invalidValue,
  schoolRejected,
  identityMismatch,
}

final class ExamParseException extends FormatException {
  const ExamParseException(
    this.code,
    super.message, {
    this.field,
    this.recordIndex,
  });
  final ExamParseCode code;
  final String? field;
  final int? recordIndex;
}
