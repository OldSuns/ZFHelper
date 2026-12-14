import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:zf_core/zf_core.dart';

import '../../../../data/repositories/grade_repository.dart';
import '../../../../data/storage/grade_store.dart';

enum GradeSort {
  schoolOrder,
  scoreDescending,
  creditDescending,
  gradePointDescending,
  name,
}

enum GradeFilter { all, nonNumeric, retakes, failed }

final class GradesViewModel extends ChangeNotifier {
  GradesViewModel({required GradeRepository repository})
    : _repository = repository,
      _data = repository.state {
    _subscription = repository.changes.listen(_onData);
  }

  static final _retakePattern = RegExp('补考|重修|重考');

  final GradeRepository _repository;
  late final StreamSubscription<GradeRepositoryState> _subscription;
  GradeRepositoryState _data;
  String _query = '';
  GradeSort _sort = GradeSort.schoolOrder;
  GradeFilter _filter = GradeFilter.all;
  bool _selectedAllTerms = false;
  bool _committedAllTerms = false;
  bool _pendingAllTerms = false;
  bool _pendingNonNullTerm = false;
  int _termSelectionEpoch = 0;
  int _accountEpoch = 0;
  bool _disposed = false;
  List<GradeRecord>? _visible;
  GradeSummary? _summary;

  GradeRepositoryState get data => _data;
  StoredGradeAccount? get account => data.account;
  GradeSnapshot? get snapshot => data.snapshot;
  String get query => _query;
  GradeSort get sort => _sort;
  GradeFilter get filter => _filter;
  String? get selectedTermKey {
    final stored = account?.selectedTermKey;
    if (stored != null) return stored;
    if (_selectedAllTerms) return null;
    return terms.firstOrNull?.key;
  }

  bool get canRefresh =>
      account != null && _repository.canRefresh(account!.account.scope);
  bool get hasUnassignedTerms =>
      snapshot?.records.any((record) => record.term == null) ?? false;

  List<GradeTermGroup> get terms => snapshot?.terms ?? const [];

  String get termLabel {
    final key = selectedTermKey;
    if (key == null) return '全部学期';
    if (key == unassignedGradeTermKey) return '未标注学期';
    return terms.where((term) => term.key == key).firstOrNull?.label ?? '全部学期';
  }

  List<GradeRecord> get visibleRecords {
    if (_visible case final cached?) return cached;
    final records = snapshot?.records;
    if (records == null || records.isEmpty) return _visible = const [];
    final needle = _query.trim().toLowerCase();
    final activeTerm = selectedTermKey;
    final matched = <(int, GradeRecord)>[];
    for (var i = 0; i < records.length; i++) {
      final record = records[i];
      if (activeTerm != null && record.termKey != activeTerm) continue;
      if (!_matchesFilter(record)) continue;
      if (needle.isNotEmpty && !_matchesQuery(record, needle)) continue;
      matched.add((i, record));
    }
    if (_sort != GradeSort.schoolOrder && matched.length > 1) {
      matched.sort((a, b) {
        final comparison = switch (_sort) {
          GradeSort.schoolOrder => 0,
          GradeSort.name => a.$2.name.compareTo(b.$2.name),
          GradeSort.scoreDescending => _compareNumber(
            a.$2.numericScore,
            b.$2.numericScore,
          ),
          GradeSort.creditDescending => _compareNumber(
            a.$2.creditValue,
            b.$2.creditValue,
          ),
          GradeSort.gradePointDescending => _compareNumber(
            a.$2.gradePointValue,
            b.$2.gradePointValue,
          ),
        };
        return comparison == 0 ? a.$1.compareTo(b.$1) : comparison;
      });
    }
    return _visible = List.unmodifiable([
      for (final entry in matched) entry.$2,
    ]);
  }

  GradeSummary get summary => _summary ??= GradeSummary(visibleRecords);

  bool _matchesQuery(GradeRecord r, String needle) =>
      r.name.toLowerCase().contains(needle) ||
      (r.courseCode?.toLowerCase().contains(needle) ?? false) ||
      (r.teacher?.toLowerCase().contains(needle) ?? false) ||
      (r.courseNature?.toLowerCase().contains(needle) ?? false) ||
      (r.courseCategory?.toLowerCase().contains(needle) ?? false) ||
      (r.college?.toLowerCase().contains(needle) ?? false);

