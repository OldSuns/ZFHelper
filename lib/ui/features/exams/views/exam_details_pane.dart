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
    return SingleChildScrollView(
      primary: false,
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('考试详情', style: theme.textTheme.titleMedium)),
              if (onClose != null)
                IconButton(
                  tooltip: '关闭考试详情',
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(record.name, style: theme.textTheme.headlineSmall),
          for (final entry in fields.entries)
            if (entry.value != null) ...[
              const SizedBox(height: 14),
              Text(
                entry.key,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              Text(entry.value!, style: theme.textTheme.bodyLarge),
            ],
        ],
      ),
    );
  }
}
