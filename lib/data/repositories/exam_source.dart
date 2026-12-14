import 'package:zf_core/zf_core.dart';

import '../storage/academic_account.dart';
import 'academic_source.dart';

abstract interface class ExamReadSession {
  bool get isCurrent;
  Future<ExamSnapshot> read();
}

abstract interface class ExamSource {
  AcademicAccountRecord? get connectedAccount;
  Stream<AcademicAccountChange> get accountChanges;
  ExamReadSession open(AccountScope scope);
}

final class AuthenticatedExamSource implements ExamSource {
  AuthenticatedExamSource({required AuthRepository auth, required this._clock})
    : _source = AuthenticatedAcademicSource(auth: auth);
  final AuthenticatedAcademicSource _source;
  final DateTime Function() _clock;

  @override
  AcademicAccountRecord? get connectedAccount => _source.connectedAccount;
  @override
  Stream<AcademicAccountChange> get accountChanges => _source.accountChanges;
  @override
  ExamReadSession open(AccountScope scope) =>
      _AuthenticatedExamRead(_source.open(scope), _clock);
}

final class _AuthenticatedExamRead implements ExamReadSession {
  _AuthenticatedExamRead(this._session, this._clock);
  final AcademicReadSession _session;
  final DateTime Function() _clock;
  @override
  bool get isCurrent => _session.isCurrent;
  @override
  Future<ExamSnapshot> read() => _session.read(
    (client) => ZhengfangExamGateway(
      profile: _session.profile,
      client: client,
      clock: _clock,
      studentId: _session.studentId,
    ).readExams(),
  );
}
