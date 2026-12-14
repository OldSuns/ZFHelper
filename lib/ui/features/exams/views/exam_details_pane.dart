import 'package:flutter/material.dart';
import 'package:zf_core/zf_core.dart';

class ExamDetailsPane extends StatelessWidget {
  const ExamDetailsPane({
    required this.record,
    required this.fetchedAt,
    this.onClose,
    super.key,
  });

  final ExamRecord record;
  final DateTime fetchedAt;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final place = [
      record.campus,
      record.location ?? record.roomShortName,
    ].nonNulls.join(' · ');
    final fields = [
      for (final e in <String, String?>{
        '学期': record.term?.label,
        '考试时间': record.rawTime,
        '校区': record.campus,
        '考场': record.location,
        '场地简称': record.roomShortName,
        '座号': record.seatNumber,
        '考试名称': record.examName,
        '考试性质': record.examNature,
        '考试方式': record.examMethod,
        '考核方式': record.assessmentMethod,
        '课程代码': record.courseCode,
        '教学班编号': record.teachingClassId,
        '教学班': record.teachingClassName,
        '教学班组成': record.teachingClassComposition,
        '开课学院': record.college,
        '教师': record.teacher,
        '学分': record.credits,
        '重修标记': record.retake,
        '缓考标记': record.deferred,
        '备注': record.remark,
        ...record.details,
        '更新时间': fetchedAt.toLocal().toString().split('.').first,
      }.entries)
        if (e.value != null) (e.key, e.value!),
    ];
    final summary = <(IconData, String, bool)>[
      if (record.rawTime case final t?) (Icons.schedule_outlined, t, true),
      if (place.isNotEmpty)
        (
          Icons.location_on_outlined,
          record.seatNumber == null
              ? place
              : '$place · 座号 ${record.seatNumber}',
          false,
        )
      else if (record.seatNumber case final s?)
        (Icons.event_seat_outlined, '座号 $s', false),
    ];
    final labelWidth = MediaQuery.textScalerOf(context).scale(88);
    final keyStyle = theme.textTheme.bodySmall?.copyWith(
      fontSize: 13,
      color: colors.onSurfaceVariant,
    );
    final valStyle = theme.textTheme.bodyMedium?.copyWith(
      fontSize: 13.5,
      fontWeight: FontWeight.w500,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    '考试详情',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (onClose != null)
                IconButton(
                  tooltip: '关闭考试详情',
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Flexible(
          child: SingleChildScrollView(
            primary: false,
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              20 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: SelectableText(
                    record.name,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                ),
                if (record.term?.label case final term?) ...[
                  const SizedBox(height: 4),
                  Text(
                    term,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                if (summary.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (i, (icon, text, accent)) in summary.indexed)
                          Padding(
                            padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Icon(
                                    icon,
                                    size: 16,
                                    color: accent
                                        ? colors.primary
                                        : colors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: SelectableText(
                                    text,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: accent
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      fontFeatures: accent
                                          ? const [FontFeature.tabularFigures()]
                                          : null,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (_, c) {
                    final stacked = c.maxWidth < labelWidth * 2.6;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, (label, value)) in fields.indexed) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            child: stacked
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(label, style: keyStyle),
                                      const SizedBox(height: 3),
                                      SelectableText(value, style: valStyle),
                                    ],
                                  )
                                : Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SizedBox(
                                        width: labelWidth,
                                        child: Text(label, style: keyStyle),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: SelectableText(
                                          value,
                                          style: valStyle,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                          if (i < fields.length - 1)
                            Divider(
                              height: 1,
                              color: colors.outlineVariant.withValues(
                                alpha: 0.55,
                              ),
                            ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
