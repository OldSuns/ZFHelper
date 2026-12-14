import '../auth/authenticated_read_client.dart';
import '../auth/login_models.dart';
import '../auth/school_connection.dart';
import '../exams/exam_parse_exception.dart';
import '../exams/exam_snapshot.dart';
import '../exams/zhengfang_exam_parser.dart';
import 'zhengfang_json_query.dart';

final class ZhengfangExamGateway {
  ZhengfangExamGateway({
    required this._profile,
    required this._client,
    required this._clock,
    this._studentId,
  });

  final SchoolConnection _profile;
  final AuthenticatedReadClient _client;
  final DateTime Function() _clock;
  final String? _studentId;
  static const _parser = ZhengfangExamParser();
  static const _pageSize = 200;
  static const _limit = 100;

  Future<ExamSnapshot> readExams() async {
    final rows = <Map<String, Object?>>[];
    final fingerprints = <String>{};
    String? student;
    int? total, pages;
    for (var number = 1; number <= _limit; number++) {
      final page = await _readPage(number);
      if (student != null &&
          page.studentId != null &&
          student != page.studentId) {
        throw const ExamParseException(
          ExamParseCode.identityMismatch,
          '查询过程中学校返回的账号发生变化',
        );
      }
      student ??= page.studentId;
      if (number > 1 &&
          (total != page.totalRecords || pages != page.totalPages)) {
        _incomplete('学校返回的考试分页信息发生变化');
      }
      total = page.totalRecords;
      pages = page.totalPages;
      if (page.rows.isNotEmpty && !fingerprints.add(page.fingerprint)) {
        _incomplete('学校重复返回同一页考试');
      }
      rows.addAll(page.rows);
      if ((total != null && rows.length > total) ||
          (pages == 0 && rows.isNotEmpty) ||
          (number > 1 &&
              page.rows.isEmpty &&
              (pages != null || total != null))) {
        _incomplete('考试记录与分页信息不一致');
      }
      final lastByCount = total != null && rows.length == total;
      final lastByPage = pages != null && number >= pages;
      if (total != null && pages != null && lastByCount != lastByPage) {
        _incomplete('考试总条数与总页数不一致');
      }
      if (lastByCount ||
          lastByPage ||
          (total == null && pages == null && page.rows.length < _pageSize)) {
        return ExamSnapshot(
          records: _parser.parseRecords(rows),
          fetchedAt: _clock(),
          sourceLabel: '${_profile.name}教务系统',
        );
      }
      if (page.rows.isEmpty) _incomplete('考试尚未取齐时学校返回了空页');
    }
    _incomplete('考试查询超过分页上限');
  }

  Future<ExamQueryPage> _readPage(int number) async {
    final response = await _client.sendRead(
      AuthHttpRequest.form(
        _profile.examQueryUri,
        fields: [
          for (final key in const [
            'xnm',
            'xqm',
            'ksmcdmb_id',
            'kch',
            'kc',
            'ksrq',
            'kkbm_id',
          ])
            MapEntry(key, ''),
          const MapEntry('queryModel.showCount', '$_pageSize'),
          MapEntry('queryModel.currentPage', '$number'),
          const MapEntry('queryModel.sortName', ''),
          const MapEntry('queryModel.sortOrder', 'asc'),
          const MapEntry('time', '0'),
        ],
        headers: {
          'Accept': 'application/json, text/javascript, */*; q=0.01',
          'X-Requested-With': 'XMLHttpRequest',
          'Origin': _profile.baseUri.origin,
          'Referer': _profile.examPageUri.toString(),
        },
      ),
    );
    final text = ZhengfangJsonQuery.readHttpText(
      response,
      subject: '考试',
      fail: ZhengfangExamParser.fail,
    );
    return _parser.parsePage(text, expectedStudentId: _studentId);
  }
}

Never _incomplete(String reason) => throw ExamParseException(
  ExamParseCode.incompleteResponse,
  '$reason，未保存本次查询',
);
