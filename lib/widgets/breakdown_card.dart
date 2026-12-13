import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/category.dart';
import '../theme/app_colors.dart';

/// Donut chart + tappable legend. Tapping a category filters the list.
class BreakdownCard extends StatelessWidget {
  const BreakdownCard({
    super.key,
    required this.entries,
    required this.total,
    required this.selected,
    required this.onSelect,
  });

  final List<MapEntry<Category, double>> entries;
  final double total;
  final Category? selected;
  final ValueChanged<Category> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
      ),
      child: entries.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(12),
              child: Center(
                child: Text(
                  'No expenses in this period',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 120,
                      height: 120,
                      child: CustomPaint(
                        painter: _DonutPainter(entries, total),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Spent',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                              Text(
                                '${entries.length}',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textDark,
                                ),
                              ),
                              const Text(
                                'categories',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        children: entries.take(5).map((e) {
                          final pct = total == 0 ? 0.0 : e.value / total * 100;
                          final isSelected = e.key == selected;
                          return InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => onSelect(e.key),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.primarySoft
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    e.key.icon,
                                    size: 16,
                                    color: e.key.color,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      e.key.label,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${pct.round()}%',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Tap a category to filter the list',
                  style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ],
            ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.entries, this.total);

  final List<MapEntry<Category, double>> entries;
  final double total;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final arcRect = (Offset.zero & size).deflate(stroke / 2);
    var start = -math.pi / 2;

    // light grey ring behind the colored arcs
    canvas.drawArc(
      arcRect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = AppColors.background,
    );

    for (final e in entries) {
      final sweep = total == 0 ? 0.0 : (e.value / total) * math.pi * 2;
      canvas.drawArc(
        arcRect,
        start,
        math.max(sweep - 0.04, 0.01), // tiny gap between slices
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.butt
          ..color = e.key.color,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) => true;
}
