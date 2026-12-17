import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';

/// Below this width screens use their phone layout.
const double phoneBreakpoint = 700;

bool isPhone(BuildContext context) =>
    MediaQuery.sizeOf(context).width < phoneBreakpoint;

EdgeInsets pagePadding(BuildContext context) => EdgeInsets.symmetric(
      horizontal: isPhone(context) ? 16 : 32,
      vertical: 24,
    );

/// Title and subtitle with [actions] on the right, or below them when there is
/// not enough room side by side.
class PageHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> actions;

  const PageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 900;
        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.playfairDisplay(
                fontSize: narrow ? 26 : 32,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        );
        final buttons = Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: actions,
        );
        if (actions.isEmpty) return heading;
        if (narrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [heading, const SizedBox(height: 16), buttons],
          );
        }
        return Row(
          children: [
            Expanded(child: heading),
            const SizedBox(width: 16),
            buttons,
          ],
        );
      },
    );
  }
}

/// Children side by side (sized by [flex]), or one under another when [stack].
class ResponsiveRow extends StatelessWidget {
  final bool stack;
  final double spacing;
  final List<int>? flex;
  final List<Widget> children;

  const ResponsiveRow({
    super.key,
    required this.stack,
    required this.spacing,
    this.flex,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    if (stack) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: spacing,
        children: children,
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: spacing,
      children: [
        for (var i = 0; i < children.length; i++)
          Expanded(flex: flex?[i] ?? 1, child: children[i]),
      ],
    );
  }
}
