import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/daos/finance_dao.dart';
import '../../../core/database/daos/task_dao.dart';
import '../../../core/database/daos/vault_dao.dart';
import '../../../core/database/tables/finance_tables.dart';
import '../../../core/database/tables/vault_tables.dart';
import '../../../core/services/security_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/combo_top_bar.dart';
import '../../finance/data/finance_repository.dart';
import '../../finance/viewmodel/finance_viewmodel.dart';
import '../../settings/viewmodel/settings_viewmodel.dart';
import '../../tasks/data/task_repository.dart';
import '../../vault/data/vault_repository.dart';
import '../../vault/presentation/vault_preview_screen.dart';
import '../viewmodel/dashboard_viewmodel.dart';

/// Unified Home Dashboard:
/// 1. Biometric/privacy-protected Finance summary card with inline quick add.
/// 2. Today's Tasks checklist card with inline quick add.
/// 3. Quick Vault stream with marked notes/images/files and chat-like capture bar.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final homePalette = AppTheme.homePalette(brightness);
    final prefs = ref.watch(appPreferencesProvider);

    return Scaffold(
      backgroundColor: homePalette.surface,
      appBar: ComboTopBar(
        title: AppConstants.appName,
        palette: homePalette,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          _HomeFinanceCard(currencySymbol: prefs.currencySymbol),
          const SizedBox(height: 16),
          const _HomeTasksCard(),
          const SizedBox(height: 16),
          const _HomeQuickVaultCard(),
        ],
      ),
    );
  }
}

class _HomeFinanceCard extends ConsumerStatefulWidget {
  const _HomeFinanceCard({required this.currencySymbol});

  final String currencySymbol;

  @override
  ConsumerState<_HomeFinanceCard> createState() => _HomeFinanceCardState();
}

