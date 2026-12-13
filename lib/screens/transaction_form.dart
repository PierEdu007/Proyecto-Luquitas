import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'captures.dart';

class TransactionFormScreen extends StatefulWidget {
  const TransactionFormScreen({super.key, this.existing});

  final Tx? existing;

  @override
  State<TransactionFormScreen> createState() => _TransactionFormScreenState();
}

class _TransactionFormScreenState extends State<TransactionFormScreen> {
  TxKind _kind = TxKind.expense;
  final _amountCtrl = TextEditingController();
  final _commerceCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _methodCtrl = TextEditingController();
  int? _categoryId;
  int? _accountId;
  int? _destinationId;
  DateTime _date = DateTime.now();
  bool _recurrent = false;
  RecurrencePeriod _period = RecurrencePeriod.monthly;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;
  bool get _isGenerated => widget.existing?.ruleId != null;

  @override
  void initState() {
    super.initState();
    final store = context.read<LuquitasStore>();
    final ex = widget.existing;
    if (ex != null) {
      _kind = ex.kind;
      _amountCtrl.text = ex.amount.toStringAsFixed(2);
      _commerceCtrl.text = ex.commerce;
      _noteCtrl.text = ex.note;
      _methodCtrl.text = ex.method;
      _categoryId = ex.categoryId;
      _accountId = ex.accountId;
      _destinationId = ex.destinationAccountId;
      _date = ex.date;
    } else {
      _accountId = store.activeAccounts.isEmpty ? null : store.activeAccounts.first.id;
      final firstExpense = store.categoriesOf('gasto');
      _categoryId = firstExpense.isEmpty ? null : firstExpense.first.id;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _commerceCtrl.dispose();
    _noteCtrl.dispose();
    _methodCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickCategory() async {
    final store = context.read<LuquitasStore>();
    final chosen = await showModalBottomSheet<int>(
      context: context,
      builder: (_) => _CategoryPicker(
        store: store,
        type: _kind == TxKind.income ? 'ingreso' : 'gasto',
        selectedId: _categoryId,
      ),
    );
    if (chosen != null) setState(() => _categoryId = chosen);
  }

  Future<void> _pickAccount({required bool destination}) async {
    final store = context.read<LuquitasStore>();
    final chosen = await showModalBottomSheet<int>(
      context: context,
      builder: (_) => _AccountPicker(
        store: store,
        selectedId: destination ? _destinationId : _accountId,
        excludeId: destination ? _accountId : _destinationId,
      ),
    );
    if (chosen != null) {
      setState(() {
        if (destination) {
          _destinationId = chosen;
        } else {
          _accountId = chosen;
          if (_destinationId == chosen) _destinationId = null;
        }
      });
    }
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountCtrl.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      showLuquitasSnack(context, 'Ingresa un monto válido mayor que cero.');
      return;
    }
    if (_accountId == null) {
      showLuquitasSnack(context, 'Elige una cuenta.');
      return;
    }
    if (_kind == TxKind.transfer) {
      if (_destinationId == null || _destinationId == _accountId) {
        showLuquitasSnack(context, 'Elige una cuenta destino distinta.');
        return;
      }
    } else if (_categoryId == null) {
      showLuquitasSnack(context, 'Elige una categoría.');
      return;
    }

    setState(() => _saving = true);
    final store = context.read<LuquitasStore>();
    final tx = widget.existing ??
        Tx(
          kind: _kind,
          amount: amount,
          date: _date,
          accountId: _accountId!,
        );
    tx.kind = _kind;
    tx.amount = amount;
    tx.date = _date;
    tx.accountId = _accountId!;
    tx.destinationAccountId = _kind == TxKind.transfer ? _destinationId : null;
    tx.categoryId = _kind == TxKind.transfer ? null : _categoryId;
    tx.commerce = _commerceCtrl.text.trim();
    tx.note = _noteCtrl.text.trim();
    tx.method = _methodCtrl.text.trim();
    if (tx.id == null) tx.origin = 'manual';

    await store.saveTransaction(
      tx,
      recurrencePeriod:
          (!_isEdit && _recurrent && _kind != TxKind.transfer) ? _period : null,
    );
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final ex = widget.existing;
    if (ex?.id == null) return;
    final ok = await showIOSConfirmDialog(
      context,
      title: 'Eliminar movimiento',
      message: _isGenerated
          ? 'Esta es una ocurrencia generada por una regla recurrente. Se eliminará solo esta ocurrencia; la regla seguirá activa.'
          : 'Esta acción no se puede deshacer.',
    );
    if (ok == true && mounted) {
      await context.read<LuquitasStore>().deleteTransaction(ex!.id!);
      if (mounted) Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final store = context.watch<LuquitasStore>();
    final isTransfer = _kind == TxKind.transfer;

    return Scaffold(
      appBar: AppBar(
        leading: TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        leadingWidth: 92,
        title: Text(_isEdit ? 'Editar movimiento' : 'Nuevo movimiento'),
        actions: [
          if (!_isEdit)
            IconButton(
              tooltip: 'Subir captura IA',
              icon: const Icon(Icons.photo_camera),
              color: scheme.primary,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CapturesScreen()),
              ),
            ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: context.pageGradient),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            SegmentedPills<TxKind>(
              options: const [
                (TxKind.expense, 'Gasto'),
                (TxKind.income, 'Ingreso'),
                (TxKind.transfer, 'Transferencia'),
              ],
              selected: _kind,
              onChanged: (k) {
                setState(() {
                  _kind = k;
                  if (k == TxKind.income) {
                    final cats = store.categoriesOf('ingreso');
                    if (cats.isNotEmpty) _categoryId = cats.first.id;
                  } else if (k == TxKind.expense) {
                    final cats = store.categoriesOf('gasto');
                    if (cats.isNotEmpty &&
                        cats.every((c) => c.id != _categoryId)) {
                      _categoryId = cats.first.id;
                    }
                  }
                  if (k == TxKind.transfer) _recurrent = false;
                });
              },
            ),
            const SizedBox(height: 20),
            Column(
              children: [
                Text(
                  isTransfer ? 'Monto a transferir' : 'Monto en soles',
                  style: theme.textTheme.bodySmall,
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('S/ ',
                        style: theme.textTheme.headlineMedium
                            ?.copyWith(color: scheme.primary)),
                    SizedBox(
                      width: 190,
                      child: TextField(
                        controller: _amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.displayMedium?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        decoration: const InputDecoration(
                          hintText: '0.00',
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            GroupedList(
              children: [
                if (!isTransfer)
                  _FormRow(
                    label: 'Categoría',
                    value: store.categoryName(_categoryId),
                    onTap: _pickCategory,
                  ),
                _FormRow(
                  label: isTransfer ? 'Cuenta origen' : 'Cuenta',
                  value: store.accountName(_accountId),
                  onTap: () => _pickAccount(destination: false),
                ),
                if (isTransfer)
                  _FormRow(
                    label: 'Cuenta destino',
                    value: _destinationId == null
                        ? 'Elegir'
                        : store.accountName(_destinationId),
                    onTap: () => _pickAccount(destination: true),
                  ),
                _TextFormRow(
                  label: 'Comercio',
                  controller: _commerceCtrl,
                  hint: isTransfer ? 'Ej. Ahorros del mes' : 'Ej. Mercado Central',
                ),
                _TextFormRow(
                  label: 'Método de pago',
                  controller: _methodCtrl,
                  hint: 'Opcional',
                ),
                _TextFormRow(
                  label: 'Nota',
                  controller: _noteCtrl,
                  hint: 'Opcional',
                ),
                _FormRow(
                  label: 'Fecha',
                  value: shortDate(_date),
                  onTap: () async {
                    final picked = await showIOSDatePicker(context, _date);
                    if (picked != null) {
                      setState(() {
                        _date = DateTime(
                          picked.year,
                          picked.month,
                          picked.day,
                          _date.hour,
                          _date.minute,
                        );
                      });
                    }
                  },
                ),
                if (!isTransfer && !_isGenerated)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('Repetir (recurrente)',
                              style: theme.textTheme.bodyMedium),
                        ),
                        CupertinoSwitch(
                          value: _recurrent,
                          activeTrackColor: const Color(0xFF34C759),
                          onChanged: (v) => setState(() => _recurrent = v),
                        ),
                      ],
                    ),
                  ),
                if (!_isEdit && _recurrent && !isTransfer)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Periodicidad',
                            style: theme.textTheme.labelMedium),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final p in RecurrencePeriod.values)
                              ChoiceChip(
                                label: Text(p.label),
                                selected: _period == p,
                                onSelected: (_) =>
                                    setState(() => _period = p),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Se crearán las ocurrencias automáticamente al abrir la app.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            if (_isGenerated) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(Icons.repeat, color: scheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Ocurrencia generada por una regla recurrente. Los cambios de monto/categoría aplican solo a esta ocurrencia; edita la regla en Ajustes → Recurrentes.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            PrimaryGradientButton(
              label: _isEdit ? 'Guardar cambios' : 'Guardar movimiento',
              loading: _saving,
              onPressed: _save,
            ),
            if (_isEdit) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: _delete,
                icon: Icon(Icons.delete_outline, color: scheme.error),
                label: Text(
                  'Eliminar movimiento',
                  style: TextStyle(color: scheme.error),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FormRow extends StatelessWidget {
  const _FormRow({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            Text(label, style: theme.textTheme.bodyMedium),
            const Spacer(),
            Flexible(
              child: Text(
                value,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right,
                size: 20, color: theme.colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _TextFormRow extends StatelessWidget {
  const _TextFormRow({
    required this.label,
    required this.controller,
    this.hint = '',
  });

  final String label;
  final TextEditingController controller;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 105,
            child: Text(label, style: theme.textTheme.bodyMedium),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              textAlign: TextAlign.right,
              style: theme.textTheme.bodyMedium,
              decoration: InputDecoration(
                hintText: hint,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryPicker extends StatelessWidget {
  const _CategoryPicker({
    required this.store,
    required this.type,
    required this.selectedId,
  });

  final LuquitasStore store;
  final String type;
  final int? selectedId;

  @override
  Widget build(BuildContext context) {
    final cats = store.categoriesOf(type);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 16),
            Text('Elige una categoría',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Flexible(
              child: GridView.builder(
                shrinkWrap: true,
                itemCount: cats.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.82,
                ),
                itemBuilder: (context, i) {
                  final c = cats[i];
                  final selected = c.id == selectedId;
                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.pop(context, c.id),
                    child: Column(
                      children: [
                        CategoryAvatar(
                          iconKey: c.iconKey,
                          color: c.color,
                          size: 52,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          c.name,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: selected
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).colorScheme.onSurface,
                                fontWeight:
                                    selected ? FontWeight.w700 : FontWeight.w600,
                              ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountPicker extends StatelessWidget {
  const _AccountPicker({
    required this.store,
    required this.selectedId,
    this.excludeId,
  });

  final LuquitasStore store;
  final int? selectedId;
  final int? excludeId;

  @override
  Widget build(BuildContext context) {
    final accounts =
        store.activeAccounts.where((a) => a.id != excludeId).toList();
    return SafeArea(
      child: GroupedList(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: Text('Elige una cuenta',
                style: Theme.of(context).textTheme.titleMedium),
          ),
          for (final acc in accounts)
            GroupRow(
              icon: acc.icon,
              title: acc.name,
              trailingText:
                  acc.id == selectedId ? '✓' : money(store.balanceOfAccount(acc.id!)),
              showChevron: false,
              onTap: () => Navigator.pop(context, acc.id),
            ),
        ],
      ),
    );
  }
}
