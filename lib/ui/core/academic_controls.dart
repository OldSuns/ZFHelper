import 'package:flutter/material.dart';

/// Shared term-picker trigger button used by both Exams and Grades.
class AcademicTermButton extends StatelessWidget {
  const AcademicTermButton({
    required this.label,
    required this.tooltip,
    required this.highlighted,
    required this.onTap,
    super.key,
  });

  final String label;
  final String tooltip;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      label: tooltip,
      child: Material(
        color: colors.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 34),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(11, 5, 7, 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: highlighted ? colors.primary : colors.onSurface,
                        height: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: highlighted
                        ? colors.primary
                        : colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared rounded search field used by both Exams and Grades.
class AcademicSearchField extends StatelessWidget {
  const AcademicSearchField({
    required this.controller,
    required this.hintText,
    required this.hasQuery,
    required this.onChanged,
    required this.onClear,
    this.focusNode,
    this.fieldKey,
    super.key,
  });

  final TextEditingController controller;
  final String hintText;
  final bool hasQuery;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final FocusNode? focusNode;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    return TextField(
      key: fieldKey,
      controller: controller,
      focusNode: focusNode,
      textInputAction: TextInputAction.search,
      onChanged: onChanged,
      style: theme.textTheme.bodyMedium?.copyWith(fontSize: 14),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: theme.textTheme.bodyMedium?.copyWith(
          fontSize: 13.5,
          color: colors.onSurfaceVariant.withValues(alpha: 0.78),
        ),
        isDense: true,
        filled: true,
        fillColor: colors.surfaceContainer,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 18,
          color: colors.onSurfaceVariant,
        ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 36,
          minHeight: 36,
        ),
        suffixIcon: hasQuery
            ? IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onClear,
                icon: const Icon(
                  Icons.close_rounded,
                  size: 17,
                  semanticLabel: '清空搜索',
                ),
              )
            : null,
        suffixIconConstraints: const BoxConstraints(
          minWidth: 34,
          minHeight: 34,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.primary, width: 1.5),
        ),
      ),
    );
  }
}

/// Shared compact rounded popup-menu icon button matching [AcademicSearchField].
class AcademicIconMenuButton<T> extends StatelessWidget {
  const AcademicIconMenuButton({
    required this.tooltip,
    required this.icon,
    required this.onSelected,
    required this.itemBuilder,
    this.active = false,
    super.key,
  });

  final String tooltip;
  final IconData icon;
  final ValueChanged<T> onSelected;
  final PopupMenuItemBuilder<T> itemBuilder;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: tooltip,
      child: PopupMenuButton<T>(
        tooltip: '',
        onSelected: onSelected,
        borderRadius: BorderRadius.circular(12),
        itemBuilder: itemBuilder,
        child: SizedBox(
          width: 38,
          height: 38,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: active ? colors.primaryContainer : colors.surfaceContainer,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active
                    ? colors.primary.withValues(alpha: 0.35)
                    : colors.outlineVariant,
              ),
            ),
            child: Icon(
              icon,
              size: 19,
              color: active ? colors.primary : colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared selection sheet for term and saved-account pickers.
class AcademicChoiceSheet extends StatelessWidget {
  const AcademicChoiceSheet({
    required this.title,
    required this.children,
    super.key,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '关闭$title',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              primary: false,
              padding: EdgeInsets.fromLTRB(
                10,
                8,
                10,
                16 + MediaQuery.paddingOf(context).bottom,
              ),
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

/// Rounded option row inside [AcademicChoiceSheet].
class AcademicChoiceTile extends StatelessWidget {
  const AcademicChoiceTile({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: ListTile(
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        tileColor: selected ? colors.primaryContainer : null,
        title: Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? colors.primary : colors.onSurface,
          ),
        ),
        selected: selected,
        trailing: selected
            ? Icon(Icons.check_rounded, size: 19, color: colors.primary)
            : null,
        onTap: onTap,
      ),
    );
  }
}

/// Unified centered empty-state block used by Exams and Grades.
class AcademicEmptyState extends StatelessWidget {
  const AcademicEmptyState({
    required this.icon,
    required this.title,
    this.message,
    this.action,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 28, color: colors.primary),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          if (message case final text?) ...[
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
          if (action case final button?) ...[
            SizedBox(height: message == null ? 8 : 18),
            button,
          ],
        ],
      ),
    );
  }
}

/// Rounded bordered header button that opens an anchored Catppuccin popover.
class AcademicPopoverButton extends StatefulWidget {
  const AcademicPopoverButton({
    required this.tooltip,
    required this.menuBuilder,
    this.listenable,
    this.icon = Icons.more_horiz_rounded,
    this.width = 266,
    super.key,
  });

  final String tooltip;
  final List<Widget> Function(BuildContext context, VoidCallback close)
  menuBuilder;
  final Listenable? listenable;
  final IconData icon;
  final double width;

