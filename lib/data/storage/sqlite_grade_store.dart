import 'grade_library_codec.dart';
import 'grade_store.dart';
import 'sqlite_payload_store.dart';

/// One atomic grade library in an application-private SQLite file.
final class SqliteGradeStore implements GradeStore {
  SqliteGradeStore({required Future<String> Function() databasePath})
    : _store = SqlitePayloadStore(databasePath: databasePath, spec: _spec);

  final SqlitePayloadStore<GradeLibrary> _store;

  static const _spec = SqlitePayloadSpec<GradeLibrary>(
    label: '成绩',
    table: 'grade_library',
    empty: _empty,
    encode: GradeLibraryCodec.encode,
    decode: GradeLibraryCodec.decode,
    error: _error,
  );

  static GradeLibrary _empty() => GradeLibrary();
  static Exception _error(String message) => GradeStorageException(message);

  @override
  Future<GradeLibrary> read() => _store.read();

  @override
  Future<void> write(GradeLibrary library) => _store.write(library);

  @override
  Future<void> close() => _store.close();
}
