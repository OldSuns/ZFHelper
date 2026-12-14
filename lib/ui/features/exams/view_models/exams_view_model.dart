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
    return _defaultTermKey();
  }

  List<ExamTermGroup> get terms {
    final current = snapshot;
    if (current == null || current.terms.isEmpty) return const [];
    final termByKey = <String, AcademicTerm>{};
    final latestTimeByKey = <String, DateTime>{};
    for (final record in current.records) {
      if (record.term case final term?) {
        termByKey.putIfAbsent(record.termKey, () => term);
      }
      if (record.timeRange?.startAt case final start?) {
        final existing = latestTimeByKey[record.termKey];
        if (existing == null || start.isAfter(existing)) {
          latestTimeByKey[record.termKey] = start;
        }
      }
    }
    final sorted = current.terms.toList();
    sorted.sort((a, b) {
      if (a.key == unassignedExamTermKey && b.key != unassignedExamTermKey) {
        return 1;
      }
      if (b.key == unassignedExamTermKey && a.key != unassignedExamTermKey) {
        return -1;
      }
      return _compareTermsDesc(
        termByKey[a.key],
        termByKey[b.key],
        latestTimeByKey[a.key],
        latestTimeByKey[b.key],
      );
    });
    return List.unmodifiable(sorted);
  }

  String get termLabel {
    final key = selectedTermKey;
    if (key == null) return '全部学期';
    return terms.where((term) => term.key == key).firstOrNull?.label ?? '全部学期';
  }

  String get compactTermLabel => _compactTermLabel(termLabel);

  int get upcomingCount => snapshot?.records.where(_isPending).length ?? 0;

  String? _defaultTermKey() {
    final current = snapshot;
    final scope = account?.account.scope;
    if (current == null || scope == null || current.records.isEmpty) {
      return null;
    }
    final datedTerms = <String, AcademicTerm>{};
    for (final record in current.records) {
      if (record.term case final term?) {
        datedTerms.putIfAbsent(record.termKey, () => term);
      }
    }
    if (datedTerms.isEmpty) return null;

    final preferred = _resolvePreferredTerm?.call(scope);
    if (preferred != null) {
      if (datedTerms.containsKey(preferred.key)) return preferred.key;
      final targetRank = _termRank(preferred);
      if (targetRank != null) {
        for (final entry in datedTerms.entries) {
          if (_termRank(entry.value) == targetRank) return entry.key;
        }
      }
    }

    for (final group in terms) {
      if (datedTerms.containsKey(group.key)) return group.key;
    }
    return null;
  }

  bool _isPending(ExamRecord record) => switch (record.phaseAt(now)) {
    ExamPhase.upcoming || ExamPhase.ongoing => true,
    ExamPhase.ended || ExamPhase.unknown => false,
  };

  List<ExamRecord> get visibleRecords {
    final needle = _query.trim().toLowerCase();
    final activeTerm = selectedTermKey;
    final records = (snapshot?.records ?? const <ExamRecord>[]).indexed.where((
      entry,
    ) {
      final record = entry.$2;
      if (activeTerm != null && activeTerm != record.termKey) {
        return false;
      }
      if (_filter == ExamFilter.upcoming && !_isPending(record)) return false;
      if (_filter == ExamFilter.ended &&
          record.phaseAt(now) != ExamPhase.ended) {
        return false;
      }
      return needle.isEmpty ||
          [
            record.name,
            record.courseCode,
            record.location,
            record.roomShortName,
            record.campus,
            record.examName,
            record.teacher,
          ].nonNulls.any((field) => field.toLowerCase().contains(needle));
    }).toList();
    if (_sort == ExamSort.time) {
      records.sort((first, second) {
        final left = first.$2.timeRange?.startAt;
        final right = second.$2.timeRange?.startAt;
        if (left == null && right != null) return 1;
        if (left != null && right == null) return -1;
        final comparison = left != null && right != null
            ? left.compareTo(right)
            : 0;
        return comparison == 0 ? first.$1.compareTo(second.$1) : comparison;
      });
    }
    return records.map((entry) => entry.$2).toList();
  }

  void setQuery(String value) {
    _query = value;
    notifyListeners();
  }

  void setSort(ExamSort value) {
    if (_sort == value) return;
    _sort = value;
    notifyListeners();
  }

  void setFilter(ExamFilter value) {
    if (_filter == value) return;
    _filter = value;
    notifyListeners();
  }

  void _onPreferredTermChanged() {
    if (account?.selectedTermKey == null && !_selectedAllTerms) {
      notifyListeners();
    }
  }

  void _onData(ExamRepositoryState next) {
    if (next.library.selectedAccount != data.library.selectedAccount ||
        next.snapshot == null) {
      _query = '';
      _filter = ExamFilter.all;
      _sort = ExamSort.time;
      _selectedAllTerms = false;
    } else if (next.account?.selectedTermKey != null) {
      _selectedAllTerms = false;
    }
    _data = next;
    refreshClock();
  }

  void refreshClock() {
    _now = _clock();
    _scheduleClock();
    notifyListeners();
  }

  void _scheduleClock() {
    _timer?.cancel();
    DateTime? next;
    for (final record in snapshot?.records ?? const <ExamRecord>[]) {
      final range = record.timeRange;
      if (range == null || !range.endAt.isAfter(now)) continue;
      final boundary = range.startAt.isAfter(now) ? range.startAt : range.endAt;
      if (next == null || boundary.isBefore(next)) next = boundary;
    }
    if (next == null) return;
    final local = now.toLocal();
    final midnight = DateTime(local.year, local.month, local.day + 1);
    if (midnight.isBefore(next)) next = midnight;
    _timer = Timer(next.difference(now), refreshClock);
  }

  Future<void> initialize() => _repository.initialize();
  Future<void> retryLocalLoad() => _repository.retryLocalLoad();
  void dismissFailure() => _repository.dismissFailure();
  Future<ExamRefreshStatus> refresh() => _repository.refresh();
  Future<bool> confirmEmptyReplacement(PendingEmptyExamReplacement pending) =>
      _repository.confirmEmptyReplacement(pending);
  void cancelEmptyReplacement(PendingEmptyExamReplacement pending) =>
      _repository.cancelEmptyReplacement(pending);
  Future<bool> selectAccount(AccountScope scope) =>
      _repository.selectAccount(scope);

  Future<bool> selectTerm(String? key) async {
    if (key == null) {
      final changed = !_selectedAllTerms || account?.selectedTermKey != null;
      _selectedAllTerms = true;
      if (account?.selectedTermKey != null) {
        return _repository.selectTerm(null);
      }
      if (changed) notifyListeners();
      return true;
    }
    final previousAll = _selectedAllTerms;
    _selectedAllTerms = false;
    final updated = await _repository.selectTerm(key);
    if (!updated) {
      _selectedAllTerms = previousAll;
      notifyListeners();
    }
    return updated;
  }

  Future<bool> clearCurrentCache() => _repository.clearCurrentCache();

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_subscription.cancel());
    unawaited(_preferredSubscription?.cancel());
    super.dispose();
  }
}