class _HomeFinanceCardState extends ConsumerState<_HomeFinanceCard> {
  bool _showQuickExpense = false;
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _handleUnlock() async {
    final prefs = ref.read(appPreferencesProvider);
    final security = ref.read(securityServiceProvider);
    if (prefs.biometricEnabled) {
      final ok = await security.authenticateWithBiometrics(
        reason: 'Verify biometrics to view income & expenses',
      );
      if (!ok) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Biometric verification cancelled')),
          );
        }
        return;
      }
    }
    if (mounted) {
      ref.read(dashboardFinanceUnlockedProvider.notifier).unlock();
    }
  }

  Future<void> _saveQuickExpense() async {
    final title = _titleController.text.trim();
    final amount = double.tryParse(_amountController.text.trim());
    if (title.isEmpty || amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a title and positive amount')),
      );
      return;
    }

    await ref.read(financeRepositoryProvider).addTransaction(
          title: title,
          amount: amount,
          type: TransactionType.expense,
          transactionDate: DateTime.now(),
        );
    _titleController.clear();
    _amountController.clear();
    if (mounted) {
      setState(() => _showQuickExpense = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final t = context.tokens;
    final moneyPalette = AppTheme.moneyPalette(brightness);
    final homePalette = AppTheme.homePalette(brightness);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final isUnlocked = ref.watch(dashboardFinanceUnlockedProvider);
    final prefs = ref.watch(appPreferencesProvider);
    final summary = ref.watch(dashboardFinanceSummaryProvider).value ??
        const FinanceSummary(
          totalIncome: 0,
          totalExpense: 0,
          transactionCount: 0,
        );
    final recentTx =
        ref.watch(dashboardRecentTransactionsProvider).value ?? [];
    final monthName = DateFormat('MMMM').format(DateTime.now());
    final budgetOverview = ref.watch(financeBudgetOverviewProvider);
    final effectiveBudget = budgetOverview.effectiveTotalBudget > 0
        ? budgetOverview.effectiveTotalBudget
        : prefs.monthlyBudget;
    final budgetProgress = effectiveBudget <= 0
        ? 0.0
        : (summary.totalExpense / effectiveBudget).clamp(0.0, 1.0);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: !isUnlocked
            ? Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: moneyPalette.container,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.fingerprint,
                      color: moneyPalette.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Finance (${widget.currencySymbol})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Verify biometrics to view income & expenses',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: moneyPalette.primary,
                      foregroundColor: moneyPalette.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                    onPressed: _handleUnlock,
                    icon: const Icon(Icons.lock_open, size: 17),
                    label: const Text('Unlock'),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$monthName balance',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                AppFormatters.currency(
                                  summary.balance,
                                  symbol: widget.currencySymbol,
                                ),
                                style: textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Hide income and expenses',
                        constraints: const BoxConstraints.tightFor(
                          width: 38,
                          height: 38,
                        ),
                        padding: EdgeInsets.zero,
                        style: IconButton.styleFrom(
                          backgroundColor: colorScheme.surfaceContainerLow,
                        ),
                        onPressed: () => ref
                            .read(dashboardFinanceUnlockedProvider.notifier)
                            .lock(),
                        icon: const Icon(Icons.visibility_off, size: 19),
                      ),
                      const SizedBox(width: 6),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: homePalette.primary,
                          foregroundColor: homePalette.onPrimary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        onPressed: () => setState(
                          () => _showQuickExpense = !_showQuickExpense,
                        ),
                        icon: const Icon(Icons.add, size: 17),
                        label: Text('Add ${widget.currencySymbol}'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _HomeMoneyStatBox(
                          label: 'Money in',
                          value: AppFormatters.currency(
                            summary.totalIncome,
                            symbol: widget.currencySymbol,
                          ),
                          icon: Icons.south_west,
                          iconBg: t.income.withValues(alpha: t.isDark ? 0.22 : 0.14),
                          iconFg: t.income,
                          valueColor: t.income,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _HomeMoneyStatBox(
                          label: 'Spent',
                          value: AppFormatters.currency(
                            summary.totalExpense,
                            symbol: widget.currencySymbol,
                          ),
                          icon: Icons.north_east,
                          iconBg: t.expense.withValues(alpha: t.isDark ? 0.22 : 0.14),
                          iconFg: t.expense,
                          valueColor: t.expense,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Monthly budget',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '${AppFormatters.currency(summary.totalExpense, symbol: widget.currencySymbol)} / ${AppFormatters.currency(effectiveBudget, symbol: widget.currencySymbol)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: budgetProgress,
                      minHeight: 8,
                      backgroundColor: colorScheme.surfaceContainerHigh,
                      color: homePalette.primary,
                    ),
                  ),
                  if (_showQuickExpense) ...[
                    const SizedBox(height: 12),
                    Divider(color: colorScheme.outlineVariant, height: 1),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _titleController,
                            decoration: const InputDecoration(
                              hintText: 'What for?',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _amountController,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Amount ${widget.currencySymbol}',
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () =>
                              setState(() => _showQuickExpense = false),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 6),
                        FilledButton(
                          onPressed: _saveQuickExpense,
                          child: Text('Save ${widget.currencySymbol}'),
                        ),
                      ],
                    ),
                  ],
                  if (recentTx.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Divider(color: colorScheme.outlineVariant, height: 1),
                    const SizedBox(height: 10),
                    for (var i = 0; i < recentTx.length; i++) ...[
                      Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              recentTx[i].transaction.type ==
                                      TransactionType.income
                                  ? Icons.account_balance
                                  : Icons.payments_outlined,
                              size: 18,
                              color: homePalette.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  recentTx[i].transaction.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodyMedium,
                                ),
                                Text(
                                  AppFormatters.relativeDay(
                                    recentTx[i].transaction.transactionDate,
                                  ),
                                  style: textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${recentTx[i].transaction.type == TransactionType.income ? '+' : '-'}${AppFormatters.currency(recentTx[i].transaction.amount, symbol: widget.currencySymbol)}',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: recentTx[i].transaction.type ==
                                      TransactionType.income
                                  ? t.income
                                  : t.expense,
                            ),
                          ),
                        ],
                      ),
                      if (i < recentTx.length - 1) const SizedBox(height: 8),
                    ],
                  ],
                ],
              ),
      ),
    );
  }
}

