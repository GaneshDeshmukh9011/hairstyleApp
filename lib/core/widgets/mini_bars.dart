import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// A tiny dependency-free bar chart.
class MiniBars extends StatelessWidget {
  const MiniBars({super.key, required this.values, required this.labels, this.height = 120});
  final List<double> values;
  final List<String> labels;
  final double height;

  @override
  Widget build(BuildContext context) {
    double maxV = 0;
    for (final v in values) {
      if (v > maxV) maxV = v;
    }
    return SizedBox(
      height: height + 36,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(values[i] == 0 ? '' : values[i].round().toString(),
                      style: const TextStyle(fontSize: 10, color: AppColors.grey)),
                  const SizedBox(height: 2),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    height: maxV == 0 ? 2 : (values[i] / maxV * height).clamp(2.0, height),
                    decoration: BoxDecoration(
                      color: AppColors.gold,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(labels[i], style: const TextStyle(fontSize: 11)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
