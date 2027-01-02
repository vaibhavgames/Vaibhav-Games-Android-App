import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/constants.dart';
import 'package:vaibhav_games/src/styles/styles.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';

/// Lichess Mobile v2 inset grouped section: rounded borderless surface container
/// with subtle hairline dividers between rows, optional header, and footer.
class ListSection extends StatelessWidget {
  const ListSection({
    super.key,
    required this.children,
    this.header,
    this.headerTrailing,
    this.footer,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
    this.dividerIndent = 16,
    this.backgroundColor,
    this.clipBehavior = Clip.antiAlias,
  });

  final List<Widget> children;
  final String? header;
  final Widget? headerTrailing;
  final String? footer;
  final EdgeInsetsGeometry margin;
  final double dividerIndent;
  final Color? backgroundColor;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final separated = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        separated.add(
          Divider(
            height: 0.75,
            thickness: 0.75,
            indent: dividerIndent,
            endIndent: 0,
            color: palette.borderSubtle,
          ),
        );
      }
      separated.add(children[i]);
    }

    return Padding(
      padding: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      header!,
                      style: Styles.sectionHeader.copyWith(
                        color: palette.textMuted,
                      ),
                    ),
                  ),
                  ?headerTrailing,
                ],
              ),
            ),
          Material(
            color: backgroundColor ?? palette.surface,
            borderRadius: BorderRadius.circular(kCardRadius),
            clipBehavior: clipBehavior,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: separated,
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(
                footer!,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: palette.textMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Clean section label matching Lichess Mobile v2 typography hierarchy.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(20, 0, 20, 8),
  });

  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Styles.sectionHeader.copyWith(color: palette.textMuted),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
