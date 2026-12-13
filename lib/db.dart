import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class LuquitasDb {
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, 'luquitas.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
    );
    await _seedDefaults(_db!);
    return _db!;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE accounts(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        initial_balance REAL NOT NULL DEFAULT 0,
        currency TEXT NOT NULL DEFAULT 'PEN',
        active INTEGER NOT NULL DEFAULT 1
      )''');
    await db.execute('''
      CREATE TABLE categories(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        icon TEXT NOT NULL,
        color INTEGER NOT NULL,
        budget REAL,
        active INTEGER NOT NULL DEFAULT 1
      )''');
    await db.execute('''
      CREATE TABLE transactions(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL,
        amount REAL NOT NULL,
        currency TEXT NOT NULL DEFAULT 'PEN',
        fecha TEXT NOT NULL,
        category_id INTEGER,
        account_id INTEGER NOT NULL,
        destination_account_id INTEGER,
        comercio TEXT NOT NULL DEFAULT '',
        nota TEXT NOT NULL DEFAULT '',
        metodo TEXT NOT NULL DEFAULT '',
        origen TEXT NOT NULL DEFAULT 'manual',
        capture_id INTEGER,
        rule_id INTEGER,
        scheduled_key TEXT
      )''');
    await db.execute(
      'CREATE UNIQUE INDEX idx_tx_rule_date ON transactions(rule_id, scheduled_key) WHERE rule_id IS NOT NULL',
    );
    await db.execute('''
      CREATE TABLE captures(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        path TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'pendiente',
        datos_extraidos TEXT,
        confianza REAL,
        error_mensaje TEXT,
        created_at TEXT NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE analyses(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        periodo TEXT NOT NULL,
        resumen TEXT NOT NULL,
        created_at TEXT NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE recurring_rules(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL,
        amount REAL NOT NULL,
        currency TEXT NOT NULL DEFAULT 'PEN',
        category_id INTEGER,
        account_id INTEGER NOT NULL,
        comercio TEXT NOT NULL DEFAULT '',
        nota TEXT NOT NULL DEFAULT '',
        metodo TEXT NOT NULL DEFAULT '',
        periodicidad TEXT NOT NULL,
        fecha_inicio TEXT NOT NULL,
        proxima_fecha TEXT NOT NULL,
        anchor_day INTEGER NOT NULL,
        activa INTEGER NOT NULL DEFAULT 1
      )''');
    await db.execute('''
      CREATE TABLE settings(
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )''');
  }

  Future<void> _seedDefaults(Database db) async {
    final accCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM accounts'),
    );
    if ((accCount ?? 0) > 0) return;

    const accounts = <(String, String)>[
      ('Banco', 'banco'),
      ('Yape', 'billetera'),
      ('Plin', 'billetera'),
      ('Efectivo', 'efectivo'),
      ('Tarjeta', 'tarjeta'),
    ];
    for (final (name, type) in accounts) {
      await db.insert('accounts', {
        'name': name,
        'type': type,
        'initial_balance': 0,
        'currency': 'PEN',
        'active': 1,
      });
    }

    // (nombre, icono, color)
    const expenseSeed = <(String, String, int)>[
      ('Alimentación', 'restaurant', 0xFF0A5C27),
      ('Vivienda', 'home', 0xFF7F3C11),
      ('Transporte', 'bus', 0xFFF5B719),
      ('Servicios básicos', 'bolt', 0xFFB45309),
      ('Salud', 'health', 0xFFBA1A1A),
      ('Educación', 'school', 0xFF004219),
      ('Entretenimiento', 'movie', 0xFF612700),
      ('Compras', 'shopping', 0xFF7A5900),
      ('Deudas', 'debt', 0xFF8C461B),
      ('Otros', 'other', 0xFF707A6E),
    ];
    const incomeSeed = <(String, String, int)>[
      ('Sueldo', 'work', 0xFF006E0E),
      ('Negocio', 'business', 0xFF48D145),
      ('Freelance', 'laptop', 0xFF0A5C27),
      ('Pensión', 'pension', 0xFF7A5900),
      ('Otros ingresos', 'payments', 0xFF707A6E),
    ];
    for (final (name, icon, color) in expenseSeed) {
      await db.insert('categories', {
        'name': name,
        'type': 'gasto',
        'icon': icon,
        'color': color,
        'budget': null,
        'active': 1,
      });
    }
    for (final (name, icon, color) in incomeSeed) {
      await db.insert('categories', {
        'name': name,
        'type': 'ingreso',
        'icon': icon,
        'color': color,
        'budget': null,
        'active': 1,
      });
    }
  }

  // ---------- Consultas generales ----------
  Future<List<Map<String, dynamic>>> all(String table, {String? orderBy}) async {
    final db = await database;
    return db.query(table, orderBy: orderBy);
  }

  Future<String?> setting(String key) async {
    final db = await database;
    final rows = await db.query('settings', where: 'key = ?', whereArgs: [key]);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---------- CRUD genérico ----------
  Future<int> insert(String table, Map<String, Object?> map) async {
    final db = await database;
    return db.insert(table, map);
  }

  Future<int> insertOrIgnore(String table, Map<String, Object?> map) async {
    final db = await database;
    return db.insert(table, map, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> update(String table, Map<String, Object?> map, int id) async {
    final db = await database;
    await db.update(table, map, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> delete(String table, int id) async {
    final db = await database;
    await db.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> wipeAll() async {
    final db = await database;
    for (final t in [
      'transactions',
      'captures',
      'analyses',
      'recurring_rules',
      'categories',
      'accounts',
      'settings',
    ]) {
      await db.delete(t);
    }
    await _seedDefaults(db);
  }
}

/// Paleta de colores ofrecida al crear/editar categorías.
const List<Color> categoryPalette = [
  Color(0xFF0A5C27),
  Color(0xFFF5B719),
  Color(0xFF48D145),
  Color(0xFF8C461B),
  Color(0xFFBA1A1A),
  Color(0xFF7A5900),
  Color(0xFF612700),
  Color(0xFF004219),
  Color(0xFF006E0E),
  Color(0xFF707A6E),
];
