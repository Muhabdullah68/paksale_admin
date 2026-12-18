import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../constants/app_colors.dart';

TextStyle get _axisStyle =>
    GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary);

TextStyle get _tooltipStyle => GoogleFonts.inter(
  fontSize: 12,
  fontWeight: FontWeight.w600,
  color: Colors.white,
);

String rupees(double value) => 'Rs. ${NumberFormat('#,##0').format(value)}';

/// A round step that splits [max] into about four grid lines.
double axisStep(double max) {
  if (max <= 4) return 1;
  final rough = max / 4;
  final power = math
      .pow(10, (math.log(rough) / math.ln10).floor())
      .toDouble();
  for (final m in [1, 2, 5]) {
    if (rough <= m * power) return m * power;
  }
  return 10 * power;
}

/// The axis maximum: the first grid line at or above [max].
double axisMax(double max) {
  final step = axisStep(max);
  return math.max(step, (max / step).ceil() * step);
}

FlGridData _grid(double step) => FlGridData(
  drawVerticalLine: false,
  horizontalInterval: step,
  getDrawingHorizontalLine: (_) =>
      const FlLine(color: AppColors.divider, strokeWidth: 1),
);

class LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  final String? value;
  const LegendDot({
    super.key,
    required this.color,
    required this.label,
    this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        if (value != null) ...[
          const SizedBox(width: 6),
          Text(
            value!,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ],
    );
  }
}

class ChartSeries {
  final String label;
  final Color color;
  final List<int> values;
  const ChartSeries(this.label, this.color, this.values);

  int get total => values.fold(0, (a, b) => a + b);
}

/// Bars over time, one bar per series in each step, all on one count axis.
/// Counts are whole events per day or week, so bars read better than lines
/// that zig-zag between zero and one.
class CountBarChart extends StatelessWidget {
  final List<DateTime> starts;
  final List<ChartSeries> series;
  final bool weekly;

  const CountBarChart({
    super.key,
    required this.starts,
    required this.series,
    required this.weekly,
  });

