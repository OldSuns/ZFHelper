import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:zf_core/zf_core.dart';

import '../../../../app/app_configuration.dart';
import '../../../../data/repositories/exam_repository.dart';
import '../../../../data/storage/exam_store.dart';

enum ExamSort { schoolOrder, time }

enum ExamFilter { all, upcoming, ended }

typedef PreferredExamTermResolver = AcademicTerm? Function(AccountScope scope);

final class ExamsViewModel extends ChangeNotifier {
  ExamsViewModel({
    required ExamRepository repository,
    required AppClock clock,
    PreferredExamTermResolver? preferredTerm,
    Stream<Object?>? preferredTermChanges,
  }) : _repository = repository,
       _clock = clock,
       _resolvePreferredTerm = preferredTerm,
       _now = clock(),
       _data = repository.state {
    _subscription = repository.changes.listen(_onData);
    _preferredSubscription = preferredTermChanges?.listen(
      (_) => _onPreferredTermChanged(),
    );
    _scheduleClock();
  }

  static final _yearRe = RegExp(r'(\d{4})');
  static final _termNumRe = RegExp(r'第\s*(\d+)\s*学期');
  static final _spacesRe = RegExp(r'\s+');

  final ExamRepository _repository;
  final AppClock _clock;
  final PreferredExamTermResolver? _resolvePreferredTerm;
  late final StreamSubscription<ExamRepositoryState> _subscription;
  StreamSubscription<Object?>? _preferredSubscription;
  Timer? _timer;
  ExamRepositoryState _data;
  DateTime _now;
  String _query = '';
  ExamSort _sort = ExamSort.time;
  ExamFilter _filter = ExamFilter.all;
  bool _selectedAllTerms = false;
  bool _committedAllTerms = false;
  bool _pendingAllTerms = false;
  bool _pendingNonNullTerm = false;
  int _termSelectionEpoch = 0;
  int _accountEpoch = 0;
  bool _disposed = false;

  // Memoized derived values (O(1) on repeated frame reads).
  List<ExamTermGroup>? _terms;
  Map<String, AcademicTerm>? _datedTerms;
  String? _defaultTermKey;
  bool _defaultTermResolved = false;
  List<ExamRecord>? _visible;
  int? _upcomingCount;

  ExamRepositoryState get data => _data;
  DateTime get now => _now;
  StoredExamAccount? get account => data.account;
  ExamSnapshot? get snapshot => data.snapshot;
  bool get canRefresh =>
      data.initialized &&
      account != null &&
      _repository.canRefresh(account!.account.scope);
  String get query => _query;
  ExamSort get sort => _sort;
  ExamFilter get filter => _filter;

  String? get selectedTermKey {
    final stored = account?.selectedTermKey;
    if (stored != null) return stored;
    if (_selectedAllTerms) return null;
    if (!_defaultTermResolved) {
      _defaultTermKey = _computeDefaultTermKey();
      _defaultTermResolved = true;
    }
    return _defaultTermKey;
  }

  List<ExamTermGroup> get terms {
    if (_terms case final cached?) return cached;
    final current = snapshot;
    if (current == null || current.terms.isEmpty) {
      _datedTerms = const {};
      return _terms = const [];
    }
    final byKey = <String, AcademicTerm>{};
    final latestTime = <String, DateTime>{};
    for (final record in current.records) {
      if (record.term case final term?) {
        byKey.putIfAbsent(record.termKey, () => term);
      }
      if (record.timeRange?.startAt case final start?) {
        final prev = latestTime[record.termKey];
        if (prev == null || start.isAfter(prev)) {
          latestTime[record.termKey] = start;
        }
      }
    }
    final ranks = {for (final e in byKey.entries) e.key: _termRank(e.value)};
    final sorted = current.terms.toList()
      ..sort((a, b) {
        if (a.key == unassignedExamTermKey && b.key != unassignedExamTermKey) {
          return 1;
        }
        if (b.key == unassignedExamTermKey && a.key != unassignedExamTermKey) {
          return -1;
        }
        return _compareRanksDesc(
          ranks[a.key],
          ranks[b.key],
          latestTime[a.key],
          latestTime[b.key],
        );
      });
    _datedTerms = byKey;
    return _terms = List.unmodifiable(sorted);
  }

