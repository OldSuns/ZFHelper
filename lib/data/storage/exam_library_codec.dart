import 'package:zf_core/zf_core.dart';

import 'academic_library_codec.dart';
import 'exam_store.dart';

abstract final class ExamLibraryCodec {
  static String encode(ExamLibrary library) => AcademicLibraryCodec.encode(
    selectedAccount: library.selectedAccount,
    accounts: library.accounts,
    accountOf: (item) => item.account,
    termKeyOf: (item) => item.selectedTermKey,
    snapshotOf: (item) => item.snapshot,
    encodeSnapshot: ExamSnapshotCodec.encode,
  );

  static ExamLibrary decode(String source) {
    final decoded = AcademicLibraryCodec.decode(
      source,
      decodeSnapshot: ExamSnapshotCodec.decode,
      buildAccount: (account, snapshot, selectedTermKey) => StoredExamAccount(
        account: account,
        snapshot: snapshot,
        selectedTermKey: selectedTermKey,
      ),
    );
    return ExamLibrary(
      accounts: decoded.accounts,
      selectedAccount: decoded.selected,
    );
  }
}
