import 'package:flutter/material.dart';

enum TxKind {
  expense('gasto', 'Gasto'),
  income('ingreso', 'Ingreso'),
  transfer('transferencia', 'Transferencia');

  const TxKind(this.value, this.label);
  final String value;
  final String label;

  static TxKind fromValue(String? v) => TxKind.values.firstWhere(
        (e) => e.value == v,
        orElse: () => TxKind.expense,
      );
}

enum RecurrencePeriod {
  daily('diaria', 'Diaria'),
  weekly('semanal', 'Semanal'),
  biweekly('quincenal', 'Quincenal'),
  monthly('mensual', 'Mensual');

  const RecurrencePeriod(this.value, this.label);
  final String value;
  final String label;

  static RecurrencePeriod fromValue(String? v) =>
      RecurrencePeriod.values.firstWhere(
        (e) => e.value == v,
        orElse: () => RecurrencePeriod.monthly,
      );

  /// Siguiente fecha tras [from]. Para mensual se usa el día ancla
  /// (29–31 caen en el último día de meses cortos).
  DateTime nextAfter(DateTime from, int anchorDay) {
    final d = DateTime(from.year, from.month, from.day);
    switch (this) {
      case RecurrencePeriod.daily:
        return d.add(const Duration(days: 1));
      case RecurrencePeriod.weekly:
        return d.add(const Duration(days: 7));
      case RecurrencePeriod.biweekly:
        return d.add(const Duration(days: 14));
      case RecurrencePeriod.monthly:
        final monthIndex = d.month == 12 ? 1 : d.month + 1;
        final year = d.month == 12 ? d.year + 1 : d.year;
        final lastDay = DateTime(year, monthIndex + 1, 0).day;
        final day = anchorDay.clamp(1, lastDay);
        return DateTime(year, monthIndex, day);
    }
  }
}

class Account {
  Account({
    this.id,
    required this.name,
    required this.type,
    this.initialBalance = 0,
    this.currency = 'PEN',
    this.active = true,
  });

  int? id;
  String name;
  String type; // efectivo | banco | billetera | tarjeta
  double initialBalance;
  String currency;
  bool active;

  IconData get icon {
    switch (type) {
      case 'banco':
        return Icons.account_balance;
      case 'billetera':
        return Icons.qr_code_2;
      case 'tarjeta':
        return Icons.credit_card;
      case 'efectivo':
      default:
        return Icons.wallet;
    }
  }

  String get typeLabel {
    switch (type) {
      case 'banco':
        return 'Cuenta bancaria';
      case 'billetera':
        return 'Billetera digital';
      case 'tarjeta':
        return 'Crédito / débito';
      case 'efectivo':
      default:
        return 'Dinero físico';
    }
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'type': type,
        'initial_balance': initialBalance,
        'currency': currency,
        'active': active ? 1 : 0,
      };

  factory Account.fromMap(Map<String, dynamic> m) => Account(
        id: m['id'] as int?,
        name: m['name'] as String,
        type: m['type'] as String? ?? 'efectivo',
        initialBalance: (m['initial_balance'] as num?)?.toDouble() ?? 0,
        currency: m['currency'] as String? ?? 'PEN',
        active: (m['active'] as int? ?? 1) == 1,
      );
}

class Category {
  Category({
    this.id,
    required this.name,
    required this.type, // gasto | ingreso
    required this.iconKey,
    required this.colorValue,
    this.budget,
    this.active = true,
  });

  int? id;
  String name;
  String type;
  String iconKey;
  int colorValue;
  double? budget;
  bool active;

  Color get color => Color(colorValue);
  bool get isExpense => type == 'gasto';

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'type': type,
        'icon': iconKey,
        'color': colorValue,
        'budget': budget,
        'active': active ? 1 : 0,
      };

  factory Category.fromMap(Map<String, dynamic> m) => Category(
        id: m['id'] as int?,
        name: m['name'] as String,
        type: m['type'] as String? ?? 'gasto',
        iconKey: m['icon'] as String? ?? 'category',
        colorValue: (m['color'] as int?) ?? 0xFF0A5C27,
        budget: (m['budget'] as num?)?.toDouble(),
        active: (m['active'] as int? ?? 1) == 1,
      );
}

