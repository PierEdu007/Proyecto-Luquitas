import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/export_service.dart';
import '../store.dart';
import '../widgets/common.dart';
import 'transaction_form.dart';

class MovementsScreen extends StatefulWidget {
  const MovementsScreen({super.key});

  @override
  State<MovementsScreen> createState() => _MovementsScreenState();
}

class _MovementsScreenState extends State<MovementsScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = context.read<LuquitasStore>().movementFilter.query;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _export(BuildContext context) async {
    final store = context.read<LuquitasStore>();
    final format = await showModalBottomSheet<ExportFormat>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('Exportar movimientos',
                  style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                'Se exporta lo que muestran los filtros actuales (${store.filteredTransactions.length} movimientos).',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              GroupedList(
                children: [
                  GroupRow(
                    icon: Icons.table_chart,
                    title: 'Excel (.xlsx)',
                    subtitle: 'Resumen, movimientos, categorías, meses y presupuestos',
                    showChevron: false,
                    onTap: () => Navigator.pop(ctx, ExportFormat.excel),
                  ),
                  GroupRow(
                    icon: Icons.description,
                    title: 'CSV',
                    subtitle: 'Una fila por movimiento, ideal para hojas de cálculo',
                    showChevron: false,
                    onTap: () => Navigator.pop(ctx, ExportFormat.csv),
                  ),
                  GroupRow(
                    icon: Icons.picture_as_pdf,
                    title: 'PDF resumen',
                    subtitle: 'Totales, categorías, presupuestos y últimos movimientos',
                    showChevron: false,
                    onTap: () => Navigator.pop(ctx, ExportFormat.pdf),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (format == null || !context.mounted) return;
    try {
      final file = await store.exportData(format);
      await shareFile(file, text: 'Luquitas — Movimientos exportados');
    } catch (e) {
      if (context.mounted) {
        showLuquitasSnack(context, e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final store = context.watch<LuquitasStore>();
    final filtered = store.filteredTransactions;

    // Agrupar por día conservando el orden (fecha desc).
    final groups = <String, List<Tx>>{};
    for (final t in filtered) {
      final key = dayGroupLabel(t.date, DateTime.now());
      groups.putIfAbsent(key, () => []).add(t);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset('assets/logo.png',
                      width: 28, height: 28, fit: BoxFit.cover),
                ),
                const SizedBox(width: 8),
                Text('Luquitas', style: theme.textTheme.titleMedium),
              ],
            ),
            TextButton.icon(
              onPressed: () => _export(context),
              icon: const Icon(Icons.ios_share, size: 19),
              label: const Text('Exportar'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text('Movimientos', style: theme.textTheme.displayMedium),
        const SizedBox(height: 16),
        TextField(
          controller: _searchCtrl,
          onChanged: (v) {
            store.movementFilter.query = v;
            store.poke();
          },
          decoration: InputDecoration(
            hintText: 'Buscar comercio, categoría o nota',
            prefixIcon: const Icon(Icons.search, size: 21),
            suffixIcon: store.movementFilter.query.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear, size: 19),
                    onPressed: () {
                      _searchCtrl.clear();
                      store.movementFilter.query = '';
                      store.poke();
                    },
                  ),
          ),
        ),
        const SizedBox(height: 12),
        SegmentedPills<TxKind?>(
          options: const [
            (null, 'Todos'),
            (TxKind.expense, 'Gastos'),
            (TxKind.income, 'Ingresos'),
            (TxKind.transfer, 'Transf.'),
          ],
          selected: store.movementFilter.kind,
          onChanged: (k) {
            store.movementFilter.kind = k;
            store.poke();
          },
        ),
        if (store.movementFilter.accountId != null) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: Chip(
              avatar: const Icon(Icons.filter_list, size: 16),
              label: Text('Cuenta: ${store.accountName(store.movementFilter.accountId)}'),
              deleteIcon: const Icon(Icons.close, size: 16),
              onDeleted: () {
                store.movementFilter.accountId = null;
                store.poke();
              },
            ),
          ),
        ],
        const SizedBox(height: 20),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 48),
            child: Column(
              children: [
                Icon(Icons.receipt_long,
                    size: 56, color: scheme.onSurfaceVariant),
                const SizedBox(height: 14),
                Text('Sin movimientos todavía',
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(
                  'Toca + para registrar tu primer gasto o ingreso.',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          )
        else
          for (final entry in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(entry.key, style: theme.textTheme.labelMedium),
            ),
            const SizedBox(height: 8),
            GroupedList(
              children: [
                for (final t in entry.value)
                  _MovementRow(tx: t, store: store),
              ],
            ),
            const SizedBox(height: 20),
          ],
      ],
    );
  }
}

class _MovementRow extends StatelessWidget {
  const _MovementRow({required this.tx, required this.store});

  final Tx tx;
  final LuquitasStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cat = store.categoryById(tx.categoryId);

    late final IconData icon;
    late final Gradient gradient;
    late final String title;
    late final String subtitle;
    late final String amountText;
    late final Color amountColor;

    if (tx.isTransfer) {
      icon = Icons.swap_horiz;
      gradient = LinearGradient(
        colors: [scheme.surfaceContainerHigh, scheme.surfaceContainer],
      );
      title =
          '${store.accountName(tx.accountId)} → ${store.accountName(tx.destinationAccountId)}';
      subtitle = 'Transferencia';
      amountText = money(tx.amount, kind: tx.kind);
      amountColor = scheme.onSurfaceVariant;
    } else {
      icon = cat != null
          ? categoryIcon(cat.iconKey)
          : Icons.label;
      final base = cat?.color ?? scheme.outline;
      gradient = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [base, base.withOpacity(0.75)],
      );
      title = tx.commerce.trim().isEmpty
          ? store.categoryName(tx.categoryId)
          : tx.commerce;
      final tags = <String>[
        store.accountName(tx.accountId),
        if (tx.origin == 'captura_ia') 'Captura IA',
        if (tx.origin == 'recurrente') 'Recurrente',
      ];
      subtitle = tags.join(' · ');
      amountText = money(tx.amount, signed: true, kind: tx.kind);
      amountColor = tx.isIncome ? const Color(0xFF006E0E) : scheme.error;
    }

    return InkWell(
      onTap: () async {
        final changed = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => TransactionFormScreen(existing: tx),
          ),
        );
        if (changed == true && context.mounted) {
          store.reload();
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: gradient,
              ),
              child: Icon(
                icon,
                size: 19,
                color: tx.isTransfer ? scheme.onSurfaceVariant : Colors.white,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              amountText,
              style: theme.textTheme.titleMedium?.copyWith(
                color: amountColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