(int year, int semester)? _termRank(AcademicTerm? term) {
  if (term == null) return null;
  final yearMatch =
      RegExp(r'(\d{4})').firstMatch(term.yearCode) ??
      RegExp(r'(\d{4})').firstMatch(term.label);
  final year = yearMatch == null ? null : int.tryParse(yearMatch.group(1)!);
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

int _compareTermsDesc(
  AcademicTerm? a,
  AcademicTerm? b,
  DateTime? aTime,
  DateTime? bTime,
) {
  final left = _termRank(a);
  final right = _termRank(b);
  if (left != null && right != null) {
    final yearDiff = right.$1.compareTo(left.$1);
    if (yearDiff != 0) return yearDiff;
    final semDiff = right.$2.compareTo(left.$2);
    if (semDiff != 0) return semDiff;
  } else if (left != null) {
    return -1;
  } else if (right != null) {
    return 1;
  }
  if (aTime != null && bTime != null) return bTime.compareTo(aTime);
  if (aTime != null) return -1;
  if (bTime != null) return 1;
  return 0;
}

String _compactTermLabel(String label) {
  if (label == '全部学期' || label == '未标明学期') return label;
  return label
      .replaceAll(' 学年 ', ' ')
      .replaceAll('学年', '')
      .replaceAll('第一学期', '第1学期')
      .replaceAll('第二学期', '第2学期')
      .replaceAll('第三学期 / 小学期', '第3学期')
      .replaceAll('第三学期', '第3学期')
      .replaceAllMapped(
        RegExp(r'第\s*(\d+)\s*学期'),
        (match) => '第${match.group(1)}学期',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
