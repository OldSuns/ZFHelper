import 'package:flutter/material.dart';

/// Smooth sliding-thumb segmented control shared across academic views.
class SlidingSegmentedControl<T> extends StatelessWidget {
  const SlidingSegmentedControl({
    required this.values,
    required this.selected,
    required this.onChanged,
    required this.itemBuilder,
    this.compact = false,
    this.outlined = false,
    super.key,
  });

  final List<T> values;
  final T selected;
  final ValueChanged<T> onChanged;
  final Widget Function(BuildContext context, T value, bool selected)
  itemBuilder;
  final bool compact;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final count = values.length;
    final index = values.indexOf(selected).clamp(0, count - 1);
    final outerRadius = compact ? 11.0 : 14.0;
    final innerRadius = compact ? 8.0 : 10.0;
    final pad = compact ? 3.0 : 4.0;
    final alignmentX = count <= 1 ? 0.0 : -1.0 + (2.0 * index) / (count - 1);
    final thumbColor = Color.alphaBlend(
      Colors.white.withValues(alpha: isDark ? 0.055 : 0.76),
      colors.surface,
    );
    final baseStyle =
        (compact ? theme.textTheme.labelMedium : theme.textTheme.labelLarge) ??
        const TextStyle();

    return Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(outerRadius),
        border: outlined ? Border.all(color: colors.outlineVariant) : null,
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              alignment: Alignment(alignmentX, 0),
              duration: Duration(milliseconds: compact ? 210 : 240),
              curve: Curves.easeOutCubic,
              child: FractionallySizedBox(
                widthFactor: 1 / count,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: thumbColor,
                    borderRadius: BorderRadius.circular(innerRadius),
                    border: Border.all(
                      color: colors.primary.withValues(
                        alpha: isDark ? 0.30 : 0.24,
                      ),
                    ),
                    boxShadow: compact
                        ? null
                        : [
                            BoxShadow(
                              color: colors.shadow.withValues(
                                alpha: isDark ? 0.30 : 0.08,
                              ),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ],
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final value in values)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: value == selected,
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(innerRadius),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(innerRadius),
                        splashFactory: NoSplash.splashFactory,
                        overlayColor: WidgetStateProperty.resolveWith((s) {
                          if (value == selected) return Colors.transparent;
                          if (s.contains(WidgetState.pressed)) {
                            return colors.onSurface.withValues(alpha: 0.055);
                          }
                          if (s.contains(WidgetState.hovered)) {
                            return colors.onSurface.withValues(alpha: 0.03);
                          }
                          return Colors.transparent;
                        }),
                        onTap: () => onChanged(value),
                        child: Container(
                          constraints: BoxConstraints(
                            minHeight: compact ? 26 : 38,
                          ),
                          padding: EdgeInsets.symmetric(
                            horizontal: compact ? 4 : 10,
                            vertical: compact ? 0 : 6,
                          ),
                          alignment: Alignment.center,
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            style: baseStyle.copyWith(
                              fontSize: compact ? 12 : null,
                              fontWeight: value == selected
                                  ? FontWeight.w700
                                  : (compact
                                        ? FontWeight.w500
                                        : FontWeight.w600),
                              color: value == selected
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                              height: 1.2,
                            ),
                            child: itemBuilder(
                              context,
                              value,
                              value == selected,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
