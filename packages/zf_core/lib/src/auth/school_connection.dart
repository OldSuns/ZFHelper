import 'dart:math';

import '../school_identity.dart';
import 'school_address.dart';

final class SchoolConnection {
  SchoolConnection({
    String? schoolId,
    required String name,
    required Uri baseUri,
    this.loginPath = defaultLoginPath,
    this.publicKeyPath = 'xtgl/login_getPublicKey.html',
    this.captchaPath = 'kaptcha',
    this.accountPath = 'xtgl/index_cxYhxxIndex.html',
    this.schedulePagePath = defaultSchedulePagePath,
    this.scheduleQueryPath = defaultScheduleQueryPath,
    this.schedulePeriodsPath,
    this.gradePagePath = defaultGradePagePath,
    this.gradeQueryPath = defaultGradeQueryPath,
    this.examPagePath = defaultExamPagePath,
    this.examQueryPath = defaultExamQueryPath,
    this.selectionPagePath = defaultSelectionPagePath,
    this.webLoginUri,
  }) : _schoolId = schoolId?.trim(),
       name = name.trim(),
       baseUri = normalizeSchoolBaseUri(baseUri) {
    if (this.name.isEmpty) throw const FormatException('请输入学校名称');
    if (_schoolId?.isEmpty == true) throw const FormatException('学校标识不能为空');
    final webUri = webLoginUri;
    if (webUri != null &&
        (!['https', 'http'].contains(webUri.scheme) ||
            webUri.host.isEmpty ||
            webUri.userInfo.isNotEmpty)) {
      throw const FormatException('网页登录入口必须是完整的 HTTP 或 HTTPS 地址');
    }
    for (final path in [
      loginPath,
      publicKeyPath,
      captchaPath,
      accountPath,
      schedulePagePath,
      scheduleQueryPath,
      ?schedulePeriodsPath,
      gradePagePath,
      gradeQueryPath,
      examPagePath,
      examQueryPath,
      selectionPagePath,
    ]) {
      final endpoint = Uri.parse(path);
      if (path.trim().isEmpty || endpoint.hasScheme || endpoint.hasAuthority) {
        throw const FormatException('接口路径必须是教务系统中的相对路径');
      }
      if (this.baseUri.resolveUri(endpoint).origin != this.baseUri.origin) {
        throw const FormatException('接口路径不能指向另一个网站');
      }
    }
  }

  factory SchoolConnection.create({
    required String name,
    required Uri baseUri,
  }) {
    final random = Random.secure();
    final id = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return SchoolConnection(
      schoolId: 'school-$id',
      name: name,
      baseUri: baseUri,
    );
  }

  factory SchoolConnection.fromInput({
    String? schoolId,
    required String name,
    required String address,
    String loginPath = defaultLoginPath,
    String publicKeyPath = 'xtgl/login_getPublicKey.html',
    String captchaPath = 'kaptcha',
    String accountPath = 'xtgl/index_cxYhxxIndex.html',
    String schedulePagePath = defaultSchedulePagePath,
    String scheduleQueryPath = defaultScheduleQueryPath,
    String? schedulePeriodsPath,
    String gradePagePath = defaultGradePagePath,
    String gradeQueryPath = defaultGradeQueryPath,
    String examPagePath = defaultExamPagePath,
    String examQueryPath = defaultExamQueryPath,
    String selectionPagePath = defaultSelectionPagePath,
    String webLoginAddress = '',
  }) => SchoolConnection(
    schoolId: schoolId,
    name: name,
    baseUri: recognizeSchoolAddress(address),
    loginPath: loginPath.trim(),
    publicKeyPath: publicKeyPath.trim(),
    captchaPath: captchaPath.trim(),
    accountPath: accountPath.trim(),
    schedulePagePath: schedulePagePath.trim(),
    scheduleQueryPath: scheduleQueryPath.trim(),
    schedulePeriodsPath: schedulePeriodsPath?.trim(),
    gradePagePath: gradePagePath.trim(),
    gradeQueryPath: gradeQueryPath.trim(),
    examPagePath: examPagePath.trim(),
    examQueryPath: examQueryPath.trim(),
    selectionPagePath: selectionPagePath.trim(),
    webLoginUri: webLoginAddress.trim().isEmpty
        ? null
        : Uri.parse(webLoginAddress.trim()),
  );

