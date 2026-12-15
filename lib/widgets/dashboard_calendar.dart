
import 'package:flutter/material.dart';

import '../state/expense_store.dart';
import '../theme/app_colors.dart';

class DashboardCalendar extends StatefulWidget {
  const DashboardCalendar({super.key});

  @override
  State<DashboardCalendar> createState() => _DashboardCalendarState();
}

class _DashboardCalendarState extends State<DashboardCalendar> {
  late DateTime _displayedMonth;
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();
    _displayedMonth = DateTime(now.year, now.month);
  }

  void _changeMonth(int amount) {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + amount,
      );
    });
  }

  String _monthName(int month) {
    const months = [
      'January', 'February', 'March', 'April',
      'May', 'June', 'July', 'August',
      'September', 'October', 'November', 'December',
    ];

    return months[month - 1];
  }

  String _weekdayName(int weekday) {
    const weekdays = [
      'Monday', 'Tuesday', 'Wednesday',
      'Thursday', 'Friday', 'Saturday', 'Sunday',
    ];

    return weekdays[weekday - 1];
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final today = DateTime.now();
        final selectedDate = store.selectedDate;
        final displayedDate = selectedDate ?? today;

        final firstDay = DateTime(
          _displayedMonth.year,
          _displayedMonth.month,
          1,
        );

        final startingOffset = firstDay.weekday - 1;

        final daysInMonth = DateTime(
          _displayedMonth.year,
          _displayedMonth.month + 1,
          0,
        ).day;

        final totalCells =
            ((startingOffset + daysInMonth + 6) ~/ 7) * 7;

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_weekdayName(displayedDate.weekday)}, '
                          '${_monthName(displayedDate.month)} '
                          '${displayedDate.day}, ${displayedDate.year}',
                          style: TextStyle(
                            color: colors.textDark,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          selectedDate == null ? 'Today' : 'Selected date',
                          style: TextStyle(
                            color: colors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _isExpanded = !_isExpanded;

                        if (_isExpanded) {
                          final date = store.selectedDate ?? DateTime.now();
                          _displayedMonth = DateTime(date.year, date.month);
                        }
                      });
                    },
                    icon: Icon(
                      _isExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.calendar_month_rounded,
                      size: 19,
                    ),
                    label: Text(_isExpanded ? 'Hide calendar' : 'Calendar'),
                  ),
                ],
              ),

              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                child: _isExpanded
                    ? Column(
                        children: [
                          const SizedBox(height: 14),

                          Row(
                            children: [
                              IconButton(
                                onPressed: () => _changeMonth(-1),
                                icon: Icon(
                                  Icons.chevron_left_rounded,
                                  color: colors.textDark,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  '${_monthName(_displayedMonth.month)} '
                                  '${_displayedMonth.year}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: colors.textDark,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () => _changeMonth(1),
                                icon: Icon(
                                  Icons.chevron_right_rounded,
                                  color: colors.textDark,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 10),

                          Row(
                            children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                                .map(
                                  (day) => Expanded(
                                    child: Center(
                                      child: Text(
                                        day,
                                        style: TextStyle(
                                          color: colors.textMuted,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),

                          const SizedBox(height: 10),

                          ...List.generate(totalCells ~/ 7, (weekIndex) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                children: List.generate(7, (dayIndex) {
                                  final cellIndex = weekIndex * 7 + dayIndex;
                                  final dayNumber =
                                      cellIndex - startingOffset + 1;

                                  final date = DateTime(
                                    _displayedMonth.year,
                                    _displayedMonth.month,
                                    dayNumber,
                                  );

                                  final isCurrentMonth =
                                      date.month == _displayedMonth.month &&
                                      date.year == _displayedMonth.year;

                                  final isToday =
                                      date.year == today.year &&
                                      date.month == today.month &&
                                      date.day == today.day;

                                  final isSelected = selectedDate != null &&
                                      date.year == selectedDate.year &&
                                      date.month == selectedDate.month &&
                                      date.day == selectedDate.day;

                                  return Expanded(
                                    child: GestureDetector(
                                      onTap: () => store.setSelectedDate(date),
                                      child: Container(
                                        height: 38,
                                        margin: const EdgeInsets.all(2),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? AppColors.primary
                                              : Colors.transparent,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: isToday && !isSelected
                                              ? Border.all(
                                                  color: AppColors.primary,
                                                  width: 1.5,
                                                )
                                              : null,
                                        ),
                                        child: Center(
                                          child: Text(
                                            '${date.day}',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: isToday || isSelected
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              color: isSelected
                                                  ? Colors.white
                                                  : isCurrentMonth
                                                      ? colors.textDark
                                                      : colors.textMuted
                                                          .withValues(alpha: 0.4),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            );
                          }),

                          const SizedBox(height: 8),

                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () {
                                setState(() {
                                  _displayedMonth = DateTime(
                                    today.year,
                                    today.month,
                                  );
                                });

                                store.setPeriod(Period.today);
                              },
                              child: const Text('Go to today'),
                            ),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        );
      },
    );
  }
}