  String get termLabel {
    final key = selectedTermKey;
    if (key == null) return '全部学期';
    for (final term in terms) {
      if (term.key == key) return term.label;
    }
    return '全部学期';
  }

  String get compactTermLabel => _compactTermLabel(termLabel);

  int get upcomingCount =>
      _upcomingCount ??= snapshot?.records.where(_isPending).length ?? 0;

  List<ExamRecord> get visibleRecords {
    if (_visible case final cached?) return cached;
    final source = snapshot?.records;
    if (source == null || source.isEmpty) return _visible = const [];
    final needle = _query.trim().toLowerCase();
    final activeTerm = selectedTermKey;
    final matched = <(int, ExamRecord)>[];
    for (var i = 0; i < source.length; i++) {
      final record = source[i];
      if (activeTerm != null && activeTerm != record.termKey) continue;
      if (_filter == ExamFilter.upcoming && !_isPending(record)) continue;
      if (_filter == ExamFilter.ended &&
          record.phaseAt(_now) != ExamPhase.ended) {
        continue;
      }
      if (needle.isNotEmpty && !_matchesQuery(record, needle)) continue;
      matched.add((i, record));
    }
    if (_sort == ExamSort.time && matched.length > 1) {
      matched.sort((a, b) {
        final left = a.$2.timeRange?.startAt;
        final right = b.$2.timeRange?.startAt;
        if (left == null && right != null) return 1;
        if (left != null && right == null) return -1;
        final cmp = left != null && right != null ? left.compareTo(right) : 0;
        return cmp == 0 ? a.$1.compareTo(b.$1) : cmp;
      });
    }
    return _visible = List.unmodifiable([
      for (final entry in matched) entry.$2,
    ]);
  }

  String? _computeDefaultTermKey() {
    final ordered = terms;
    final dated = _datedTerms!;
    final scope = account?.account.scope;
    if (scope == null || dated.isEmpty) return null;
    final preferred = _resolvePreferredTerm?.call(scope);
    if (preferred != null) {
      if (dated.containsKey(preferred.key)) return preferred.key;
      final target = _termRank(preferred);
      if (target != null) {
        for (final entry in dated.entries) {
          if (_termRank(entry.value) == target) return entry.key;
        }
      }
    }
    for (final group in ordered) {
      if (dated.containsKey(group.key)) return group.key;
    }
    return null;
  }

  bool _isPending(ExamRecord record) => switch (record.phaseAt(_now)) {
    ExamPhase.upcoming || ExamPhase.ongoing => true,
    ExamPhase.ended || ExamPhase.unknown => false,
  };

  bool _matchesQuery(ExamRecord r, String needle) =>
      r.name.toLowerCase().contains(needle) ||
      (r.courseCode?.toLowerCase().contains(needle) ?? false) ||
      (r.location?.toLowerCase().contains(needle) ?? false) ||
      (r.roomShortName?.toLowerCase().contains(needle) ?? false) ||
      (r.campus?.toLowerCase().contains(needle) ?? false) ||
      (r.examName?.toLowerCase().contains(needle) ?? false) ||
      (r.teacher?.toLowerCase().contains(needle) ?? false);

  void _invalidateAll() {
    _terms = null;
    _datedTerms = null;
    _defaultTermKey = null;
    _defaultTermResolved = false;
    _visible = null;
    _upcomingCount = null;
  }

  void setQuery(String value) {
    if (_query == value) return;
    _query = value;
    _visible = null;
    notifyListeners();
  }

  void setSort(ExamSort value) {
    if (_sort == value) return;
    _sort = value;
    _visible = null;
    notifyListeners();
  }

  void setFilter(ExamFilter value) {
    if (_filter == value) return;
    _filter = value;
    _visible = null;
    notifyListeners();
  }

  void _onPreferredTermChanged() {
    if (account?.selectedTermKey != null || _selectedAllTerms) return;
    final previous = _defaultTermResolved ? _defaultTermKey : null;
    _defaultTermResolved = false;
    final next = selectedTermKey;
    if (next == previous) return;
    _visible = null;
    notifyListeners();
  }