  final String? _schoolId;
  final String name;
  final Uri baseUri;
  final String loginPath;
  final String publicKeyPath;
  final String captchaPath;
  final String accountPath;
  static const defaultLoginPath = 'xtgl/login_slogin.html';
  static const defaultSchedulePagePath =
      'kbcx/xskbcx_cxXskbcxIndex.html?gnmkdm=N253508';
  static const defaultScheduleQueryPath =
      'kbcx/xskbcx_cxXsKb.html?gnmkdm=N253508';
  static const defaultSchedulePath = defaultScheduleQueryPath;
  static const defaultGradePagePath = 'cjcx/cjcx_cxDgXscj.html?gnmkdm=N305005';
  static const defaultExamPagePath =
      'kwgl/kscx_cxXsksxxIndex.html?gnmkdm=N358105';
  static const defaultExamQueryPath =
      'kwgl/kscx_cxXsksxxIndex.html?doType=query&gnmkdm=N358105';
  static const defaultGradeQueryPath =
      'cjcx/cjcx_cxDgXscj.html?doType=query&gnmkdm=N305005';
  static const defaultSelectionPagePath =
      'xsxk/zzxkyzb_cxZzxkYzbIndex.html?gnmkdm=N253512';

  final String schedulePagePath;
  final String scheduleQueryPath;
  final String? schedulePeriodsPath;
  final String gradePagePath;
  final String gradeQueryPath;
  final String examPagePath;
  final String examQueryPath;
  final String selectionPagePath;
  final Uri? webLoginUri;

  SchoolIdentity get school =>
      SchoolIdentity(id: _schoolId ?? baseUri.toString(), name: name);

  bool hasSameConnection(SchoolConnection other) =>
      baseUri == other.baseUri &&
      loginPath == other.loginPath &&
      publicKeyPath == other.publicKeyPath &&
      captchaPath == other.captchaPath &&
      accountPath == other.accountPath &&
      schedulePagePath == other.schedulePagePath &&
      scheduleQueryPath == other.scheduleQueryPath &&
      schedulePeriodsPath == other.schedulePeriodsPath &&
      gradePagePath == other.gradePagePath &&
      gradeQueryPath == other.gradeQueryPath &&
      examPagePath == other.examPagePath &&
      examQueryPath == other.examQueryPath &&
      selectionPagePath == other.selectionPagePath &&
      webLoginUri == other.webLoginUri;
  Uri get loginUri => baseUri.resolve(loginPath);
  Uri get publicKeyUri => baseUri.resolve(publicKeyPath);
  Uri get captchaUri => baseUri.resolve(captchaPath);
  Uri get accountUri => baseUri.resolve(accountPath);
  Uri get schedulePageUri => baseUri.resolve(schedulePagePath);
  Uri get scheduleQueryUri => baseUri.resolve(scheduleQueryPath);
  Uri? get schedulePeriodsUri => schedulePeriodsPath == null
      ? null
      : baseUri.resolve(schedulePeriodsPath!);
  Uri get gradePageUri => baseUri.resolve(gradePagePath);
  Uri get gradeQueryUri => baseUri.resolve(gradeQueryPath);
  Uri get examPageUri => baseUri.resolve(examPagePath);
  Uri get examQueryUri => baseUri.resolve(examQueryPath);
  Uri get selectionPageUri => baseUri.resolve(selectionPagePath);
  Uri get browserUri => webLoginUri ?? loginUri;
}
