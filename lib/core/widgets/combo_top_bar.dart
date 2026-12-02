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
/// Uses minHeight and Flexible children to prevent overflow on narrow phones
/// or large accessibility font scales.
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
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isBrandHeader = title == AppConstants.appName;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: palette.surface,
      child: SafeArea(
        bottom: false,
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: palette.outlineVariant),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: isBrandHeader
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF0F1418),
                            Color(0xFF1E4B7A),
                          ],
                        )
                      : null,
                  color: isBrandHeader ? null : palette.primary,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: isBrandHeader
                      ? [
                          BoxShadow(
                            color: const Color(0xFF1E4B7A)
                                .withValues(alpha: 0.22),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: isBrandHeader
                    ? const Padding(
                        padding: EdgeInsets.all(8),
                        child: CustomPaint(
                          painter: _AbacusMarkPainter(),
                        ),
                      )
                    : Icon(
                        Icons.folder_copy_rounded,
                        color: palette.onPrimary,
                        size: 20,
                      ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isBrandHeader)
                      ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: (bounds) => LinearGradient(
                          colors: isDark
                              ? const [
                                  Color(0xFFFFFFFF),
                                  Color(0xFFA5C8FF),
                                  Color(0xFF67E8F9),
                                ]
                              : const [
                                  Color(0xFF0F1418),
                                  Color(0xFF1E4B7A),
                                  Color(0xFF0284C7),
                                ],
                        ).createShader(bounds),
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleLarge?.copyWith(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                            height: 1.1,
                            color: Colors.white,
                          ),
                        ),
                      )
                    else
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.15,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          Icons.lock,
                          size: 12,
                          color: palette.primary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            AppConstants.appTagline,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _CircleBarButton(
                tooltip: 'Search vault, money, and tasks',
                icon: Icons.search,
                surfaceLow: colorScheme.surfaceContainerLow,
                onTap: () => _openUnifiedSearch(context),
              ),
              const SizedBox(width: 6),
              _CircleBarButton(
                tooltip: isBrandHeader
                    ? 'Security, Settings & Backup'
                    : '$title Settings',
                icon: Icons.shield_outlined,
                surfaceLow: colorScheme.surfaceContainerLow,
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
    required this.surfaceLow,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final Color surfaceLow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: surfaceLow,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 20,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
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
            .where((t) => t.transaction.title.toLowerCase().contains(q))
            .take(5)
            .toList();
    final matchingTasks = q.isEmpty
        ? tasks.take(3).toList()
        : tasks
            .where((t) => t.task.title.toLowerCase().contains(q))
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
                  hintText: 'Search vault, money, and tasks...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _controller.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: [
                    if (matchingTasks.isNotEmpty) ...[
                      Text('Tasks',
                          style: Theme.of(context).textTheme.labelLarge),
                      for (final row in matchingTasks)
                        ListTile(
                          leading: const Icon(Icons.check_circle_outline,
                              color: AppTheme.taskAccent),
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
                          leading: const Icon(Icons.bookmark_outline,
                              color: AppTheme.vaultAccent),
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
                      Text('Money',
                          style: Theme.of(context).textTheme.labelLarge),
                      for (final row in matchingTx)
                        ListTile(
                          leading: const Icon(Icons.currency_rupee,
                              color: AppTheme.financeIncome),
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
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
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
  const _AbacusMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final railPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.78)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    final beadPaint = Paint()
      ..color = Colors.white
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
  bool shouldRepaint(covariant _AbacusMarkPainter oldDelegate) => false;
}