  bool _matchesFilter(GradeRecord record) => switch (_filter) {
    GradeFilter.all => true,
    GradeFilter.nonNumeric => record.numericScore == null,
    GradeFilter.failed => record.passed == false,
    GradeFilter.retakes =>
      const {
            '1',
            '是',
            'true',
            'yes',
          }.contains(record.retake?.trim().toLowerCase()) ||
          _retakePattern.hasMatch(
            '${record.retake ?? ''} ${record.examNature ?? ''}',
          ),
  };

  void _invalidateView() {
    _visible = null;
    _summary = null;
  }

  static int _compareNumber(double? a, double? b) {
    if (a == null) return b == null ? 0 : 1;
    if (b == null) return -1;
    return b.compareTo(a);
  }

  void setQuery(String value) {
    if (_query == value) return;
    _query = value;
    _invalidateView();
    notifyListeners();
  }

  void setSort(GradeSort value) {
    if (_sort == value) return;
    _sort = value;
    _invalidateView();
    notifyListeners();
  }

  void setFilter(GradeFilter value) {
    if (_filter == value) return;
    _filter = value;
    _invalidateView();
    notifyListeners();
  }

  Future<void> initialize() => _repository.initialize();
  Future<bool> refresh() => _repository.refresh();
  Future<bool> selectTerm(String? key) async {
    final scope = account?.account.scope;
    final epoch = ++_termSelectionEpoch;
    final accountEpoch = _accountEpoch;
    if (key == null) {
      final mustPersist =
          account?.selectedTermKey != null ||
          _pendingNonNullTerm ||
          _pendingAllTerms;
      final changed = !_selectedAllTerms || account?.selectedTermKey != null;
      _selectedAllTerms = true;
      _pendingNonNullTerm = false;
      _invalidateView();
      if (mustPersist) {
        _pendingAllTerms = true;
        final updated = await _repository.selectTerm(null);
        if (_disposed) return updated;
        final sameAccount =
            accountEpoch == _accountEpoch && account?.account.scope == scope;
        if (updated && sameAccount) _committedAllTerms = true;
        if (epoch == _termSelectionEpoch) {
          _pendingAllTerms = false;
          if (!updated && sameAccount) {
            _selectedAllTerms = account?.selectedTermKey != null
                ? false
                : _committedAllTerms;
            _invalidateView();
            notifyListeners();
          }
        }
        return updated;
      }
      _pendingAllTerms = false;
      _committedAllTerms = true;
      if (changed) notifyListeners();
      return true;
    }
    _pendingAllTerms = false;
    _pendingNonNullTerm = true;
    _selectedAllTerms = false;
    _invalidateView();
    final updated = await _repository.selectTerm(key);
    if (_disposed) return updated;
    final sameAccount =
        accountEpoch == _accountEpoch && account?.account.scope == scope;
    if (updated && sameAccount) _committedAllTerms = false;
    if (epoch == _termSelectionEpoch) {
      _pendingNonNullTerm = false;
      if (!updated && sameAccount) {
        _selectedAllTerms = account?.selectedTermKey != null
            ? false
            : _committedAllTerms;
        _invalidateView();
        notifyListeners();
      }
    }
    return updated;
  }

  Future<bool> selectAccount(AccountScope scope) =>
      _repository.selectAccount(scope);
  Future<bool> clearCurrentCache() => _repository.clearCurrentCache();
  Future<void> retryLocalLoad() => _repository.retryLocalLoad();
  void dismissFailure() => _repository.dismissFailure();

  void _onData(GradeRepositoryState next) {
    if (_data.library.selectedAccount != next.library.selectedAccount ||
        next.snapshot == null) {
      _query = '';
      _filter = GradeFilter.all;
      _sort = GradeSort.schoolOrder;
      _selectedAllTerms = false;
      _committedAllTerms = false;
      _pendingAllTerms = false;
      _pendingNonNullTerm = false;
      _termSelectionEpoch++;
      _accountEpoch++;
    } else if (next.account?.selectedTermKey != null && !_pendingAllTerms) {
      _selectedAllTerms = false;
      _committedAllTerms = false;
    }
    _data = next;
    _invalidateView();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
