
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../state/expense_store.dart';
import '../theme/app_colors.dart';
import '../widgets/balance_card.dart';
import '../widgets/breakdown_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/period_selector.dart';
import '../widgets/section_title.dart';
import '../widgets/txn_tile.dart';

/// Home tab: balance, period toggle, spending chart, recent transactions.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.onSeeAll,
    required this.onProfileTap,
  });

  /// Called when the user taps "See all".
  final VoidCallback onSeeAll;

  /// Called when the user taps the profile picture.
  final VoidCallback onProfileTap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final txns = store.visibleTxns;
        final filter = store.filter;

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
          children: [
            _Header(onProfileTap: onProfileTap),
            const SizedBox(height: 20),
            BalanceCard(
              balance: store.balance,
              income: store.income,
              expense: store.expense,
              hidden: store.hideAmounts,
              onToggleHide: store.toggleHideAmounts,
            ),
            const SizedBox(height: 20),
            PeriodSelector(value: store.period, onChanged: store.setPeriod),
            const SizedBox(height: 20),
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
              filter == null
                  ? 'Recent Transactions'
                  : '${filter.label} Transactions',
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
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onProfileTap});

  final VoidCallback onProfileTap;

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;

    final greeting = hour < 12
        ? 'Good morning'
        : hour < 18
            ? 'Good afternoon'
            : 'Good evening';

    final user = FirebaseAuth.instance.currentUser;

    final userName = user?.displayName;

    debugPrint('USER NAME: ${user?.displayName}');
    debugPrint('USER EMAIL: ${user?.email}');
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
            child: Icon(Icons.person_rounded, color: Colors.white),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greetingText,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 13,
                ),
              ),
              const Text(
                'Your Wallet',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: IconButton(
            tooltip: 'Notifications',
            onPressed: () {
              ScaffoldMessenger.of(context)
                ..clearSnackBars()
                ..showSnackBar(
                  const SnackBar(content: Text('No new notifications')),
                );
            },
            icon: const Icon(
              Icons.notifications_none_rounded,
              color: AppColors.textDark,
            ),
          ),
        ),
      ],
    );
  }
}