class _HomeMoneyStatBox extends StatelessWidget {
  const _HomeMoneyStatBox({
    required this.label,
    required this.value,
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.valueColor,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: iconBg,
            child: Icon(icon, size: 16, color: iconFg),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: valueColor,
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

class _HomeTasksCard extends ConsumerStatefulWidget {
  const _HomeTasksCard();

  @override
  ConsumerState<_HomeTasksCard> createState() => _HomeTasksCardState();
}

class _HomeTasksCardState extends ConsumerState<_HomeTasksCard> {
  bool _showQuickAdd = false;
  final TextEditingController _taskController = TextEditingController();

  @override
  void dispose() {
    _taskController.dispose();
    super.dispose();
  }

  Future<void> _addQuickTask() async {
    final title = _taskController.text.trim();
    if (title.isEmpty) return;
    await ref.read(taskRepositoryProvider).createTask(
          title: title,
          dueDate: DateTime.now(),
        );
    _taskController.clear();
    if (mounted) setState(() => _showQuickAdd = false);
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final t = context.tokens;
    final tasksPalette = AppTheme.tasksPalette(brightness);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final taskRows = ref.watch(dashboardTodayTasksProvider).value ?? [];
    final stats = ref.watch(dashboardTaskStatsProvider).value ??
        const TaskStats(pendingCount: 0, completedCount: 0, overdueCount: 0);
    final total = stats.pendingCount + stats.completedCount;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        "Today's tasks",
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: tasksPalette.container,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${stats.completedCount} of $total done',
                          style: textTheme.labelSmall?.copyWith(
                            color: tasksPalette.onContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: tasksPalette.primary,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () =>
                      setState(() => _showQuickAdd = !_showQuickAdd),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Task'),
                ),
              ],
            ),
            if (_showQuickAdd) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _taskController,
                      autofocus: true,
                      onSubmitted: (_) => _addQuickTask(),
                      decoration: InputDecoration(
                        hintText: 'Add a task for today...',
                        isDense: true,
                        fillColor: tasksPalette.surfaceLow,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide:
                              BorderSide(color: tasksPalette.outlineVariant),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide:
                              BorderSide(color: tasksPalette.outlineVariant),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: tasksPalette.primary,
                      foregroundColor: tasksPalette.onPrimary,
                    ),
                    onPressed: _addQuickTask,
                    child: const Text('Add'),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            if (taskRows.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'No tasks yet. Tap + Task to add one for today.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              for (var i = 0; i < taskRows.length; i++) ...[
                InkWell(
                  onTap: () => ref
                      .read(taskRepositoryProvider)
                      .toggleTaskCompletion(taskRows[i].task),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Checkbox(
                          value: taskRows[i].task.isCompleted,
                          activeColor: tasksPalette.primary,
                          visualDensity: VisualDensity.compact,
                          onChanged: (_) => ref
                              .read(taskRepositoryProvider)
                              .toggleTaskCompletion(taskRows[i].task),
                        ),
                        Expanded(
                          child: Text(
                            taskRows[i].task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              color: taskRows[i].task.isCompleted
                                  ? colorScheme.onSurfaceVariant
                                  : colorScheme.onSurface,
                              decoration: taskRows[i].task.isCompleted
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          taskRows[i].task.isCompleted
                              ? 'Done'
                              : taskRows[i].task.dueDate != null
                                  ? AppFormatters.relativeDay(
                                      taskRows[i].task.dueDate!,
                                    )
                                  : (taskRows[i].category?.name ?? ''),
                          style: textTheme.labelSmall?.copyWith(
                            color: !taskRows[i].task.isCompleted &&
                                    taskRows[i].task.dueDate != null &&
                                    taskRows[i]
                                        .task
                                        .dueDate!
                                        .isBefore(DateTime.now())
                                ? t.warning
                                : t.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (i < taskRows.length - 1)
                  Divider(color: colorScheme.outlineVariant, height: 1),
              ],
          ],
        ),
      ),
    );
  }
}

class _HomeQuickVaultCard extends ConsumerStatefulWidget {
  const _HomeQuickVaultCard();

