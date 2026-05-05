import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/app_colors.dart';

class TrackerBarChart extends StatelessWidget {
  final List<String> labels;
  final Map<String, Map<String, int>> stackedData;
  final Map<String, Color> colors;
  final Color textColor;

  const TrackerBarChart({
    super.key,
    required this.labels,
    required this.stackedData,
    required this.colors,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    int maxTotal = 1;

    for (var unit in stackedData.values) {
      int sum = unit.values.fold(0, (a, b) => a + b);
      if (sum > maxTotal) maxTotal = sum;
    }

    const double minChartWidth = 600;
    const double barSlotWidth = 58;
    const double maxBarWidth = 34;

    final double calculatedChartWidth = labels.length * barSlotWidth;
    final double chartWidth =
        calculatedChartWidth < minChartWidth ? minChartWidth : calculatedChartWidth;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 300),
      child: CupertinoScrollbar(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Container(
            width: chartWidth,
            padding: const EdgeInsets.only(
              top: 20,
              right: 20,
              bottom: 10,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: labels.map((label) {
                final Map<String, int> folderCounts = stackedData[label] ?? {};
                final int barTotal =
                    folderCounts.values.fold(0, (a, b) => a + b);

                return SizedBox(
                  width: barSlotWidth,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        SizedBox(
                          height: 16,
                          child: barTotal > 0
                              ? Text(
                                  '$barTotal',
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: textColor.withOpacity(0.5),
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(height: 4),
                        Expanded(
                          child: Center(
                            child: SizedBox(
                              width: maxBarWidth,
                              child: FractionallySizedBox(
                                heightFactor:
                                    (barTotal / maxTotal).clamp(0.01, 1.0),
                                alignment: Alignment.bottomCenter,
                                child: ClipRRect(
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: folderCounts.entries.map((e) {
                                      return Flexible(
                                        flex: e.value,
                                        child: Container(
                                          width: double.infinity,
                                          color: colors[e.key] ?? customGrayBlue,
                                          margin: const EdgeInsets.only(top: 1),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: barSlotWidth,
                          child: Text(
                            label,
                            style: GoogleFonts.inter(
                              fontSize: 9,
                              color: textColor.withOpacity(0.4),
                            ),
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}