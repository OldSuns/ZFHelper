import 'package:zf_core/zf_core.dart';
import 'package:zfhelper/data/repositories/academic_source.dart';
import 'package:zfhelper/data/repositories/exam_repository.dart';
import 'package:zfhelper/data/repositories/exam_source.dart';
import 'package:zfhelper/data/storage/academic_account.dart';
import 'package:zfhelper/data/storage/exam_store.dart';

final class MemoryExamStore implements ExamStore {
  MemoryExamStore([ExamLibrary? initial]) : library = initial ?? ExamLibrary();
  ExamLibrary library;
  bool unavailable = false;
  Future<void> Function()? beforeWrite;
  @override
  Future<ExamLibrary> read() async =>
      unavailable ? throw const ExamStorageException('无法读取考试') : library;

  @override
  Future<void> write(ExamLibrary value) async {
    if (unavailable) throw const ExamStorageException('无法保存考试');
    await beforeWrite?.call();
    library = value;
  }

  @override
  Future<void> reset() async {
    library = ExamLibrary();
    unavailable = false;
  }

  @override
  Future<void> close() async {}
}

final class ExamInput implements ExamSource, ExamReadSession {
  ExamInput(this.connectedAccount);
  @override
  final AcademicAccountRecord? connectedAccount;
  @override
  bool isCurrent = true;
  Future<ExamSnapshot> Function()? next;
  @override
  Stream<AcademicAccountChange> get accountChanges => const Stream.empty();
  @override
  ExamReadSession open(AccountScope scope) => scope == connectedAccount?.scope
      ? this
      : throw const LoginFailure(LoginFailureCode.expired, '请先登录');
  @override
  Future<ExamSnapshot> read() => next!();
}

ExamRepository testExamRepository({ExamStore? store, ExamSource? source}) =>
    ExamRepository(
      store: store ?? MemoryExamStore(),
      source: source ?? ExamInput(null),
    );

ExamSnapshot examSnapshot({bool empty = false}) => ExamSnapshot(
  sourceLabel: '示例学校',
  fetchedAt: DateTime(2026, 6, 1),
  records: empty
      ? []
      : [
          ExamRecord(
            id: 'music',
            name: '音乐',
            rawTime: '待定',
            campus: '西区',
            teacher: '示例教师',
          ),
          ExamRecord(
            id: 'math',
            name: '数学',
            rawTime: '2026-06-02(09:00-11:00)',
            location: '教学楼',
            seatNumber: '01',
            term: AcademicTerm.zhengfang(
              startYear: '2025',
              semester: ZhengfangSemester.second,
            ),
            remark: '携带文具',
          ),
          ExamRecord(id: 'art', name: '美术', rawTime: '2026-05-31 12:00-14:00'),
        ],
);
