
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/category.dart';
import '../theme/app_colors.dart';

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
    final colors = AppColors.of(context);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.border),
      ),
      child: entries.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(12),
              child: Center(
                child: Text(
                  'No expenses in this period',
                  style: TextStyle(color: colors.textMuted),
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
                        painter: _DonutPainter(
                          entries,
                          total,
                          colors.border,
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Spent',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: colors.textMuted,
                                ),
                              ),
                              Text(
                                '${entries.length}',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: colors.textDark,
                                ),
                              ),
                              Text(
                                'categories',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: colors.textMuted,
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
                          final pct =
                              total == 0 ? 0.0 : e.value / total * 100;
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
                                    ? colors.primarySoft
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
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: colors.textDark,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${pct.round()}%',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: colors.textDark,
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
                Text(
                  'Tap a category to filter the list',
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.entries, this.total, this.emptyRingColor);

  final List<MapEntry<Category, double>> entries;
  final double total;
  final Color emptyRingColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final arcRect = (Offset.zero & size).deflate(stroke / 2);
    var start = -math.pi / 2;

    canvas.drawArc(
      arcRect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = emptyRingColor,
    );

    for (final e in entries) {
      final sweep = total == 0 ? 0.0 : (e.value / total) * math.pi * 2;

      canvas.drawArc(
        arcRect,
        start,
        math.max(sweep - 0.04, 0.01),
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
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.entries != entries ||
        oldDelegate.total != total ||
        oldDelegate.emptyRingColor != emptyRingColor;
  }
}
