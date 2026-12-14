import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:zf_core/zf_core.dart';

import '../../../../app/app_configuration.dart';
import '../../../../data/repositories/exam_repository.dart';
import '../../../../data/storage/exam_store.dart';

enum ExamSort { schoolOrder, time }

enum ExamFilter { all, upcoming, ended }

final class ExamsViewModel extends ChangeNotifier {
  ExamsViewModel({required ExamRepository repository, required AppClock clock})
    : _repository = repository,
      _clock = clock,
      _now = clock(),
      _data = repository.state {
    _subscription = repository.changes.listen(_onData);
    _scheduleClock();
  }
  final ExamRepository _repository;
  final AppClock _clock;
  late final StreamSubscription<ExamRepositoryState> _subscription;
  Timer? _timer;
  ExamRepositoryState _data;
  DateTime _now;
  String _query = '';
  ExamSort _sort = ExamSort.schoolOrder;
  ExamFilter _filter = ExamFilter.all;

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
  String? get selectedTermKey => account?.selectedTermKey;
  List<ExamTermGroup> get terms => snapshot?.terms ?? const [];
  String get termLabel =>
      terms.where((term) => term.key == selectedTermKey).firstOrNull?.label ??
      '全部学期';
  int get upcomingCount => snapshot?.records.where(_isPending).length ?? 0;

  bool _isPending(ExamRecord record) => switch (record.phaseAt(now)) {
    ExamPhase.upcoming || ExamPhase.ongoing => true,
    ExamPhase.ended || ExamPhase.unknown => false,
  };

  List<ExamRecord> get visibleRecords {
    final needle = _query.trim().toLowerCase();
    final records = (snapshot?.records ?? const <ExamRecord>[]).indexed.where((
      entry,
    ) {
      final record = entry.$2;
      if (selectedTermKey != null && selectedTermKey != record.termKey) {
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
    _sort = value;
    notifyListeners();
  }

  void setFilter(ExamFilter value) {
    _filter = value;
    notifyListeners();
  }

  void _onData(ExamRepositoryState next) {
    if (next.library.selectedAccount != data.library.selectedAccount ||
        next.snapshot == null) {
      _query = '';
      _filter = ExamFilter.all;
      _sort = ExamSort.schoolOrder;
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
  Future<bool> selectTerm(String? key) => _repository.selectTerm(key);
  Future<bool> clearCurrentCache() => _repository.clearCurrentCache();

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
