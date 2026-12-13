import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'db.dart';
import 'models.dart';
import 'services/gemini_service.dart';
import 'services/export_service.dart';

enum DashboardPeriod { thisMonth, last3Months }

class MovementFilter {
  String query = '';
  TxKind? kind; // null = Todos
  int? accountId;
}

class LuquitasStore extends ChangeNotifier with WidgetsBindingObserver {
  LuquitasStore() {
    _gemini = GeminiService(http.Client());
  }

  final LuquitasDb _db = LuquitasDb();
  late final GeminiService _gemini;
  final FlutterSecureStorage _secure = const FlutterSecureStorage();
  final ImagePicker _picker = ImagePicker();
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  Timer? _onlineTimer;
  int _onlineSeq = 0;

  bool loading = true;
  bool onboarded = false;
  String? errorMessage;
  List<Account> accounts = [];
  List<Category> categories = [];
  List<Tx> transactions = [];
  List<CaptureItem> captures = [];
  List<Analysis> analyses = [];
  List<RecurringRule> rules = [];

  ThemeMode themeMode = ThemeMode.system;
  String? apiKey;
  bool online = false;
  bool busy = false;

  DashboardPeriod period = DashboardPeriod.thisMonth;
  final MovementFilter movementFilter = MovementFilter();

  static const _apiKeyStorageKey = 'gemini_api_key';

