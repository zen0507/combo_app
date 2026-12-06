import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/finance/viewmodel/finance_viewmodel.dart';
import '../../features/tasks/viewmodel/task_viewmodel.dart';
import '../../features/vault/presentation/vault_preview_screen.dart';
import '../../features/vault/viewmodel/vault_viewmodel.dart';
import '../constants/app_constants.dart';
import '../theme/app_theme.dart';

/// Unified top app bar shared across Home, Vault, Money, and Tasks screens.
/// Styled with Charcoal + Champagne design tokens.
class ComboTopBar extends ConsumerWidget implements PreferredSizeWidget {
  const ComboTopBar({
    super.key,
    required this.title,
    required this.palette,
  });

  final String title;
  final ModulePalette palette;

  @override
  Size get preferredSize => const Size.fromHeight(70);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final isBrandHeader = title == AppConstants.appName;

    return Material(
      color: t.surface,
      child: SafeArea(
        bottom: false,
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: t.border),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isBrandHeader
                      ? (t.isDark ? t.surfaceSecondary : t.primary)
                      : t.surfaceSecondary,
                  border: Border.all(
                    color: isBrandHeader ? t.accent.withValues(alpha: 0.45) : t.border,
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.button),
                ),
                child: isBrandHeader
                    ? Padding(
                        padding: const EdgeInsets.all(8),
                        child: CustomPaint(
                          painter: _AbacusMarkPainter(
                            railColor: t.accent,
                            beadColor: const Color(0xFFF3F0E8),
                          ),
                        ),
                      )
                    : Icon(
                        Icons.folder_copy_rounded,
                        color: t.primary,
                        size: 20,
                      ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleLarge?.copyWith(
                        fontSize: isBrandHeader ? 24 : 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: isBrandHeader ? 0.2 : -0.2,
                        height: 1.15,
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 12,
                          color: t.accent,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            AppConstants.appTagline,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              color: t.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              _CircleBarButton(
                tooltip: 'Search vault, finances, and tasks',
                icon: Icons.search_rounded,
                surfaceBg: t.surfaceSecondary,
                iconColor: t.textPrimary,
                onTap: () => _openUnifiedSearch(context),
              ),
              const SizedBox(width: 6),
              _CircleBarButton(
                tooltip: isBrandHeader
                    ? 'Security, Settings & Backup'
                    : '$title Settings',
                icon: Icons.shield_outlined,
                surfaceBg: t.surfaceSecondary,
                iconColor: t.textPrimary,
                onTap: () => context.push(
                  isBrandHeader
                      ? '/settings?scope=home'
                      : title == 'Vault'
                          ? '/settings?scope=vault'
                          : '/settings?scope=all',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openUnifiedSearch(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _UnifiedSearchSheet(),
    );
  }
}

class _CircleBarButton extends StatelessWidget {
  const _CircleBarButton({
    required this.tooltip,
    required this.icon,
    required this.surfaceBg,
    required this.iconColor,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final Color surfaceBg;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: surfaceBg,
            borderRadius: BorderRadius.circular(AppRadius.button),
            border: Border.all(color: context.tokens.border),
          ),
          child: Icon(
            icon,
            size: 20,
            color: iconColor,
          ),
        ),
      ),
    );
  }
}

class _UnifiedSearchSheet extends ConsumerStatefulWidget {
  const _UnifiedSearchSheet();

  @override
  ConsumerState<_UnifiedSearchSheet> createState() =>
      _UnifiedSearchSheetState();
}

class _UnifiedSearchSheetState extends ConsumerState<_UnifiedSearchSheet> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final vaultItems = ref.watch(vaultItemsProvider).value ?? [];
    final transactions = ref.watch(financeTransactionsProvider).value ?? [];
    final tasks = ref.watch(tasksListProvider).value ?? [];
    final q = _query.trim().toLowerCase();

    final matchingVault = q.isEmpty
        ? vaultItems.take(3).toList()
        : vaultItems
            .where((i) =>
                i.title.toLowerCase().contains(q) ||
                i.originalFileName.toLowerCase().contains(q))
            .take(5)
            .toList();
    final matchingTx = q.isEmpty
        ? transactions.take(3).toList()
        : transactions
            .where((tx) => tx.transaction.title.toLowerCase().contains(q))
            .take(5)
            .toList();
    final matchingTasks = q.isEmpty
        ? tasks.take(3).toList()
        : tasks
            .where((tk) => tk.task.title.toLowerCase().contains(q))
            .take(5)
            .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (ctx, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            children: [
              TextField(
                controller: _controller,
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search vault, finances, and tasks...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _controller.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: [
                    if (matchingTasks.isNotEmpty) ...[
                      Text('Tasks',
                          style: Theme.of(context).textTheme.labelLarge),
                      for (final row in matchingTasks)
                        ListTile(
                          leading: Icon(
                            Icons.check_circle_outline,
                            color: t.accent,
                          ),
                          title: Text(row.task.title),
                          onTap: () {
                            Navigator.pop(context);
                            context.go('/tasks');
                          },
                        ),
                      const Divider(),
                    ],
                    if (matchingVault.isNotEmpty) ...[
                      Text('Vault',
                          style: Theme.of(context).textTheme.labelLarge),
                      for (final item in matchingVault)
                        ListTile(
                          leading: Icon(
                            Icons.bookmark_outline,
                            color: t.information,
                          ),
                          title: Text(item.title),
                          subtitle: Text(item.originalFileName),
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => VaultPreviewScreen(item: item),
                              ),
                            );
                          },
                        ),
                      const Divider(),
                    ],
                    if (matchingTx.isNotEmpty) ...[
                      Text('Finances',
                          style: Theme.of(context).textTheme.labelLarge),
                      for (final row in matchingTx)
                        ListTile(
                          leading: Icon(
                            Icons.currency_rupee,
                            color: t.income,
                          ),
                          title: Text(row.transaction.title),
                          trailing: Text(
                            row.transaction.amount.toStringAsFixed(0),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            context.go('/finance');
                          },
                        ),
                    ],
                    if (matchingTasks.isEmpty &&
                        matchingVault.isEmpty &&
                        matchingTx.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            'No matching records on device.',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: t.textSecondary),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Crisp geometric abacus mark painted inside the top brand badge.
class _AbacusMarkPainter extends CustomPainter {
  const _AbacusMarkPainter({
    required this.railColor,
    required this.beadColor,
  });

  final Color railColor;
  final Color beadColor;

  @override
  void paint(Canvas canvas, Size size) {
    final railPaint = Paint()
      ..color = railColor.withValues(alpha: 0.9)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    final beadPaint = Paint()
      ..color = beadColor
      ..style = PaintingStyle.fill;

    final rows = [0.22, 0.50, 0.78];
    final beadPositions = [
      [0.24, 0.72],
      [0.38, 0.62],
      [0.22, 0.76],
    ];

    for (var i = 0; i < rows.length; i++) {
      final y = size.height * rows[i];
      canvas.drawLine(Offset(0, y), Offset(size.width, y), railPaint);
      for (final bx in beadPositions[i]) {
        canvas.drawCircle(Offset(size.width * bx, y), 2.5, beadPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AbacusMarkPainter oldDelegate) =>
      railColor != oldDelegate.railColor || beadColor != oldDelegate.beadColor;
}
