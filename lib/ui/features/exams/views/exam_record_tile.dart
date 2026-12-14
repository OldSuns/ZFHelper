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

  (ExamPhase, String)? get _status {
    final phase = record.phaseAt(now);
    return switch (phase) {
      ExamPhase.unknown => null,
      ExamPhase.ended => (phase, '已结束'),
      ExamPhase.ongoing => (phase, '进行中'),
      ExamPhase.upcoming => (phase, _upcomingLabel()),
    };
  }

  String _upcomingLabel() {
    final start = record.timeRange!.startAt;
    final local = now.toLocal();
    final days = DateTime.utc(
      start.year,
      start.month,
      start.day,
    ).difference(DateTime.utc(local.year, local.month, local.day)).inDays;
    return days == 0 ? '今天' : '$days 天后';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final status = _status;
    final ended = status?.$1 == ExamPhase.ended;
    final place = [
      record.campus,
      record.location ?? record.roomShortName,
    ].nonNulls.join(' · ');
    final description = [
      record.examName,
      record.examMethod ?? record.assessmentMethod,
    ].nonNulls.join(' · ');

    final cardColor = selected
        ? colors.primaryContainer
        : Color.alphaBlend(
            Colors.white.withValues(alpha: isDark ? 0.035 : 0.6),
            colors.surface,
          );
    final borderColor = selected ? colors.primary : colors.outlineVariant;
    final metaStyle = theme.textTheme.bodySmall?.copyWith(
      fontSize: 13,
      color: colors.onSurfaceVariant,
      height: 1.38,
    );

    Widget metaRow(IconData icon, Widget child, {Color? iconColor}) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2.5),
            child: Icon(icon, size: 15, color: iconColor ?? colors.outline),
          ),
          const SizedBox(width: 7),
          Expanded(child: child),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor, width: selected ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        record.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                          color: ended
                              ? colors.onSurface.withValues(alpha: 0.78)
                              : colors.onSurface,
                        ),
                      ),
                    ),
                    if (status != null) ...[
                      const SizedBox(width: 10),
                      _StatusBadge(phase: status.$1, label: status.$2),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                metaRow(
                  Icons.schedule_outlined,
                  Text(
                    record.rawTime ?? '时间未公布',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      height: 1.35,
                      color: ended || record.rawTime == null
                          ? colors.onSurfaceVariant
                          : colors.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  iconColor: ended || record.rawTime == null
                      ? colors.outline
                      : colors.primary.withValues(alpha: 0.85),
                ),
                if (place.isNotEmpty || record.seatNumber != null)
                  metaRow(
                    Icons.location_on_outlined,
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (place.isNotEmpty) Text(place, style: metaStyle),
                        if (record.seatNumber case final seat?)
                          _SeatTag('座号 $seat'),
                      ],
                    ),
                  ),
                if (description.isNotEmpty)
                  metaRow(
                    Icons.assignment_outlined,
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: metaStyle?.copyWith(fontSize: 12.5),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.phase, required this.label});

  final ExamPhase phase;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final (background, foreground, border) = switch (phase) {
      ExamPhase.ongoing => (colors.primary, colors.onPrimary, colors.primary),
      ExamPhase.upcoming => (
        colors.primary.withValues(alpha: isDark ? 0.18 : 0.12),
        colors.primary,
        colors.primary.withValues(alpha: isDark ? 0.30 : 0.24),
      ),
      ExamPhase.ended || ExamPhase.unknown => (
        colors.surfaceContainer,
        colors.outline,
        colors.outlineVariant,
      ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: foreground,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}

class _SeatTag extends StatelessWidget {
  const _SeatTag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(
          alpha: isDark ? 0.85 : 0.72,
        ),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: colors.onSurface,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}