  // ---------------- Inicialización ----------------
  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);
    try {
      await _db.database; // crea + siembra
      apiKey = await _secure.read(key: _apiKeyStorageKey);
      final onboardedVal = await _db.setting('onboarded');
      onboarded = onboardedVal == '1';
      final themeVal = await _db.setting('theme_mode');
      themeMode = switch (themeVal) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      await _refreshOnline();
      // Re-chequear ante cualquier cambio de red, cada 15 s por si el
      // evento del SO se pierde, y al volver a primer plano (ver abajo).
      _connSub = Connectivity().onConnectivityChanged.listen((_) {
        _refreshOnline();
      });
      _onlineTimer = Timer.periodic(
        const Duration(seconds: 15),
        (_) => _refreshOnline(),
      );
      await _generateDueRecurrences();
      await reload();
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> reload() async {
    accounts = (await _db.all('accounts', orderBy: 'id'))
        .map(Account.fromMap)
        .toList();
    categories = (await _db.all('categories', orderBy: 'id'))
        .map(Category.fromMap)
        .toList();
    transactions = (await _db.all('transactions', orderBy: 'fecha DESC, id DESC'))
        .map(Tx.fromMap)
        .toList();
    captures = (await _db.all('captures', orderBy: 'created_at DESC'))
        .map(CaptureItem.fromMap)
        .toList();
    analyses = (await _db.all('analyses', orderBy: 'created_at DESC'))
        .map(Analysis.fromMap)
        .toList();
    rules = (await _db.all('recurring_rules', orderBy: 'id'))
        .map(RecurringRule.fromMap)
        .toList();
    notifyListeners();
  }

  /// "En línea" solo si hay interfaz de red **e** internet real alcanzable.
  /// Antes se confiaba solo en el tipo de conexión (Wi‑Fi/datos), y el
  /// indicador podía quedarse en "En línea" tras apagar el Wi‑Fi.
  Future<void> _refreshOnline() async {
    final seq = ++_onlineSeq;
    bool reachable;
    try {
      final results = await Connectivity().checkConnectivity();
      final hasInterface =
          results.any((r) => r != ConnectivityResult.none);
      if (!hasInterface) {
        reachable = false;
      } else {
        final addresses = await InternetAddress.lookup(
          'generativelanguage.googleapis.com',
        ).timeout(const Duration(seconds: 4));
        reachable = addresses.isNotEmpty;
      }
    } catch (_) {
      reachable = false;
    }
    if (seq != _onlineSeq) return; // una verificación más nueva ya respondió
    if (reachable != online) {
      online = reachable;
      notifyListeners();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshOnline();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _onlineTimer?.cancel();
    _connSub?.cancel();
    super.dispose();
  }

  // ---------------- Onboarding / ajustes ----------------
  Future<void> completeOnboarding({
    required Map<int, double> initialBalances,
    String? geminiKey,
  }) async {
    for (final entry in initialBalances.entries) {
      final acc = accountById(entry.key);
      if (acc != null) {
        acc.initialBalance = entry.value;
        await _db.update('accounts', acc.toMap(), acc.id!);
      }
    }
    if (geminiKey != null && geminiKey.trim().isNotEmpty) {
      await setApiKey(geminiKey.trim());
    }
    await _db.setSetting('onboarded', '1');
    onboarded = true;
    await reload();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    await _db.setSetting(
      'theme_mode',
      switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      },
    );
    notifyListeners();
  }

  Future<void> setApiKey(String key) async {
    apiKey = key;
    await _secure.write(key: _apiKeyStorageKey, value: key);
    notifyListeners();
  }

  Future<void> clearApiKey() async {
    apiKey = null;
    await _secure.delete(key: _apiKeyStorageKey);
    notifyListeners();
  }

  String get maskedApiKey {
    if (apiKey == null || apiKey!.length < 4) return 'Sin clave';
    return '••••${apiKey!.substring(apiKey!.length - 4)}';
  }

  Future<bool> testGeminiConnection() async {
    if (apiKey == null) throw GeminiException('Configura tu API key primero.');
    return _gemini.testConnection(apiKey!);
  }

  Future<void> wipeAllData() async {
    await _db.wipeAll();
    await _secure.delete(key: _apiKeyStorageKey);
    apiKey = null;
    onboarded = false;
    themeMode = ThemeMode.system;
    await reload();
  }

  // ---------------- Lookup ----------------
  Account? accountById(int? id) {
    for (final a in accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  Category? categoryById(int? id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  String accountName(int? id) => accountById(id)?.name ?? '—';
  String categoryName(int? id) => categoryById(id)?.name ?? '—';

  List<Account> get activeAccounts => accounts.where((a) => a.active).toList();
  List<Category> categoriesOf(String type) =>
      categories.where((c) => c.active && c.type == type).toList();

  // ---------------- Cálculos (§9) ----------------
  double balanceOfAccount(int accountId) {
    final acc = accountById(accountId);
    if (acc == null) return 0;
    var balance = acc.initialBalance;
    for (final t in transactions) {
      if (t.isTransfer) {
        if (t.accountId == accountId) balance -= t.amount;
        if (t.destinationAccountId == accountId) balance += t.amount;
      } else if (t.accountId == accountId) {
        balance += t.isIncome ? t.amount : -t.amount;
      }
    }
    return balance;
  }

  double get totalBalance =>
      activeAccounts.fold(0, (sum, a) => sum + balanceOfAccount(a.id!));

  ({DateTime start, DateTime end}) get periodRange {
    final now = DateTime.now();
    final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
    switch (period) {
      case DashboardPeriod.thisMonth:
        return (start: startOfMonth(now), end: end);
      case DashboardPeriod.last3Months:
        return (start: addMonths(startOfMonth(now), -2), end: end);
    }
  }

  String get periodLabel {
    final r = periodRange;
    if (r.start.year == r.end.year && r.start.month == r.end.month) {
      return '${monthLong(r.start)} ${r.start.year}';
    }
    return '${monthShort(r.start)} ${r.start.year} – ${monthShort(r.end)} ${r.end.year}';
  }

  List<Tx> txInRange(DateTime start, DateTime end) => transactions
      .where((t) => !t.date.isBefore(start) && !t.date.isAfter(end))
      .toList();

  List<Tx> get periodTransactions {
    final r = periodRange;
    return txInRange(r.start, r.end);
  }

  double incomeIn(List<Tx> txs) =>
      txs.where((t) => t.isIncome).fold(0, (s, t) => s + t.amount);
  double expenseIn(List<Tx> txs) =>
      txs.where((t) => t.isExpense).fold(0, (s, t) => s + t.amount);

  double get periodIncome => incomeIn(periodTransactions);
  double get periodExpense => expenseIn(periodTransactions);
  double get periodBalance => periodIncome - periodExpense;
  double? get savingsRate {
    if (periodIncome == 0) return null;
    return (periodIncome - periodExpense) / periodIncome * 100;
  }

  double? variationVsPrevious(double current, bool isIncome) {
    final r = periodRange;
    final spanDays = r.end.difference(r.start).inDays + 1;
    final prevEnd = r.start.subtract(const Duration(days: 1));
    final prevStart = prevEnd.subtract(Duration(days: spanDays - 1));
    final prevTxs = txInRange(prevStart, prevEnd);
    final prev = isIncome ? incomeIn(prevTxs) : expenseIn(prevTxs);
    if (prev == 0) return null;
    return (current - prev) / prev * 100;
  }

  /// Últimos 6 meses (incluye el actual) para el gráfico de barras.
  List<({DateTime month, double income, double expense})> last6Months() {
    final now = DateTime.now();
    final result = <({DateTime month, double income, double expense})>[];
    for (var i = 5; i >= 0; i--) {
      final m = addMonths(startOfMonth(now), -i);
      final end = DateTime(m.year, m.month + 1, 0, 23, 59, 59);
      final txs = txInRange(m, end);
      result.add((month: m, income: incomeIn(txs), expense: expenseIn(txs)));
    }
    return result;
  }

  Map<int, double> expenseByCategory(List<Tx> txs) {
    final map = <int, double>{};
    for (final t in txs.where((e) => e.isExpense)) {
      map[t.categoryId ?? -1] = (map[t.categoryId ?? -1] ?? 0) + t.amount;
    }
    return map;
  }

  List<({String commerce, double amount, int count})> topMerchants(List<Tx> txs) {
    final map = <String, (double, int)>{};
    for (final t in txs.where((e) => e.isExpense)) {
      final key = t.commerce.trim().isEmpty ? categoryName(t.categoryId) : t.commerce.trim();
      final cur = map[key] ?? (0.0, 0);
      map[key] = (cur.$1 + t.amount, cur.$2 + 1);
    }
    final list = map.entries
        .map((e) => (commerce: e.key, amount: e.value.$1, count: e.value.$2))
        .toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));
    return list.take(5).toList();
  }

  double spentInCategoryThisMonth(int categoryId) {
    final now = DateTime.now();
    final txs = txInRange(startOfMonth(now), DateTime(now.year, now.month + 1, 0, 23, 59, 59));
    return txs
        .where((t) => t.isExpense && t.categoryId == categoryId)
        .fold(0, (s, t) => s + t.amount);
  }

  // ---------------- Movimientos ----------------
  Future<void> saveTransaction(
    Tx tx, {
    RecurrencePeriod? recurrencePeriod,
  }) async {
    if (tx.id == null) {
      int? ruleId;
      if (recurrencePeriod != null && !tx.isTransfer) {
        final rule = RecurringRule(
          kind: tx.kind,
          amount: tx.amount,
          currency: tx.currency,
          categoryId: tx.categoryId,
          accountId: tx.accountId,
          commerce: tx.commerce,
          note: tx.note,
          method: tx.method,
          period: recurrencePeriod,
          startDate: tx.date,
          nextDate: recurrencePeriod.nextAfter(tx.date, tx.date.day),
          anchorDay: tx.date.day,
        );
        ruleId = await _db.insert('recurring_rules', rule.toMap());
        tx.ruleId = ruleId;
      }
      final id = await _db.insert('transactions', tx.toMap());
      tx.id = id;
    } else {
      await _db.update('transactions', tx.toMap(), tx.id!);
    }
    await reload();
  }

  Future<void> deleteTransaction(int id) async {
    await _db.delete('transactions', id);
    await reload();
  }

  Future<void> _generateDueRecurrences() async {
    final ruleMaps = await _db.all('recurring_rules');
    final today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    for (final m in ruleMaps) {
      final rule = RecurringRule.fromMap(m);
      if (!rule.active) continue;
      var next = rule.nextDate;
      var guard = 0;
      while (!next.isAfter(today) && guard < 400) {
        final tx = Tx(
          kind: rule.kind,
          amount: rule.amount,
          currency: rule.currency,
          date: next,
          categoryId: rule.categoryId,
          accountId: rule.accountId,
          commerce: rule.commerce,
          note: rule.note,
          method: rule.method,
          origin: 'recurrente',
          ruleId: rule.id,
        );
        await _db.insertOrIgnore('transactions', tx.toMap());
        next = rule.period.nextAfter(next, rule.anchorDay);
        guard++;
      }
      if (next != rule.nextDate) {
        rule.nextDate = next;
        await _db.update('recurring_rules', rule.toMap(), rule.id!);
      }
    }
  }

  // ---------------- Categorías y cuentas ----------------
  Future<void> saveCategory(Category c) async {
    if (c.id == null) {
      await _db.insert('categories', c.toMap());
    } else {
      await _db.update('categories', c.toMap(), c.id!);
    }
    await reload();
  }

  Future<void> archiveCategory(int id) async {
    final c = categoryById(id);
    if (c == null) return;
    c.active = false;
    await _db.update('categories', c.toMap(), id);
    await reload();
  }

  Future<void> saveAccount(Account a) async {
    if (a.id == null) {
      await _db.insert('accounts', a.toMap());
    } else {
      await _db.update('accounts', a.toMap(), a.id!);
    }
    await reload();
  }

  Future<void> archiveAccount(int id) async {
    final a = accountById(id);
    if (a == null) return;
    a.active = false;
    await _db.update('accounts', a.toMap(), id);
    await reload();
  }

  // ---------------- Reglas recurrentes ----------------
  Future<void> setRuleActive(int id, bool active) async {
    for (final r in rules) {
      if (r.id == id) {
        r.active = active;
        await _db.update('recurring_rules', r.toMap(), id);
      }
    }
    await reload();
  }

  Future<void> deleteRule(int id) async {
    await _db.delete('recurring_rules', id);
    await reload();
  }

  // ---------------- Capturas e IA ----------------
  Future<CaptureItem?> pickCapture(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (picked == null) return null;
    final docs = await getApplicationDocumentsDirectory();
    final capDir = Directory('${docs.path}/capturas');
    if (!capDir.existsSync()) capDir.createSync(recursive: true);
    final dest = File('${capDir.path}/capture_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await File(picked.path).copy(dest.path);
    final capture = CaptureItem(path: dest.path, createdAt: DateTime.now());
    final id = await _db.insert('captures', capture.toMap());
    capture.id = id;
    await reload();
    return capture;
  }

  Future<void> processCapture(int captureId) async {
    if (apiKey == null) throw GeminiException('Configura tu API key de Gemini en Ajustes.');
    if (!online) throw GeminiException('Sin internet: la IA no está disponible.');
    final capture = captures.firstWhere((c) => c.id == captureId);
    capture.status = 'procesando';
    capture.error = null;
    await _db.update('captures', capture.toMap(), captureId);
    notifyListeners();
    try {
      final extracted = await _gemini.extractFromImage(
        apiKey: apiKey!,
        imageFile: File(capture.path),
        expenseCategories: categoriesOf('gasto').map((c) => c.name).toList(),
        incomeCategories: categoriesOf('ingreso').map((c) => c.name).toList(),
      );
      capture.extractedJson = jsonEncode({
        'monto': extracted.amount,
        'fecha': extracted.dateIso,
        'comercio': extracted.commerce,
        'categoria_sugerida': extracted.categorySuggestion,
        'tipo': extracted.kind,
        'confianza': extracted.confidence,
      });
      capture.confidence = extracted.confidence;
      capture.status = 'extraida';
      await _db.update('captures', capture.toMap(), captureId);
    } catch (e) {
      capture.status = 'error';
      capture.error = e is GeminiException ? e.message : e.toString();
      await _db.update('captures', capture.toMap(), captureId);
    }
    await reload();
  }

  Future<void> confirmCapture(CaptureItem capture, Tx tx) async {
    tx.captureId = capture.id;
    tx.origin = 'captura_ia';
    await _db.insert('transactions', tx.toMap());
    capture.status = 'confirmada';
    await _db.update('captures', capture.toMap(), capture.id!);
    await reload();
  }

  Future<void> discardCapture(int captureId) async {
    final capture = captures.where((c) => c.id == captureId).firstOrNull;
    await _db.delete('captures', captureId);
    try {
      if (capture != null) await File(capture.path).delete();
    } catch (_) {}
    await reload();
  }

  List<CaptureItem> get pendingCaptures =>
      captures.where((c) => c.status == 'pendiente' || c.status == 'procesando' || c.status == 'error').toList();
  List<CaptureItem> get extractedCaptures =>
      captures.where((c) => c.status == 'extraida').toList();

  // ---------------- Análisis IA ----------------
  Map<String, dynamic> _analysisAggregates() {
    final txs = periodTransactions;
    final r = periodRange;
    final prevEnd = r.start.subtract(const Duration(days: 1));
    final spanDays = r.end.difference(r.start).inDays + 1;
    final prevStart = prevEnd.subtract(Duration(days: spanDays - 1));
    final prevTxs = txInRange(prevStart, prevEnd);
    final byCat = expenseByCategory(txs);
    // Datos recortados para una respuesta rápida: solo las categorías con
    // mayor gasto y los presupuestos efectivamente en riesgo (>= 80 %).
    final topCats = byCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final budgets = categoriesOf('gasto')
        .where((c) => c.budget != null && c.budget! > 0)
        .map((c) => (
              name: c.name,
              budget: c.budget!,
              spent: spentInCategoryThisMonth(c.id!),
            ))
        .where((b) => b.spent / b.budget >= 0.8)
        .toList()
      ..sort((a, b) => (b.spent / b.budget).compareTo(a.spent / a.budget));
    final budgetMaps = budgets
        .take(5)
        .map((b) => {
              'categoria': b.name,
              'presupuesto': b.budget,
              'gastado': b.spent,
              'pct_usado': (b.spent / b.budget * 100).round(),
            })
        .toList();
    return {
      'periodo': periodLabel,
      'ingresos': periodIncome,
      'gastos': periodExpense,
      'balance': periodBalance,
      'tasa_ahorro_pct': savingsRate,
      'ingresos_periodo_anterior': incomeIn(prevTxs),
      'gastos_periodo_anterior': expenseIn(prevTxs),
      'gasto_por_categoria_top': {
        for (final e in topCats.take(8)) categoryName(e.key): e.value,
      },
      'saldos_por_cuenta': {
        for (final a in activeAccounts) a.name: balanceOfAccount(a.id!),
      },
      'presupuestos_en_riesgo': budgetMaps,
      'top_comercios': topMerchants(txs)
          .map((m) => {'comercio': m.commerce, 'total': m.amount, 'veces': m.count})
          .toList(),
    };
  }

  Future<Analysis> generateAnalysis() async {
    if (apiKey == null) throw GeminiException('Configura tu API key de Gemini en Ajustes.');
    if (!online) throw GeminiException('Sin internet: la IA no está disponible.');
    busy = true;
    notifyListeners();
    try {
      final text = await _gemini.summarize(
        apiKey: apiKey!,
        aggregates: _analysisAggregates(),
      );
      final analysis = Analysis(
        periodLabel: periodLabel,
        resumen: text,
        createdAt: DateTime.now(),
      );
      final id = await _db.insert('analyses', analysis.toMap());
      analysis.id = id;
      await reload();
      return analysis;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  // ---------------- Exportación ----------------
  List<Tx> get filteredTransactions {
    var list = transactions;
    final f = movementFilter;
    if (f.accountId != null) {
      list = list
          .where((t) => t.accountId == f.accountId || t.destinationAccountId == f.accountId)
          .toList();
    }
    if (f.kind != null) {
      list = list.where((t) => t.kind == f.kind).toList();
    }
    if (f.query.trim().isNotEmpty) {
      final q = f.query.trim().toLowerCase();
      list = list
          .where((t) =>
              t.commerce.toLowerCase().contains(q) ||
              t.note.toLowerCase().contains(q) ||
              categoryName(t.categoryId).toLowerCase().contains(q))
          .toList();
    }
    return list;
  }

  Future<File> exportData(ExportFormat format) async {
    final txs = filteredTransactions;
    if (txs.isEmpty) throw Exception('No hay movimientos con los filtros actuales.');
    final byCat = <String, double>{};
    final byMonth = <String, (double, double)>{};
    for (final t in txs.where((e) => e.isExpense)) {
      final name = categoryName(t.categoryId);
      byCat[name] = (byCat[name] ?? 0) + t.amount;
    }
    for (final t in txs) {
      final key = isoDate(DateTime(t.date.year, t.date.month, 1)).substring(0, 7);
      final cur = byMonth[key] ?? (0.0, 0.0);
      byMonth[key] = (
        cur.$1 + (t.isIncome ? t.amount : 0),
        cur.$2 + (t.isExpense ? t.amount : 0),
      );
    }
    final data = ExportData(
      transactions: txs,
      categoryName: categoryName,
      accountName: accountName,
      categoryTotals: byCat,
      monthlyTotals: byMonth,
      budgets: categoriesOf('gasto')
          .where((c) => c.budget != null)
          .map((c) => (
                name: c.name,
                spent: spentInCategoryThisMonth(c.id!),
                limit: c.budget!,
              ))
          .toList(),
      incomeTotal: incomeIn(txs),
      expenseTotal: expenseIn(txs),
    );
    return buildExportFile(format, data);
  }

  void setBusy(bool v) {
    busy = v;
    notifyListeners();
  }

  /// Notifica a la UI cuando cambia un filtro/periodo (uso desde pantallas).
  void poke() => notifyListeners();
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
