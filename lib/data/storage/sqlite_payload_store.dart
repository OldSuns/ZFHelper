import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:sqlite3/sqlite3.dart';

/// Configuration for a single-row JSON payload SQLite library store.
///
/// Function fields must be top-level or static so instances can cross isolates.
final class SqlitePayloadSpec<T> {
  const SqlitePayloadSpec({
    required this.label,
    required this.table,
    required this.empty,
    required this.encode,
    required this.decode,
    required this.error,
  });

  final String label;
  final String table;
  final T Function() empty;
  final String Function(T value) encode;
  final T Function(String source) decode;
  final Exception Function(String message) error;

  String get schema =>
      'CREATE TABLE $table (id INTEGER PRIMARY KEY CHECK(id = 1), payload TEXT NOT NULL) STRICT';
}

/// Serialized single-payload SQLite store backed by short-lived isolates.
final class SqlitePayloadStore<T> {
  SqlitePayloadStore({required this.databasePath, required this.spec});

  final Future<String> Function() databasePath;
  final SqlitePayloadSpec<T> spec;
  String? _path;
  bool _closed = false;
  Future<void> _pending = Future.value();

  Future<T> read() async => (await _enqueue(_PayloadOp.read, null)) as T;

  Future<void> write(T value) async {
    await _enqueue(_PayloadOp.write, value);
  }

  Future<void> reset() async {
    await _enqueue(_PayloadOp.reset, null);
  }

  Future<T?> _enqueue(_PayloadOp op, T? value) {
    final activeSpec = spec;
    if (_closed) {
      return Future.error(activeSpec.error('${activeSpec.label}存储已关闭。'));
    }
    final result = Completer<T?>();
    _pending = _pending.then((_) async {
      try {
        try {
          _path ??= await databasePath();
        } on Exception catch (_, stack) {
          Error.throwWithStackTrace(
            activeSpec.error('无法访问应用数据目录，${activeSpec.label}未保存。'),
            stack,
          );
        }
        result.complete(await _runInWorker(_path!, op, value, activeSpec));
      } catch (error, stack) {
        result.completeError(error, stack);
      }
    });
    return result.future;
  }

  Future<void> close() {
    _closed = true;
    return _pending;
  }
}

enum _PayloadOp { read, write, reset }

Future<T?> _runInWorker<T>(
  String path,
  _PayloadOp op,
  T? value,
  SqlitePayloadSpec<T> spec,
) => Isolate.run(() => _execute(path, op, value, spec));

T? _execute<T>(
  String path,
  _PayloadOp op,
  T? value,
  SqlitePayloadSpec<T> spec,
) {
  try {
    if (path.trim().isEmpty || path == ':memory:') {
      throw spec.error('${spec.label}数据库需要有效的持久化文件路径。');
    }
    File(path).parent.createSync(recursive: true);
    if (op == _PayloadOp.reset) {
      for (final suffix in const ['', '-wal', '-shm', '-journal']) {
        final file = File('$path$suffix');
        if (file.existsSync()) file.deleteSync();
      }
    }
    final database = sqlite3.open(path);
    try {
      database.execute('PRAGMA busy_timeout = 5000');
      database.execute('BEGIN IMMEDIATE');
      final tables = database.select(
        "SELECT sql FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
      );
      if (database.userVersion == 0 && tables.isEmpty) {
        database.execute(spec.schema);
        database.userVersion = 1;
      } else if (database.userVersion != 1 ||
          tables.length != 1 ||
          tables.single['sql'] != spec.schema) {
        throw spec.error(
          op == _PayloadOp.reset
              ? '无法重置${spec.label}本地数据，请检查应用数据目录后重试。'
              : '${spec.label}数据库版本或结构无法识别，原文件已保留。',
        );
      }
      T? result;
      if (op == _PayloadOp.read) {
        final rows = database.select(
          'SELECT payload FROM ${spec.table} WHERE id = 1',
        );
        result = rows.isEmpty
            ? spec.empty()
            : spec.decode(rows.single['payload'] as String);
      } else if (op == _PayloadOp.write) {
        database.execute(
          'INSERT INTO ${spec.table} (id, payload) VALUES (1, ?) '
          'ON CONFLICT (id) DO UPDATE SET payload = excluded.payload',
          [spec.encode(value as T)],
        );
      }
      database.execute('COMMIT');
      return result;
    } finally {
      try {
        if (!database.autocommit) database.execute('ROLLBACK');
      } finally {
        database.close();
      }
    }
  } on SqliteException {
    throw spec.error(
      op == _PayloadOp.reset
          ? '无法重置${spec.label}本地数据，请检查应用数据目录后重试。'
          : '${spec.label}本地数据读写失败，原数据已保留。',
    );
  } on FileSystemException {
    throw spec.error(
      op == _PayloadOp.reset
          ? '无法重置${spec.label}本地数据，请检查应用数据目录后重试。'
          : '无法访问${spec.label}数据库，请检查应用数据目录。',
    );
  } on FormatException {
    throw spec.error('本地${spec.label}数据格式无效，原数据已保留。');
  }
}
