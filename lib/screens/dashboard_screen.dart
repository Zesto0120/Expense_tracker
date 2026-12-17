
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../state/expense_store.dart';
import '../theme/app_colors.dart';
import '../widgets/balance_card.dart';
import '../widgets/breakdown_card.dart';
import '../widgets/dashboard_calendar.dart';
import '../widgets/empty_state.dart';
import '../widgets/period_selector.dart';
import '../widgets/section_title.dart';
import '../widgets/txn_tile.dart';
import 'notification_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.onSeeAll,
    required this.onProfileTap,
  });

  final VoidCallback onSeeAll;
  final VoidCallback onProfileTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return Container(
      color: colors.background,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final txns = store.visibleTxns;
          final filter = store.filter;
          final selectedDate = store.selectedDate;

          // Use calendar-based income totals for each dashboard period.
          // If a specific calendar date is selected, use that date's income.
          final displayedIncome = selectedDate != null
              ? store.income
              : switch (store.period) {
                  Period.today => store.incomeToday,
                  Period.week => store.incomeThisWeek,
                  Period.month => store.incomeThisMonth,
                  null => store.income,
                };

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
            children: [
              _Header(onProfileTap: onProfileTap),
              const SizedBox(height: 20),

              BalanceCard(
                balance: store.balance,
                income: displayedIncome,
                expense: store.expense,
                hidden: store.hideAmounts,
                onToggleHide: store.toggleHideAmounts,
              ),

              const SizedBox(height: 20),

              PeriodSelector(
                value: store.period,
                onChanged: store.setPeriod,
              ),

              const SizedBox(height: 16),

              const DashboardCalendar(),

              const SizedBox(height: 24),

              const SectionTitle('Spending Breakdown'),
              const SizedBox(height: 12),

              BreakdownCard(
                entries: store.expenseByCategory,
                total: store.expense,
                selected: filter,
                onSelect: store.toggleFilter,
              ),

              const SizedBox(height: 24),

              SectionTitle(
                filter != null
                    ? '${filter.label} Transactions'
                    : selectedDate != null
                        ? 'Transactions - ${selectedDate.day}/${selectedDate.month}/${selectedDate.year}'
                        : 'Recent Transactions',
                actionLabel: filter == null ? 'See all' : 'Clear filter',
                onAction: filter == null ? onSeeAll : store.clearFilter,
              ),

              const SizedBox(height: 2),

              if (txns.isEmpty)
                EmptyState(
                  title: filter == null
                      ? 'No transactions yet'
                      : 'Nothing in this category',
                  subtitle: 'Tap the + button to record one',
                )
              else
                ...txns.take(6).map((t) => TxnTile(txn: t)),
            ],
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onProfileTap});

  final VoidCallback onProfileTap;

  void _openNotifications(BuildContext context) {
    store.markBudgetAlertsRead();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const NotificationScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final hour = DateTime.now().hour;

    final greeting = hour < 12
        ? 'Good morning'
        : hour < 18
            ? 'Good afternoon'
            : 'Good evening';

    final user = FirebaseAuth.instance.currentUser;
    final userName = user?.displayName;

    final greetingText =
        userName == null || userName.trim().isEmpty
            ? greeting
            : '$greeting, $userName';

    return Row(
      children: [
        GestureDetector(
          onTap: onProfileTap,
          child: const CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.primary,
            child: Icon(
              Icons.person_rounded,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greetingText,
                style: TextStyle(
                  color: colors.textMuted,
                  fontSize: 13,
                ),
              ),
              Text(
                'Your Wallet',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: colors.textDark,
                ),
              ),
            ],
          ),
        ),
        ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final hasUnread = store.unreadBudgetAlertCount > 0;

            return Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    tooltip: 'Notifications',
                    onPressed: () => _openNotifications(context),
                    icon: Icon(
                      Icons.notifications_none_rounded,
                      color: colors.textDark,
                    ),
                  ),
                  if (hasUnread)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colors.surface,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
