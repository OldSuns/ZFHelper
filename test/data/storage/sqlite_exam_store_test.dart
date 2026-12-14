import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:zfhelper/data/storage/exam_store.dart';
import 'package:zfhelper/data/storage/sqlite_exam_store.dart';

import '../../support/exam_fixtures.dart';
import '../../support/grade_fakes.dart';

void main() {
  test(
    'reopens saved exams and rejects corruption without replacing it',
    () async {
      final dir = await Directory.systemTemp.createTemp('zf-exams-');
      final path = dir.uri.resolve('exams.sqlite3').toFilePath();
      final account = gradeAccount(), snapshot = examSnapshot();
      final store = SqliteExamStore(databasePath: () async => path);
      await store.write(
        ExamLibrary(
          accounts: [
            StoredExamAccount(
              account: account,
              snapshot: snapshot,
              selectedTermKey: snapshot.records[1].termKey,
            ),
          ],
          selectedAccount: account.scope,
        ),
      );
      await store.close();
      final reopened = SqliteExamStore(databasePath: () async => path);
      expect(
        (await reopened.read()).accounts.single.snapshot!.records,
        hasLength(3),
      );
      await reopened.close();
      final db = sqlite3.open(path);
      db.execute("UPDATE exam_library SET payload = 'broken'");
      db.close();
      final damaged = SqliteExamStore(databasePath: () async => path);
      await expectLater(damaged.read(), throwsA(isA<ExamStorageException>()));
      await damaged.close();
      final verify = sqlite3.open(path);
      expect(
        verify.select('SELECT payload FROM exam_library').single['payload'],
        'broken',
      );
      verify.close();
      await dir.delete(recursive: true);
    },
  );
}
