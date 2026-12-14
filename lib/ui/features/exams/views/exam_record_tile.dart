import 'package:flutter/material.dart';
import 'package:zf_core/zf_core.dart';

class ExamRecordTile extends StatelessWidget {
  const ExamRecordTile({
    required this.record,
    required this.now,
    required this.onTap,
    this.selected = false,
    super.key,
  });
  final ExamRecord record;
  final DateTime now;
  final VoidCallback onTap;
  final bool selected;

  String? get _status {
    switch (record.phaseAt(now)) {
      case ExamPhase.unknown:
        return null;
      case ExamPhase.ended:
        return '已结束';
      case ExamPhase.ongoing:
        return '进行中';
      case ExamPhase.upcoming:
        final start = record.timeRange!.startAt;
        final local = now.toLocal();
        final days = DateTime.utc(
          start.year,
          start.month,
          start.day,
        ).difference(DateTime.utc(local.year, local.month, local.day)).inDays;
        return days == 0 ? '今天' : '$days 天后';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final place = [
      record.campus,
      record.location ?? record.roomShortName,
    ].nonNulls.join(' · ');
    final description = [
      record.examName,
      record.examMethod ?? record.assessmentMethod,
    ].nonNulls.join(' · ');
    Widget line(IconData icon, String label) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: colors.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(child: Text(label)),
        ],
      ),
    );
    Widget pill(String text, {bool muted = false}) => DecoratedBox(
      decoration: BoxDecoration(
        color: muted
            ? colors.surfaceContainerHighest
            : colors.secondaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          text,
          style: theme.textTheme.labelMedium?.copyWith(
            color: muted
                ? colors.onSurfaceVariant
                : colors.onSecondaryContainer,
          ),
        ),
      ),
    );
    return Card.filled(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      color: selected ? colors.primaryContainer : colors.surfaceContainer,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Text(record.name, style: theme.textTheme.titleMedium),
                  if (_status case final status?)
                    pill(status, muted: status == '已结束'),
                ],
              ),
              line(Icons.schedule_outlined, record.rawTime ?? '时间未公布'),
              if (place.isNotEmpty) line(Icons.location_on_outlined, place),
              if (description.isNotEmpty)
                line(Icons.assignment_outlined, description),
              if (record.seatNumber case final seat?)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: pill('座号 $seat'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
