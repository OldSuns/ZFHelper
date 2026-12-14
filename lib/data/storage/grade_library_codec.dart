import 'package:zf_core/zf_core.dart';

import 'academic_library_codec.dart';
import 'grade_store.dart';

abstract final class GradeLibraryCodec {
  static String encode(GradeLibrary library) => AcademicLibraryCodec.encode(
    selectedAccount: library.selectedAccount,
    accounts: library.accounts,
    accountOf: (item) => item.account,
    termKeyOf: (item) => item.selectedTermKey,
    snapshotOf: (item) => item.snapshot,
    encodeSnapshot: GradeSnapshotCodec.encode,
  );

  static GradeLibrary decode(String source) {
    final decoded = AcademicLibraryCodec.decode(
      source,
      decodeSnapshot: GradeSnapshotCodec.decode,
      buildAccount: (account, snapshot, selectedTermKey) => StoredGradeAccount(
        account: account,
        snapshot: snapshot,
        selectedTermKey: selectedTermKey,
      ),
    );
    return GradeLibrary(
      accounts: decoded.accounts,
      selectedAccount: decoded.selected,
    );
  }
}