/// Iconos disponibles para categorías (claves guardadas en BD).
IconData categoryIcon(String key) {
  switch (key) {
    case 'restaurant':
      return Icons.restaurant;
    case 'bus':
      return Icons.directions_bus;
    case 'home':
      return Icons.home;
    case 'bolt':
      return Icons.bolt;
    case 'health':
      return Icons.favorite;
    case 'school':
      return Icons.school;
    case 'movie':
      return Icons.movie;
    case 'shopping':
      return Icons.shopping_bag;
    case 'debt':
      return Icons.credit_card;
    case 'work':
      return Icons.work;
    case 'business':
      return Icons.storefront;
    case 'laptop':
      return Icons.laptop;
    case 'pension':
      return Icons.savings;
    case 'payments':
      return Icons.payments;
    case 'phone':
      return Icons.smartphone;
    case 'pets':
      return Icons.pets;
    case 'gift':
      return Icons.card_giftcard;
    case 'car':
      return Icons.directions_car;
    case 'flight':
      return Icons.flight;
    case 'other':
      return Icons.category;
    default:
      return Icons.label;
  }
}

const List<String> categoryIconKeys = [
  'restaurant', 'bus', 'home', 'bolt', 'health', 'school', 'movie',
  'shopping', 'debt', 'work', 'business', 'laptop', 'pension', 'payments',
  'phone', 'pets', 'gift', 'car', 'flight', 'other',
];

class Tx {
  Tx({
    this.id,
    required this.kind,
    required this.amount,
    this.currency = 'PEN',
    required this.date,
    this.categoryId,
    required this.accountId,
    this.destinationAccountId,
    this.commerce = '',
    this.note = '',
    this.method = '',
    this.origin = 'manual', // manual | captura_ia | recurrente
    this.captureId,
    this.ruleId,
  });

  int? id;
  TxKind kind;
  double amount;
  String currency;
  DateTime date;
  int? categoryId;
  int accountId;
  int? destinationAccountId;
  String commerce;
  String note;
  String method;
  String origin;
  int? captureId;
  int? ruleId;

  bool get isTransfer => kind == TxKind.transfer;
  bool get isExpense => kind == TxKind.expense;
  bool get isIncome => kind == TxKind.income;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'kind': kind.value,
        'amount': amount,
        'currency': currency,
        'fecha': date.toIso8601String(),
        'category_id': categoryId,
        'account_id': accountId,
        'destination_account_id': destinationAccountId,
        'comercio': commerce,
        'nota': note,
        'metodo': method,
        'origen': origin,
        'capture_id': captureId,
        'rule_id': ruleId,
        'scheduled_key': ruleId == null ? null : isoDate(date),
      };

  factory Tx.fromMap(Map<String, dynamic> m) => Tx(
        id: m['id'] as int?,
        kind: TxKind.fromValue(m['kind'] as String?),
        amount: (m['amount'] as num).toDouble(),
        currency: m['currency'] as String? ?? 'PEN',
        date: DateTime.tryParse(m['fecha'] as String? ?? '') ?? DateTime.now(),
        categoryId: m['category_id'] as int?,
        accountId: m['account_id'] as int,
        destinationAccountId: m['destination_account_id'] as int?,
        commerce: m['comercio'] as String? ?? '',
        note: m['nota'] as String? ?? '',
        method: m['metodo'] as String? ?? '',
        origin: m['origen'] as String? ?? 'manual',
        captureId: m['capture_id'] as int?,
        ruleId: m['rule_id'] as int?,
      );
}

class CaptureItem {
  CaptureItem({
    this.id,
    required this.path,
    this.status = 'pendiente',
    this.extractedJson,
    this.confidence,
    this.error,
    required this.createdAt,
  });

  int? id;
  String path;
  String status; // pendiente | procesando | extraida | confirmada | descartada | error
  String? extractedJson;
  double? confidence;
  String? error;
  DateTime createdAt;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'path': path,
        'status': status,
        'datos_extraidos': extractedJson,
        'confianza': confidence,
        'error_mensaje': error,
        'created_at': createdAt.toIso8601String(),
      };

  factory CaptureItem.fromMap(Map<String, dynamic> m) => CaptureItem(
        id: m['id'] as int?,
        path: m['path'] as String,
        status: m['status'] as String? ?? 'pendiente',
        extractedJson: m['datos_extraidos'] as String?,
        confidence: (m['confianza'] as num?)?.toDouble(),
        error: m['error_mensaje'] as String?,
        createdAt:
            DateTime.tryParse(m['created_at'] as String? ?? '') ?? DateTime.now(),
      );
}

class RecurringRule {
  RecurringRule({
    this.id,
    required this.kind,
    required this.amount,
    this.currency = 'PEN',
    this.categoryId,
    required this.accountId,
    this.commerce = '',
    this.note = '',
    this.method = '',
    required this.period,
    required this.startDate,
    required this.nextDate,
    required this.anchorDay,
    this.active = true,
  });

