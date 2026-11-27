import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../viewmodel/dashboard_viewmodel.dart';

/// Home Dashboard providing unified offline-first overview and quick access
/// to Personal Vault, Finance Management, and Task Management.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final vaultStatsAsync = ref.watch(dashboardVaultStatsProvider);
    final monthSummaryAsync = ref.watch(dashboardFinanceSummaryProvider);
    final totalBalanceAsync = ref.watch(dashboardOverallBalanceProvider);
    final taskStatsAsync = ref.watch(dashboardTaskStatsProvider);
    final upcomingTasksAsync = ref.watch(dashboardUpcomingTasksProvider);
    final recentTxAsync = ref.watch(dashboardRecentTransactionsProvider);

    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.hub_rounded,
                size: 20,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 10),
            const Text(AppConstants.appName),
          ],
        ),
        actions: [
          Tooltip(
            message: 'All data stored locally on device',
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Chip(
                avatar: Icon(
                  Icons.offline_pin_outlined,
                  size: 16,
                  color: colorScheme.primary,
                ),
                label: const Text('Offline'),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Settings & Backup',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 700;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              // Welcome & Balance Hero Card
              _BalanceHeroCard(
                totalBalanceAsync: totalBalanceAsync,
                monthSummaryAsync: monthSummaryAsync,
                currencySymbol: prefs.currencySymbol,
                onTapFinance: () => context.go('/finance'),
              ),
              const SizedBox(height: 18),

              // Module overview cards (responsive 2-column on tablet, stacked on phone)
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _VaultOverviewCard(
                        vaultStatsAsync: vaultStatsAsync,
                        isLocked: prefs.vaultLockEnabled,
                        onTap: () => context.go('/vault'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _TaskOverviewCard(
                        taskStatsAsync: taskStatsAsync,
                        onTap: () => context.go('/tasks'),
                      ),
                    ),
                  ],
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: _VaultOverviewCard(
                        vaultStatsAsync: vaultStatsAsync,
                        isLocked: prefs.vaultLockEnabled,
                        onTap: () => context.go('/vault'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _TaskOverviewCard(
                        taskStatsAsync: taskStatsAsync,
                        onTap: () => context.go('/tasks'),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 22),

              // Quick Access Modules
              const SectionHeader(
                title: 'Quick Access',
                subtitle: 'Jump straight into your offline modules',
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _QuickModuleTile(
                      icon: Icons.lock_rounded,
                      label: 'Personal\nVault',
                      color: AppTheme.vaultAccent,
                      onTap: () => context.go('/vault'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickModuleTile(
                      icon: Icons.account_balance_wallet_rounded,
                      label: 'Finance\nTracker',
                      color: AppTheme.financeIncome,
                      onTap: () => context.go('/finance'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickModuleTile(
                      icon: Icons.task_alt_rounded,
                      label: 'Task\nManager',
                      color: AppTheme.taskAccent,
                      onTap: () => context.go('/tasks'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickModuleTile(
                      icon: Icons.backup_rounded,
                      label: 'Backup &\nSecurity',
                      color: colorScheme.primary,
                      onTap: () => context.push('/settings'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Upcoming Task Deadlines
              SectionHeader(
                title: 'Upcoming Deadlines',
                trailing: TextButton(
                  onPressed: () => context.go('/tasks'),
                  child: const Text('See all'),
                ),
              ),
              const SizedBox(height: 8),
              upcomingTasksAsync.when(
                data: (tasks) {
                  if (tasks.isEmpty) {
                    return AppCard(
                      onTap: () => context.go('/tasks'),
                      child: Row(
                        children: [
                          Icon(Icons.event_available,
                              color: colorScheme.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'No upcoming deadlines. Tap to add a task.',
                              style: textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  return AppCard(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        for (var i = 0; i < tasks.length; i++) ...[
                          ListTile(
                            leading: Icon(
                              Icons.schedule,
                              color: tasks[i].dueDate != null &&
                                      tasks[i].dueDate!.isBefore(DateTime.now())
                                  ? colorScheme.error
                                  : AppTheme.taskAccent,
                            ),
                            title: Text(
                              tasks[i].title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: tasks[i].dueDate != null
                                ? Text(
                                    AppFormatters.relativeDay(
                                      tasks[i].dueDate!,
                                    ),
                                  )
                                : null,
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.go('/tasks'),
                          ),
                          if (i < tasks.length - 1) const Divider(height: 1),
                        ],
                      ],
                    ),
                  );
                },
                loading: () => const LinearProgressIndicator(),
                error: (err, _) => Text('Unable to load tasks: $err'),
              ),
              const SizedBox(height: 24),

              // Recent Financial Activity
              SectionHeader(
                title: 'Recent Transactions',
                trailing: TextButton(
                  onPressed: () => context.go('/finance'),
                  child: const Text('See all'),
                ),
              ),
              const SizedBox(height: 8),
              recentTxAsync.when(
                data: (rows) {
                  if (rows.isEmpty) {
                    return AppCard(
                      onTap: () => context.go('/finance'),
                      child: Row(
                        children: [
                          Icon(Icons.receipt_long_outlined,
                              color: colorScheme.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'No transactions yet. Tap to log income or expenses.',
                              style: textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  return AppCard(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        for (var i = 0; i < rows.length; i++) ...[
                          ListTile(
                            leading: CircleAvatar(
                              backgroundColor: (rows[i].transaction.type ==
                                          TransactionType.income
                                      ? AppTheme.financeIncome
                                      : AppTheme.financeExpense)
                                  .withValues(alpha: 0.14),
                              child: Icon(
                                rows[i].transaction.type ==
                                        TransactionType.income
                                    ? Icons.arrow_downward
                                    : Icons.arrow_upward,
                                color: rows[i].transaction.type ==
                                        TransactionType.income
                                    ? AppTheme.financeIncome
                                    : AppTheme.financeExpense,
                                size: 18,
                              ),
                            ),
                            title: Text(
                              rows[i].transaction.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${rows[i].category?.name ?? 'Uncategorized'} • ${AppFormatters.shortDate(rows[i].transaction.transactionDate)}',
                            ),
                            trailing: Text(
                              '${rows[i].transaction.type == TransactionType.income ? '+' : '-'}${AppFormatters.currency(rows[i].transaction.amount, symbol: prefs.currencySymbol)}',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: rows[i].transaction.type ==
                                        TransactionType.income
                                    ? AppTheme.financeIncome
                                    : AppTheme.financeExpense,
                              ),
                            ),
                            onTap: () => context.go('/finance'),
                          ),
                          if (i < rows.length - 1) const Divider(height: 1),
                        ],
                      ],
                    ),
                  );
                },
                loading: () => const LinearProgressIndicator(),
                error: (err, _) => Text('Unable to load transactions: $err'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BalanceHeroCard extends StatelessWidget {
  const _BalanceHeroCard({
    required this.totalBalanceAsync,
    required this.monthSummaryAsync,
    required this.currencySymbol,
    required this.onTapFinance,
  });

  final AsyncValue totalBalanceAsync;
  final AsyncValue monthSummaryAsync;
  final String currencySymbol;
  final VoidCallback onTapFinance;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final balance = totalBalanceAsync.maybeWhen(
      data: (s) => (s.balance as double),
      orElse: () => 0.0,
    );
    final monthIncome = monthSummaryAsync.maybeWhen(
      data: (s) => (s.totalIncome as double),
      orElse: () => 0.0,
    );
    final monthExpense = monthSummaryAsync.maybeWhen(
      data: (s) => (s.totalExpense as double),
      orElse: () => 0.0,
    );

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            colorScheme.primary,
            colorScheme.primaryContainer.withValues(alpha: 0.92),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTapFinance,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Net Balance',
                  style: textTheme.labelLarge?.copyWith(
                    color: colorScheme.onPrimary.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  AppFormatters.currency(balance, symbol: currencySymbol),
                  style: textTheme.headlineMedium?.copyWith(
                    color: colorScheme.onPrimary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _HeroStatPill(
                        label: 'Month Income',
                        value: AppFormatters.currency(
                          monthIncome,
                          symbol: currencySymbol,
                        ),
                        icon: Icons.south_west,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _HeroStatPill(
                        label: 'Month Expense',
                        value: AppFormatters.currency(
                          monthExpense,
                          symbol: currencySymbol,
                        ),
                        icon: Icons.north_east,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroStatPill extends StatelessWidget {
  const _HeroStatPill({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: colorScheme.onPrimary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onPrimary.withValues(alpha: 0.8),
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    color: colorScheme.onPrimary,
                    fontWeight: FontWeight.w700,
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

class _VaultOverviewCard extends StatelessWidget {
  const _VaultOverviewCard({
    required this.vaultStatsAsync,
    required this.isLocked,
    required this.onTap,
  });

  final AsyncValue vaultStatsAsync;
  final bool isLocked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    final totalItems = vaultStatsAsync.maybeWhen(
      data: (s) => s.totalItems as int,
      orElse: () => 0,
    );
    final totalBytes = vaultStatsAsync.maybeWhen(
      data: (s) => s.totalBytes as int,
      orElse: () => 0,
    );

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppTheme.vaultAccent.withValues(alpha: 0.15),
                child: Icon(
                  isLocked ? Icons.lock : Icons.folder_special,
                  size: 18,
                  color: AppTheme.vaultAccent,
                ),
              ),
              const Spacer(),
              Icon(
                isLocked ? Icons.shield : Icons.shield_outlined,
                size: 16,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Personal Vault',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            '$totalItems ${totalItems == 1 ? 'item' : 'items'}',
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${AppFormatters.fileSize(totalBytes)} stored privately',
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskOverviewCard extends StatelessWidget {
  const _TaskOverviewCard({
    required this.taskStatsAsync,
    required this.onTap,
  });

  final AsyncValue taskStatsAsync;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    final pending = taskStatsAsync.maybeWhen(
      data: (s) => s.pendingCount as int,
      orElse: () => 0,
    );
    final overdue = taskStatsAsync.maybeWhen(
      data: (s) => s.overdueCount as int,
      orElse: () => 0,
    );

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppTheme.taskAccent.withValues(alpha: 0.15),
                child: const Icon(
                  Icons.checklist_rounded,
                  size: 18,
                  color: AppTheme.taskAccent,
                ),
              ),
              const Spacer(),
              if (overdue > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$overdue overdue',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onErrorContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Tasks',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            '$pending pending',
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            overdue > 0 ? '$overdue need attention' : 'On track',
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickModuleTile extends StatelessWidget {
  const _QuickModuleTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}