  @override
  Widget build(BuildContext context) {
    final peak = series
        .expand((s) => s.values)
        .fold<int>(0, math.max)
        .toDouble();
    final step = axisStep(peak);
    final day = DateFormat('d MMM');
    return Semantics(
      label: series.map((s) => '${s.label}: ${s.total}').join(', '),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final plotWidth = math.max(1.0, constraints.maxWidth - 36);
          final perStep = plotWidth / starts.length;
          // Room for the bars of one step, with a gap to the next step.
          final rod = ((perStep * 0.72 - 2 * (series.length - 1)) / series.length)
              .clamp(2.0, 16.0);
          final labels = math.max(2, constraints.maxWidth ~/ 80);
          final every = math.max(1, (starts.length / labels).ceil());
          return BarChart(
            BarChartData(
              minY: 0,
              maxY: axisMax(peak),
              alignment: BarChartAlignment.spaceAround,
              gridData: _grid(step),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: step,
                    reservedSize: 32,
                    getTitlesWidget: (v, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(v.toInt().toString(), style: _axisStyle),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (v, meta) {
                      final i = v.round();
                      // Count back from the last step so today is labelled.
                      final fromEnd = starts.length - 1 - i;
                      if (i < 0 || fromEnd < 0 || fromEnd % every != 0) {
                        return const SizedBox.shrink();
                      }
                      return SideTitleWidget(
                        meta: meta,
                        fitInside: SideTitleFitInsideData.fromTitleMeta(
                          meta,
                          distanceFromEdge: 0,
                        ),
                        child: Text(day.format(starts[i]), style: _axisStyle),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => AppColors.sidebarBackground,
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  // One tooltip per step, naming every series.
                  getTooltipItem: (group, _, _, rodIndex) => rodIndex != 0
                      ? null
                      : BarTooltipItem(
                          '${weekly ? 'Week of ' : ''}${day.format(starts[group.x])}\n',
                          _tooltipStyle.copyWith(fontWeight: FontWeight.w400),
                          children: [
                            for (final (i, s) in series.indexed)
                              TextSpan(
                                text: '${i == 0 ? '' : '\n'}${s.label}: ${s.values[group.x]}',
                                style: _tooltipStyle,
                              ),
                          ],
                        ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < starts.length; i++)
                  BarChartGroupData(
                    x: i,
                    barsSpace: 2,
                    barRods: [
                      for (final s in series)
                        BarChartRodData(
                          toY: s.values[i].toDouble(),
                          color: s.color,
                          width: rod,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(math.min(4, rod / 2)),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class StatusSlice {
  final String label;
  final int value;
  final Color color;
  const StatusSlice(this.label, this.value, this.color);
}

/// Ring with the total in the middle and every part named beside it.
class StatusRing extends StatelessWidget {
  final List<StatusSlice> slices;
  final String totalLabel;
  const StatusRing({super.key, required this.slices, required this.totalLabel});

  @override
  Widget build(BuildContext context) {
    final total = slices.fold<int>(0, (a, s) => a + s.value);
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 24,
      runSpacing: 16,
      children: [
        SizedBox.square(
          dimension: 168,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  startDegreeOffset: -90,
                  centerSpaceRadius: 58,
                  sectionsSpace: 2,
                  sections: [
                    for (final s in slices)
                      if (s.value > 0)
                        PieChartSectionData(
                          value: s.value.toDouble(),
                          color: s.color,
                          radius: 22,
                          showTitle: false,
                        ),
                    if (total == 0)
                      PieChartSectionData(
                        value: 1,
                        color: AppColors.divider,
                        radius: 22,
                        showTitle: false,
                      ),
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$total',
                    style: GoogleFonts.inter(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(totalLabel, style: _axisStyle),
                ],
              ),
            ],
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            for (final s in slices)
              LegendDot(color: s.color, label: s.label, value: '${s.value}'),
          ],
        ),
      ],
    );
  }
}

/// Labelled horizontal bars in one colour, scaled to the largest.
class RankedBars extends StatelessWidget {
  final List<MapEntry<String, int>> entries;
  const RankedBars({super.key, required this.entries});

  @override
  Widget build(BuildContext context) {
    final peak = entries.fold<int>(1, (m, e) => math.max(m, e.value));
    return Column(
      spacing: 14,
      children: [
        for (final e in entries)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      e.key,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    '${e.value}',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              FractionallySizedBox(
                widthFactor: e.value / peak,
                child: Container(
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AppColors.chartMaroon,
                    borderRadius: BorderRadius.horizontal(
                      right: Radius.circular(4),
                    ),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// One part of a stacked monthly bar, such as delivered or still open.
class MoneySeries {
  final String label;
  final Color color;
  final List<double> values;
  const MoneySeries(this.label, this.color, this.values);

  double get total => values.fold(0, (a, b) => a + b);
}

/// Rupee value per month, each bar split into [series] from the bottom up.
class StackedMonthChart extends StatelessWidget {
  final List<DateTime> months;
  final List<MoneySeries> series;
  const StackedMonthChart({
    super.key,
    required this.months,
    required this.series,
  });

  @override
  Widget build(BuildContext context) {
    final sums = [
      for (var i = 0; i < months.length; i++)
        series.fold<double>(0, (t, s) => t + s.values[i]),
    ];
    final peak = sums.fold<double>(0, math.max);
    final top = peak == 0 ? 1000.0 : axisMax(peak);
    final step = peak == 0 ? 250.0 : axisStep(peak);
    final short = NumberFormat.compact();
    return Semantics(
      label: 'Order value by month. '
          '${series.map((s) => '${s.label} ${rupees(s.total)}').join(', ')}',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth / months.length < 44;
          return BarChart(
            BarChartData(
              maxY: top,
              gridData: _grid(step),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: step,
                    reservedSize: 44,
                    getTitlesWidget: (v, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(short.format(v), style: _axisStyle),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (v, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(
                        DateFormat(narrow ? 'MMMMM' : 'MMM')
                            .format(months[v.toInt()]),
                        style: _axisStyle,
                      ),
                    ),
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => AppColors.sidebarBackground,
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipItem: (group, _, _, _) => BarTooltipItem(
                    '${DateFormat('MMMM yyyy').format(months[group.x])}\n',
                    _tooltipStyle.copyWith(fontWeight: FontWeight.w400),
                    children: [
                      for (final s in series)
                        TextSpan(
                          text: '${s.label}: ${rupees(s.values[group.x])}\n',
                          style: _tooltipStyle,
                        ),
                      TextSpan(
                        text: 'Total: ${rupees(sums[group.x])}',
                        style: _tooltipStyle,
                      ),
                    ],
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < months.length; i++)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: sums[i],
                        width: narrow ? 12 : 22,
                        color: Colors.transparent,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                        rodStackItems: _stack(i),
                      ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Parts of month [i], with a thin white line between them.
  List<BarChartRodStackItem> _stack(int i) {
    final items = <BarChartRodStackItem>[];
    var from = 0.0;
    for (final s in series) {
      final v = s.values[i];
      if (v <= 0) continue;
      items.add(BarChartRodStackItem(
        from,
        from + v,
        s.color,
        const BorderSide(color: Colors.white, width: 1),
      ));
      from += v;
    }
    return items;
  }
}

/// A number that counts up from zero when it first appears.
class AnimatedNumber extends StatelessWidget {
  final num value;
  final TextStyle style;
  final String Function(num value)? format;
  const AnimatedNumber(this.value, {super.key, required this.style, this.format});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(
        format?.call(v) ?? NumberFormat.decimalPattern().format(v.round()),
        style: style,
      ),
    );
  }
}

/// A small filled trend line without axes, for a headline tile.
class Sparkline extends StatelessWidget {
  final List<num> values;
  final Color color;
  const Sparkline({super.key, required this.values, required this.color});

  @override
  Widget build(BuildContext context) {
    if (values.length < 2) return const SizedBox.shrink();
    final peak = values.fold<num>(0, (a, b) => math.max(a, b)).toDouble();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => LineChart(
        LineChartData(
          minY: 0,
          maxY: peak == 0 ? 1 : peak * 1.15,
          gridData: const FlGridData(show: false),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          lineTouchData: const LineTouchData(enabled: false),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (var i = 0; i < values.length; i++)
                  FlSpot(i.toDouble(), values[i].toDouble() * t),
              ],
              isCurved: true,
              preventCurveOverShooting: true,
              color: color,
              barWidth: 2,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [color.withValues(alpha: 0.30), color.withValues(alpha: 0.0)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Running totals over time as smooth filled curves on one count axis.
class GrowthChart extends StatelessWidget {
  final List<DateTime> starts;
  final List<ChartSeries> series;
  const GrowthChart({super.key, required this.starts, required this.series});

  @override
  Widget build(BuildContext context) {
    final peak = series.expand((s) => s.values).fold<int>(0, math.max).toDouble();
    final step = axisStep(peak);
    final day = DateFormat('d MMM');
    return Semantics(
      label: series.map((s) => '${s.label}: ${s.values.isEmpty ? 0 : s.values.last}').join(', '),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final labels = math.max(2, constraints.maxWidth ~/ 80);
          final every = math.max(1, (starts.length / labels).ceil());
          return TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            builder: (context, t, _) => LineChart(
              LineChartData(
                minY: 0,
                maxY: axisMax(peak),
                gridData: _grid(step),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: step,
                      reservedSize: 36,
                      getTitlesWidget: (v, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text(v.toInt().toString(), style: _axisStyle),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      reservedSize: 28,
                      getTitlesWidget: (v, meta) {
                        final i = v.round();
                        final fromEnd = starts.length - 1 - i;
                        if (i < 0 || fromEnd < 0 || fromEnd % every != 0) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          meta: meta,
                          fitInside: SideTitleFitInsideData.fromTitleMeta(meta, distanceFromEdge: 0),
                          child: Text(day.format(starts[i]), style: _axisStyle),
                        );
                      },
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => AppColors.sidebarBackground,
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipItems: (spots) => [
                      for (final spot in spots)
                        LineTooltipItem(
                          spot == spots.first ? '${day.format(starts[spot.x.round()])}\n' : '',
                          _tooltipStyle.copyWith(fontWeight: FontWeight.w400),
                          children: [
                            TextSpan(
                              text: '${series[spot.barIndex].label}: '
                                  '${series[spot.barIndex].values[spot.x.round()]}',
                              style: _tooltipStyle,
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                lineBarsData: [
                  for (final s in series)
                    LineChartBarData(
                      spots: [
                        for (var i = 0; i < s.values.length; i++)
                          FlSpot(i.toDouble(), s.values[i] * t),
                      ],
                      isCurved: true,
                      preventCurveOverShooting: true,
                      color: s.color,
                      barWidth: 3,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [s.color.withValues(alpha: 0.28), s.color.withValues(alpha: 0.0)],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// One bar split by share, with each part named and given as a percent.
class SplitBar extends StatelessWidget {
  final List<StatusSlice> parts;
  const SplitBar({super.key, required this.parts});

  @override
  Widget build(BuildContext context) {
    final total = parts.fold<int>(0, (a, p) => a + p.value);
    final shown = parts.where((p) => p.value > 0).toList();
    String pct(int v) => total == 0 ? '0%' : '${(v * 100 / total).round()}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 14,
            child: total == 0
                ? const ColoredBox(color: AppColors.divider)
                : TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (context, t, _) => Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 2,
                      children: [
                        for (final p in shown)
                          Expanded(
                            flex: math.max(1, (p.value * 1000 * t).round()),
                            child: ColoredBox(color: p.color),
                          ),
                        if (t < 1)
                          Expanded(
                            flex: math.max(1, (total * 1000 * (1 - t)).round()),
                            child: const ColoredBox(color: AppColors.divider),
                          ),
                      ],
                    ),
                  ),
          ),
        ),
        Wrap(
          spacing: 18,
          runSpacing: 8,
          children: [
            for (final p in parts) LegendDot(color: p.color, label: p.label, value: '${p.value} · ${pct(p.value)}'),
          ],
        ),
      ],
    );
  }
}