  void _onData(ExamRepositoryState next) {
    if (next.library.selectedAccount != data.library.selectedAccount ||
        next.snapshot == null) {
      _query = '';
      _filter = ExamFilter.all;
      _sort = ExamSort.time;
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
    _invalidateAll();
    refreshClock();
  }

  void refreshClock() {
    _now = _clock();
    _upcomingCount = null;
    _visible = null;
    _scheduleClock();
    notifyListeners();
  }

  void _scheduleClock() {
    _timer?.cancel();
    DateTime? next;
    for (final record in snapshot?.records ?? const <ExamRecord>[]) {
      final range = record.timeRange;
      if (range == null || !range.endAt.isAfter(_now)) continue;
      final boundary = range.startAt.isAfter(_now)
          ? range.startAt
          : range.endAt;
      if (next == null || boundary.isBefore(next)) next = boundary;
    }
    if (next == null) return;
    final local = _now.toLocal();
    final midnight = DateTime(local.year, local.month, local.day + 1);
    if (midnight.isBefore(next)) next = midnight;
    _timer = Timer(next.difference(_now), refreshClock);
  }

  Future<void> initialize() => _repository.initialize();
  Future<void> retryLocalLoad() => _repository.retryLocalLoad();
  Future<bool> resetCorruptedCache() => _repository.resetCorruptedCache();
  void dismissFailure() => _repository.dismissFailure();
  Future<ExamRefreshStatus> refresh() => _repository.refresh();
  Future<bool> confirmEmptyReplacement(PendingEmptyExamReplacement pending) =>
      _repository.confirmEmptyReplacement(pending);
  void cancelEmptyReplacement(PendingEmptyExamReplacement pending) =>
      _repository.cancelEmptyReplacement(pending);
  Future<bool> selectAccount(AccountScope scope) =>
      _repository.selectAccount(scope);
  Future<bool> clearCurrentCache() => _repository.clearCurrentCache();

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
      _visible = null;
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
            _visible = null;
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
    _visible = null;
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
        _visible = null;
        notifyListeners();
      }
    }
    return updated;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    unawaited(_subscription.cancel());
    unawaited(_preferredSubscription?.cancel());
    super.dispose();
  }

  static (int year, int semester)? _termRank(AcademicTerm? term) {
    if (term == null) return null;
    final m =
        _yearRe.firstMatch(term.yearCode) ?? _yearRe.firstMatch(term.label);
    final year = m == null ? null : int.tryParse(m.group(1)!);
    if (year == null) return null;
    final code = term.termCode.trim();
    final label = term.label.replaceAll(' ', '');
    final semester = switch (code) {
      '3' || '1' => 1,
      '12' || '2' => 2,
      '16' => 3,
      _ when label.contains('第一') || label.contains('第1') => 1,
      _ when label.contains('第二') || label.contains('第2') => 2,
      _
          when label.contains('第三') ||
              label.contains('第3') ||
              label.contains('小学期') ||
              label.contains('夏季') =>
        3,
      _ => int.tryParse(code) ?? 0,
    };
    return (year, semester);
  }

  static int _compareRanksDesc(
    (int, int)? a,
    (int, int)? b,
    DateTime? aTime,
    DateTime? bTime,
  ) {
    if (a != null && b != null) {
      final y = b.$1.compareTo(a.$1);
      if (y != 0) return y;
      final s = b.$2.compareTo(a.$2);
      if (s != 0) return s;
    } else if (a != null) {
      return -1;
    } else if (b != null) {
      return 1;
    }
    if (aTime != null && bTime != null) return bTime.compareTo(aTime);
    return aTime != null ? -1 : (bTime != null ? 1 : 0);
  }

  static String _compactTermLabel(String label) {
    if (label == '全部学期' || label == '未标明学期') return label;
    return label
        .replaceAll(' 学年 ', ' ')
        .replaceAll('学年', '')
        .replaceAll('第一学期', '第1学期')
        .replaceAll('第二学期', '第2学期')
        .replaceAll('第三学期 / 小学期', '第3学期')
        .replaceAll('第三学期', '第3学期')
        .replaceAllMapped(_termNumRe, (m) => '第${m.group(1)}学期')
        .replaceAll(_spacesRe, ' ')
        .trim();
  }
}
