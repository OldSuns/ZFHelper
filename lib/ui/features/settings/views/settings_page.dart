import 'package:flutter/material.dart';

import 'jwxt_browser_page.dart';

import '../../auth/view_models/auth_view_model.dart';
import '../../courses/view_models/courses_view_model.dart';
import '../../grades/view_models/grades_view_model.dart';
import '../../exams/view_models/exams_view_model.dart';
import '../../schedule/view_models/timetable_view_model.dart';
import '../view_models/appearance_view_model.dart';
import '../view_models/schedule_island_view_model.dart';
import '../view_models/schedule_widget_view_model.dart';
import '../view_models/update_check_view_model.dart';
import '../widgets/settings_section.dart';
import 'account_settings_page.dart';
import 'app_settings_page.dart';
import 'display_settings_page.dart';
import 'schedule_settings_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    required this.auth,
    required this.appearance,
    required this.timetable,
    required this.grades,
    required this.exams,
    required this.courses,
    required this.updateCheck,
    this.scheduleWidget,
    this.scheduleIsland,
    super.key,
  });

  final AuthViewModel auth;
  final AppearanceViewModel appearance;
  final TimetableViewModel timetable;
  final GradesViewModel grades;
  final ExamsViewModel exams;
  final CoursesViewModel courses;
  final UpdateCheckViewModel updateCheck;
  final ScheduleWidgetViewModel? scheduleWidget;
  final ScheduleIslandViewModel? scheduleIsland;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([auth, appearance]),
    builder: (context, _) {
      final school = auth.state.profile?.name;
      final account = auth.state.selectedAccount?.account;
      return SettingsPageScaffold(
        title: '设置',
        children: [
          SettingsSection(
            children: [
              SettingsEntry(
                icon: Icons.manage_accounts_outlined,
                title: '账号与学校',
                subtitle: school == null
                    ? '添加学校与教务账号'
                    : account == null
                    ? '$school · 管理学校与教务账号'
                    : '$school · ${account.displayName}（${account.loginName}）',
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (context) => AccountSettingsPage(viewModel: auth),
                  ),
                ),
              ),
              SettingsEntry(
                icon: Icons.language_outlined,
                title: '教务网页',
                subtitle: school == null
                    ? '添加学校后可在应用内打开教务系统'
                    : '在应用内打开教务系统，复用当前账号登录态',
                onTap: school == null
                    ? null
                    : () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (context) => JwxtBrowserPage(
                            profile: auth.state.profile!,
                            cookies: switch (auth.state.selectedScope) {
                              final scope? =>
                                auth.storedCookiesFor(scope) ?? const [],
                              _ => const [],
                            },
                          ),
                        ),
                      ),
              ),
              SettingsEntry(
                icon: Icons.palette_outlined,
                title: '显示',
                subtitle:
                    appearance.failure ??
                    (appearance.busy ? '正在保存或读取外观设置…' : appearance.label),
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (context) =>
                        DisplaySettingsPage(viewModel: appearance),
                  ),
                ),
              ),
              SettingsEntry(
                icon: Icons.calendar_view_week_outlined,
                title: '课表',
                subtitle: '导入与管理课表、校历作息、小组件与课程实况',
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (context) => ScheduleSettingsPage(
                      viewModel: timetable,
                      scheduleWidget: scheduleWidget,
                      scheduleIsland: scheduleIsland,
                    ),
                  ),
                ),
              ),
              SettingsEntry(
                icon: Icons.settings_applications_outlined,
                title: '数据与应用',
                subtitle: '本地数据、更新与应用信息',
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (context) => AppSettingsPage(
                      timetable: timetable,
                      grades: grades,
                      exams: exams,
                      courses: courses,
                      updateCheck: updateCheck,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}