  int? id;
  TxKind kind; // expense | income
  double amount;
  String currency;
  int? categoryId;
  int accountId;
  String commerce;
  String note;
  String method;
  RecurrencePeriod period;
  DateTime startDate;
  DateTime nextDate;
  int anchorDay;
  bool active;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'kind': kind.value,
        'amount': amount,
        'currency': currency,
        'category_id': categoryId,
        'account_id': accountId,
        'comercio': commerce,
        'nota': note,
        'metodo': method,
        'periodicidad': period.value,
        'fecha_inicio': isoDate(startDate),
        'proxima_fecha': isoDate(nextDate),
        'anchor_day': anchorDay,
        'activa': active ? 1 : 0,
      };

  factory RecurringRule.fromMap(Map<String, dynamic> m) => RecurringRule(
        id: m['id'] as int?,
        kind: TxKind.fromValue(m['kind'] as String?),
        amount: (m['amount'] as num).toDouble(),
        currency: m['currency'] as String? ?? 'PEN',
        categoryId: m['category_id'] as int?,
        accountId: m['account_id'] as int,
        commerce: m['comercio'] as String? ?? '',
        note: m['nota'] as String? ?? '',
        method: m['metodo'] as String? ?? '',
        period: RecurrencePeriod.fromValue(m['periodicidad'] as String?),
        startDate:
            DateTime.tryParse(m['fecha_inicio'] as String? ?? '') ?? DateTime.now(),
        nextDate:
            DateTime.tryParse(m['proxima_fecha'] as String? ?? '') ?? DateTime.now(),
        anchorDay: (m['anchor_day'] as int?) ?? 1,
        active: (m['activa'] as int? ?? 1) == 1,
      );
}

class Analysis {
  Analysis({
    this.id,
    required this.periodLabel,
    required this.resumen,
    required this.createdAt,
  });

  int? id;
  String periodLabel;
  String resumen;
  DateTime createdAt;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'periodo': periodLabel,
        'resumen': resumen,
        'created_at': createdAt.toIso8601String(),
      };

  factory Analysis.fromMap(Map<String, dynamic> m) => Analysis(
        id: m['id'] as int?,
        periodLabel: m['periodo'] as String? ?? '',
        resumen: m['resumen'] as String? ?? '',
        createdAt:
            DateTime.tryParse(m['created_at'] as String? ?? '') ?? DateTime.now(),
      );
}

// ---------- Formato ----------
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _groupThousands(int n) {
  final s = n.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return buf.toString();
}

/// S/ 1,234.50 · con signo opcional (+/−/↔ según tipo)
String money(double v, {bool signed = false, TxKind? kind}) {
  final String prefix;
  if (kind == TxKind.transfer) {
    prefix = '↔ ';
  } else if (signed && kind == TxKind.income) {
    prefix = '+ ';
  } else if (signed && kind == TxKind.expense) {
    prefix = '− ';
  } else if (v < 0) {
    prefix = '− ';
  } else if (signed) {
    prefix = '+ ';
  } else {
    prefix = '';
  }
  final abs = v.abs();
  final intPart = abs.truncate();
  final cents = ((abs - intPart) * 100).round();
  var whole = intPart;
  var c = cents;
  if (c == 100) {
    whole += 1;
    c = 0;
  }
  return '$prefix''S/ ${_groupThousands(whole)}.${c.toString().padLeft(2, '0')}';
}

const _monthsShort = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun',
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
];
const _monthsLong = [
  'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
  'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
];

String monthShort(DateTime d) => _monthsShort[d.month - 1];
String monthLong(DateTime d) => _monthsLong[d.month - 1];

String shortDate(DateTime d) =>
    '${d.day} ${_monthsShort[d.month - 1]} ${d.year}';

String dayGroupLabel(DateTime d, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final date = DateTime(d.year, d.month, d.day);
  if (date == today) return 'Hoy · ${d.day} ${_monthsShort[d.month - 1]}';
  if (date == today.subtract(const Duration(days: 1))) {
    return 'Ayer · ${d.day} ${_monthsShort[d.month - 1]}';
  }
  return '${d.day} ${_monthsShort[d.month - 1]} ${d.year}';
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

DateTime startOfMonth(DateTime d) => DateTime(d.year, d.month, 1);
DateTime addMonths(DateTime d, int months) =>
    DateTime(d.year, d.month + months, 1);
