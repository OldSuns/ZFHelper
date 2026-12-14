import 'exam_library_codec.dart';
import 'exam_store.dart';
import 'sqlite_payload_store.dart';

/// One atomic exam library in an application-private SQLite file.
final class SqliteExamStore implements ExamStore {
  SqliteExamStore({required Future<String> Function() databasePath})
    : _store = SqlitePayloadStore(databasePath: databasePath, spec: _spec);

  final SqlitePayloadStore<ExamLibrary> _store;

  static const _spec = SqlitePayloadSpec<ExamLibrary>(
    label: '考试',
    table: 'exam_library',
    empty: _empty,
    encode: ExamLibraryCodec.encode,
    decode: ExamLibraryCodec.decode,
    error: _error,
  );

  static ExamLibrary _empty() => ExamLibrary();
  static Exception _error(String message) => ExamStorageException(message);

  @override
  Future<ExamLibrary> read() => _store.read();

  @override
  Future<void> write(ExamLibrary library) => _store.write(library);

  @override
  Future<void> reset() => _store.reset();

  @override
  Future<void> close() => _store.close();
}