  @override
  ConsumerState<_HomeQuickVaultCard> createState() =>
      _HomeQuickVaultCardState();
}

class _HomeQuickVaultCardState extends ConsumerState<_HomeQuickVaultCard> {
  final TextEditingController _noteController = TextEditingController();
  ({String name, File file, int size})? _pendingFile;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickAttachment() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Attach Photo from Gallery'),
              onTap: () => Navigator.pop(ctx, 'photo'),
            ),
            ListTile(
              leading: const Icon(Icons.upload_file_outlined),
              title: const Text('Attach PDF or Document'),
              onTap: () => Navigator.pop(ctx, 'file'),
            ),
          ],
        ),
      ),
    );
    if (choice == null) return;

    try {
      if (choice == 'photo') {
        final picked =
            await ImagePicker().pickImage(source: ImageSource.gallery);
        if (picked != null && mounted) {
          final file = File(picked.path);
          setState(() {
            _pendingFile = (
              name: picked.name,
              file: file,
              size: file.lengthSync(),
            );
          });
        }
      } else if (choice == 'file') {
        final picked = await FilePicker.pickFile(
          dialogTitle: 'Attach file to Quick Vault',
        );
        if (picked != null && picked.path != null && mounted) {
          final file = File(picked.path!);
          setState(() {
            _pendingFile = (
              name: picked.name,
              file: file,
              size: file.lengthSync(),
            );
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Attachment failed: $e')),
        );
      }
    }
  }

  Future<void> _submitQuickCapture() async {
    final text = _noteController.text.trim();
    final pending = _pendingFile;
    if (text.isEmpty && pending == null) return;

    final repo = ref.read(vaultRepositoryProvider);
    final prefs = ref.read(appPreferencesProvider);

    if (pending != null) {
      final itemId = await repo.importLocalFile(
        file: pending.file,
        displayName: text.isNotEmpty ? text : pending.name,
        category: 'Marked',
        encrypt: prefs.encryptVaultFiles,
      );
      await repo.toggleFavourite(itemId, true);
    } else if (text.isNotEmpty) {
      final noteId = await repo.createNote(
        title: text.length > 48 ? '${text.substring(0, 48)}...' : text,
        content: text,
        category: 'Notes',
        encrypt: prefs.encryptVaultFiles,
      );
      await repo.toggleFavourite(noteId, true);
    }

    _noteController.clear();
    if (mounted) setState(() => _pendingFile = null);
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final vaultPalette = AppTheme.vaultPalette(brightness);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final stats = ref.watch(dashboardVaultStatsProvider).value ??
        const VaultStats(totalItems: 0, totalBytes: 0, favouriteCount: 0);
    final markedItems =
        ref.watch(dashboardMarkedVaultItemsProvider).value ?? [];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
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
                        'Quick vault',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Notes & files marked on this device',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: vaultPalette.container,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    AppFormatters.fileSize(stats.totalBytes),
                    style: textTheme.labelSmall?.copyWith(
                      color: vaultPalette.onContainer,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (markedItems.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Type a note or attach a file below to keep it marked in your private vault.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              for (final item in markedItems) ...[
                _QuickVaultEntryCard(
                  item: item,
                  palette: vaultPalette,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => VaultPreviewScreen(item: item),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            if (_pendingFile != null) ...[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: vaultPalette.container,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.attach_file,
                        size: 16, color: vaultPalette.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${_pendingFile!.name} · ${AppFormatters.fileSize(_pendingFile!.size)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: vaultPalette.onContainer,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => setState(() => _pendingFile = null),
                      child: Icon(Icons.close,
                          size: 16, color: vaultPalette.onContainer),
                    ),
                  ],
                ),
              ),
            ],
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: vaultPalette.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: vaultPalette.outlineVariant),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _noteController,
                      onSubmitted: (_) => _submitQuickCapture(),
                      decoration: const InputDecoration(
                        hintText: 'Type a note to mark in vault...',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: EdgeInsets.symmetric(horizontal: 6),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Attach image or file',
                    style: IconButton.styleFrom(
                      backgroundColor: colorScheme.surfaceContainerLow,
                    ),
                    onPressed: _pickAttachment,
                    icon: const Icon(Icons.attach_file, size: 20),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Save and mark in vault',
                    style: IconButton.styleFrom(
                      backgroundColor: vaultPalette.primary,
                      foregroundColor: vaultPalette.onPrimary,
                    ),
                    onPressed: _submitQuickCapture,
                    icon: const Icon(Icons.arrow_upward, size: 18),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickVaultEntryCard extends StatelessWidget {
  const _QuickVaultEntryCard({
    required this.item,
    required this.palette,
    required this.onTap,
  });

  final VaultItem item;
  final ModulePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final tagLabel = switch (item.itemType) {
      VaultItemType.note => 'Marked · Note',
      VaultItemType.image => 'Marked · Image',
      VaultItemType.pdf => 'Marked · PDF',
      VaultItemType.video => 'Marked · Video',
      _ => 'Marked · File',
    };

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: palette.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: palette.container,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.bookmark, size: 13, color: palette.primary),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            tagLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              color: palette.onContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  AppFormatters.relativeDay(item.updatedAt),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            if (item.itemType == VaultItemType.image &&
                item.relativePath.isNotEmpty) ...[
              const SizedBox(height: 6),
              _DecryptedVaultThumbnail(item: item),
            ],
            if (item.itemType != VaultItemType.note) ...[
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: palette.outlineVariant),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      item.itemType == VaultItemType.image
                          ? Icons.image_outlined
                          : Icons.description_outlined,
                      size: 16,
                      color: palette.primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        item.originalFileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      AppFormatters.fileSize(item.sizeBytes),
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Caches decrypted image bytes per VaultItem so typing in the capture bar
/// does not re-decrypt thumbnails on every frame.
class _DecryptedVaultThumbnail extends ConsumerStatefulWidget {
  const _DecryptedVaultThumbnail({required this.item});

  final VaultItem item;

  @override
  ConsumerState<_DecryptedVaultThumbnail> createState() =>
      _DecryptedVaultThumbnailState();
}

class _DecryptedVaultThumbnailState
    extends ConsumerState<_DecryptedVaultThumbnail> {
  late Future<Uint8List> _bytesFuture;

  @override
  void initState() {
    super.initState();
    _bytesFuture = ref.read(vaultRepositoryProvider).readFileBytes(widget.item);
  }

  @override
  void didUpdateWidget(covariant _DecryptedVaultThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id ||
        oldWidget.item.updatedAt != widget.item.updatedAt) {
      _bytesFuture =
          ref.read(vaultRepositoryProvider).readFileBytes(widget.item);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _bytesFuture,
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.memory(
            snap.data!,
            height: 120,
            width: double.infinity,
            fit: BoxFit.cover,
          ),
        );
      },
    );
  }
}
