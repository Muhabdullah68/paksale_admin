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

/// Lines over time, one per series, all on the same count axis.
class CountLineChart extends StatelessWidget {
  final List<DateTime> starts;
  final List<ChartSeries> series;
  final bool weekly;

  const CountLineChart({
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
          final labels = math.max(2, constraints.maxWidth ~/ 80);
          final every = math.max(1, (starts.length / labels).ceil());
          return LineChart(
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
                    interval: 1,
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
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) => AppColors.sidebarBackground,
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipItems: (spots) => [
                    for (final spot in spots)
                      LineTooltipItem(
                        spot == spots.first
                            ? '${weekly ? 'Week of ' : ''}'
                                  '${day.format(starts[spot.x.round()])}\n'
                            : '',
                        _tooltipStyle.copyWith(fontWeight: FontWeight.w400),
                        children: [
                          TextSpan(
                            text:
                                '${series[spot.barIndex].label}: '
                                '${spot.y.toInt()}',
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
                        FlSpot(i.toDouble(), s.values[i].toDouble()),
                    ],
                    color: s.color,
                    barWidth: 2,
                    dotData: FlDotData(show: starts.length <= 14),
                    belowBarData: BarAreaData(
                      show: true,
                      color: s.color.withValues(alpha: 0.07),
                    ),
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

/// Rupee value per month.
class MonthlyValueChart extends StatelessWidget {
  final List<DateTime> months;
  final List<double> values;
  const MonthlyValueChart({
    super.key,
    required this.months,
    required this.values,
  });

  @override
  Widget build(BuildContext context) {
    final peak = values.fold<double>(0, math.max);
    final top = peak == 0 ? 1000.0 : axisMax(peak);
    final step = peak == 0 ? 250.0 : axisStep(peak);
    final short = NumberFormat.compact();
    return Semantics(
      label: 'Order value by month',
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
                        DateFormat(
                          narrow ? 'MMMMM' : 'MMM',
                        ).format(months[v.toInt()]),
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
                  getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                    '${DateFormat('MMMM yyyy').format(months[group.x])}\n'
                    '${rupees(rod.toY)}',
                    _tooltipStyle,
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < values.length; i++)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: values[i],
                        color: AppColors.chartMaroon,
                        width: narrow ? 12 : 22,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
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