  @override
  State<AcademicPopoverButton> createState() => _AcademicPopoverButtonState();
}

class _AcademicPopoverButtonState extends State<AcademicPopoverButton> {
  bool _open = false;

  Future<void> _show() async {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final origin = box.localToGlobal(Offset.zero);
    final anchor = origin & box.size;
    setState(() => _open = true);
    try {
      await Navigator.of(context).push<void>(
        _AcademicPopoverRoute(
          anchor: anchor,
          width: widget.width,
          listenable: widget.listenable,
          menuBuilder: widget.menuBuilder,
        ),
      );
    } finally {
      if (mounted) setState(() => _open = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      expanded: _open,
      label: widget.tooltip,
      child: Material(
        color: _open ? colors.primaryContainer : colors.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(
            color: _open
                ? colors.primary.withValues(alpha: 0.42)
                : colors.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _show,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(
              widget.icon,
              size: 20,
              color: _open ? colors.primary : colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _AcademicPopoverRoute extends PopupRoute<void> {
  _AcademicPopoverRoute({
    required this.anchor,
    required this.width,
    required this.menuBuilder,
    this.listenable,
  });

  final Rect anchor;
  final double width;
  final Listenable? listenable;
  final List<Widget> Function(BuildContext context, VoidCallback close)
  menuBuilder;

  @override
  Color? get barrierColor => Colors.transparent;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => '关闭菜单';

  @override
  Duration get transitionDuration => const Duration(milliseconds: 180);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 130);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final size = media.size;
    final pad = media.padding;
    final maxWidth = (size.width - 24).clamp(0.0, width);
    final maxRight = (size.width - maxWidth - 12).clamp(12.0, double.infinity);
    final right = (size.width - anchor.right).clamp(12.0, maxRight);
    final minTop = pad.top + 8;
    final maxTop = (size.height - pad.bottom - 120).clamp(
      minTop,
      double.infinity,
    );
    final top = (anchor.bottom + 8).clamp(minTop, maxTop);
    final maxHeight = (size.height - top - pad.bottom - 16).clamp(80.0, 520.0);
    final surface = Color.alphaBlend(
      Colors.white.withValues(alpha: isDark ? 0.045 : 0.72),
      colors.surface,
    );
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    void close() {
      if (isCurrent) Navigator.of(context).pop();
    }

    Widget content(BuildContext ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: menuBuilder(ctx, close),
    );

    return Stack(
      children: [
        Positioned(
          top: top,
          right: right,
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              alignment: Alignment.topRight,
              scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: maxWidth,
                  maxWidth: maxWidth,
                  maxHeight: maxHeight,
                ),
                child: Material(
                  color: surface,
                  elevation: isDark ? 12 : 8,
                  shadowColor: colors.shadow.withValues(
                    alpha: isDark ? 0.55 : 0.18,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: colors.outlineVariant),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(8),
                    child: listenable == null
                        ? Builder(builder: content)
                        : ListenableBuilder(
                            listenable: listenable!,
                            builder: (ctx, _) => content(ctx),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Uniform interactive action row inside [AcademicPopoverButton].
class AcademicPopoverItem extends StatelessWidget {
  const AcademicPopoverItem({
    required this.icon,
    required this.label,
    this.trailing,
    this.onTap,
    this.accent = false,
    this.danger = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final String? trailing;
  final VoidCallback? onTap;
  final bool accent;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final enabled = onTap != null;
    final iconColor = !enabled
        ? theme.disabledColor
        : danger
        ? colors.error
        : accent
        ? colors.primary
        : colors.onSurfaceVariant;
    final textColor = !enabled
        ? theme.disabledColor
        : danger
        ? colors.error
        : colors.onSurface;
    final hoverColor = danger
        ? colors.errorContainer
        : accent
        ? colors.primaryContainer
        : colors.onSurface.withValues(alpha: 0.06);

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: hoverColor,
        highlightColor: hoverColor,
        splashColor: hoverColor,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9.5),
          child: Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: 13.5,
                    fontWeight: accent ? FontWeight.w600 : FontWeight.w500,
                    color: textColor,
                    height: 1.2,
                  ),
                ),
              ),
              if (trailing case final hint?) ...[
                const SizedBox(width: 8),
                Text(
                  hint,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: enabled ? colors.outline : theme.disabledColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Hairline divider inside [AcademicPopoverButton].
class AcademicPopoverDivider extends StatelessWidget {
  const AcademicPopoverDivider({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
    child: Divider(
      height: 1,
      color: Theme.of(context).colorScheme.outlineVariant,
    ),
  );
}

/// Subtle section caption inside [AcademicPopoverButton].
class AcademicPopoverSectionLabel extends StatelessWidget {
  const AcademicPopoverSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.outline,
      ),
    ),
  );
}
