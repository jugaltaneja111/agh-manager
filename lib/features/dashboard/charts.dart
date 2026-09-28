import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/formatters.dart';

class QueriesBarChart extends StatelessWidget {
  const QueriesBarChart({
    super.key,
    required this.queries,
    required this.blocked,
    this.height = 200,
  });

  final List<int> queries;
  final List<int> blocked;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maxValue = [
      ...queries,
      ...blocked,
    ].fold<int>(0, (max, value) => value > max ? value : max);

    if (maxValue <= 0) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            'No traffic recorded in this period',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      );
    }

    final step = (queries.length / 6).ceil().clamp(1, 1000).toInt();

    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          maxY: maxValue * 1.15,
          alignment: BarChartAlignment.spaceAround,
          barTouchData: BarTouchData(enabled: false),
          gridData: FlGridData(show: true, drawVerticalLine: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 42,
                getTitlesWidget: (value, meta) => Text(
                  formatCompactCount(value),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= queries.length) {
                    return const SizedBox.shrink();
                  }
                  if (index % step != 0) return const SizedBox.shrink();
                  return Text(
                    _labelForIndex(index),
                    style: Theme.of(context).textTheme.labelSmall,
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (var index = 0; index < queries.length; index++)
              BarChartGroupData(
                x: index,
                barRods: [
                  BarChartRodData(
                    toY: queries[index].toDouble(),
                    color: scheme.primary,
                    width: 3,
                    borderRadius: BorderRadius.circular(2),
                  ),
                  BarChartRodData(
                    toY: (index < blocked.length ? blocked[index] : 0)
                        .toDouble(),
                    color: scheme.error,
                    width: 3,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  String _labelForIndex(int index) {
    final now = DateTime.now();
    final hoursAgo = queries.length - index;
    final moment = now.subtract(Duration(hours: hoursAgo));
    return formatClock(moment);
  }
}

class TopBreakdownChart extends StatelessWidget {
  const TopBreakdownChart({
    super.key,
    required this.data,
    required this.maxItems,
    this.height = 180,
    this.emptyLabel = 'Nothing recorded yet',
  });

  final Map<String, num> data;
  final int maxItems;
  final double height;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final entries = data.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final selected = entries.take(maxItems).toList();
    final total = entries.fold<double>(0, (sum, entry) => sum + entry.value);

    if (selected.isEmpty || total <= 0) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            emptyLabel,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      );
    }

    final palette = <Color>[
      scheme.primary,
      scheme.tertiary,
      scheme.secondary,
      scheme.error,
      scheme.primaryContainer,
      scheme.tertiaryContainer,
      scheme.secondaryContainer,
    ];

    return SizedBox(
      height: height,
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 28,
                sections: [
                  for (var index = 0; index < selected.length; index++)
                    PieChartSectionData(
                      value: selected[index].value.toDouble(),
                      color: palette[index % palette.length],
                      radius: 48,
                      title: formatPercent(
                        selected[index].value / total,
                        digits: 0,
                      ),
                      titleStyle: TextStyle(
                        fontSize: 10,
                        color: scheme.onPrimary,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: ListView(
              children: [
                for (var index = 0; index < selected.length; index++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: palette[index % palette.length],
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            selected[index].key,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        Text(
                          formatCompactCount(selected[index].value),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
