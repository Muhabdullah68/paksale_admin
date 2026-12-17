import 'package:flutter/material.dart';

/// Below this width screens use their phone layout.
const double phoneBreakpoint = 700;

bool isPhone(BuildContext context) =>
    MediaQuery.sizeOf(context).width < phoneBreakpoint;

EdgeInsets pagePadding(BuildContext context) => isPhone(context)
    ? const EdgeInsets.fromLTRB(14, 14, 14, 20)
    : const EdgeInsets.fromLTRB(28, 24, 28, 28);

/// Filters and buttons above a list, with an optional [search] box.
///
/// Wide screens show everything on one line. On phones the search box gets a
/// line of its own and the filters scroll sideways below it, which leaves the
/// rest of the screen to the list.
class FilterBar extends StatelessWidget {
  final Widget? search;
  final List<Widget> children;

  const FilterBar({super.key, this.search, required this.children});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 860) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              ?search,
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(spacing: 8, children: children),
              ),
            ],
          );
        }
        return Row(
          spacing: 10,
          children: [
            if (search != null)
              SizedBox(width: 320, child: search)
            else
              const Spacer(),
            if (search != null) const Spacer(),
            ...children,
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
