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
    final fields = <String, String?>{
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
    };
    final visibleFields = [
      for (final entry in fields.entries)
        if (entry.value != null) entry,
    ];
    final hasSummary =
        record.rawTime != null || place.isNotEmpty || record.seatNumber != null;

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
                if (hasSummary) ...[
                  const SizedBox(height: 14),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (record.rawTime case final time?)
                            _SummaryLine(
                              icon: Icons.schedule_outlined,
                              text: time,
                              accent: true,
                            ),
                          if (place.isNotEmpty) ...[
                            if (record.rawTime != null)
                              const SizedBox(height: 6),
                            _SummaryLine(
                              icon: Icons.location_on_outlined,
                              text: record.seatNumber == null
                                  ? place
                                  : '$place · 座号 ${record.seatNumber}',
                            ),
                          ] else if (record.seatNumber case final seat?) ...[
                            if (record.rawTime != null)
                              const SizedBox(height: 6),
                            _SummaryLine(
                              icon: Icons.event_seat_outlined,
                              text: '座号 $seat',
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                for (var i = 0; i < visibleFields.length; i++) ...[
                  _DetailRow(
                    label: visibleFields[i].key,
                    value: visibleFields[i].value!,
                  ),
                  if (i < visibleFields.length - 1)
                    Divider(
                      height: 1,
                      color: colors.outlineVariant.withValues(alpha: 0.55),
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({
    required this.icon,
    required this.text,
    this.accent = false,
  });

  final IconData icon;
  final String text;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            icon,
            size: 16,
            color: accent ? colors.primary : colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SelectableText(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: accent ? FontWeight.w600 : FontWeight.w500,
              color: colors.onSurface,
              fontFeatures: accent
                  ? const [FontFeature.tabularFigures()]
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heading = Text(
      label,
      style: theme.textTheme.bodySmall?.copyWith(
        fontSize: 13,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
    final content = SelectableText(
      value,
      style: theme.textTheme.bodyMedium?.copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final labelWidth = MediaQuery.textScalerOf(context).scale(88);
          if (constraints.maxWidth < labelWidth * 2.6) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [heading, const SizedBox(height: 3), content],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: labelWidth, child: heading),
              const SizedBox(width: 12),
              Expanded(child: content),
            ],
          );
        },
      ),
    );
  }
}
