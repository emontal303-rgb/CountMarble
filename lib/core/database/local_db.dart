import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class LocalDb {
  static Database? _db;

  static Future<Database?> get instance async {
    if (kIsWeb) return null;
    if (_db != null) return _db!;

    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dir = await getApplicationSupportDirectory();
    final dbPath = p.join(dir.path, 'count_marble_vault.db');

    _db = await openDatabase(
      dbPath,
      version: 2,
      onCreate: (db, version) async => _createSchema(db),
      onUpgrade: (db, oldV, newV) async => _createSchema(db),
    );
    return _db;
  }

  static Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        local_uuid TEXT UNIQUE NOT NULL,
        entity_type TEXT NOT NULL,
        operation TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        retry_count INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_items (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        category_key TEXT NOT NULL,
        unit_type TEXT NOT NULL,
        cost_price REAL NOT NULL DEFAULT 0,
        sell_price REAL NOT NULL DEFAULT 0,
        notes TEXT,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_suppliers (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        scope TEXT NOT NULL DEFAULT 'local',
        currency TEXT NOT NULL DEFAULT 'EGP',
        category_name TEXT NOT NULL DEFAULT 'بلوكات',
        phone TEXT,
        address TEXT,
        opening_balance REAL NOT NULL DEFAULT 0,
        current_balance REAL NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_customers (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        phone TEXT,
        address TEXT,
        opening_balance REAL NOT NULL DEFAULT 0,
        current_balance REAL NOT NULL DEFAULT 0,
        credit_limit REAL NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_invoices (
        local_uuid TEXT PRIMARY KEY,
        local_temp_no TEXT NOT NULL,
        official_no INTEGER,
        customer_id TEXT,
        customer_name TEXT NOT NULL,
        supplier_id TEXT,
        supplier_name TEXT,
        category_key TEXT NOT NULL DEFAULT 'blocks',
        total_amount REAL NOT NULL,
        total_cost REAL NOT NULL,
        net_profit REAL NOT NULL,
        paid_amount REAL NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        payload_json TEXT NOT NULL,
        issued_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_account_ledger (
        id TEXT PRIMARY KEY,
        party_type TEXT NOT NULL,
        party_id TEXT NOT NULL,
        party_name TEXT NOT NULL,
        entry_type TEXT NOT NULL,
        currency TEXT NOT NULL DEFAULT 'EGP',
        exchange_rate REAL NOT NULL DEFAULT 1,
        debit REAL NOT NULL DEFAULT 0,
        credit REAL NOT NULL DEFAULT 0,
        description TEXT,
        entry_date TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_delivery_custody (
        id TEXT PRIMARY KEY,
        tracking_type TEXT NOT NULL,
        party_name TEXT NOT NULL,
        delivered_qty REAL NOT NULL DEFAULT 0,
        unit_label TEXT NOT NULL DEFAULT 'م²',
        cash_amount REAL NOT NULL DEFAULT 0,
        handed_over_by TEXT NOT NULL,
        received_by TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'completed',
        notes TEXT,
        logged_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_expenses (
        id TEXT PRIMARY KEY,
        category_name TEXT NOT NULL,
        amount REAL NOT NULL,
        notes TEXT,
        spent_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_employees_hr (
        id TEXT PRIMARY KEY,
        full_name TEXT NOT NULL,
        job_title TEXT NOT NULL,
        phone TEXT,
        base_salary REAL NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_payroll_records (
        id TEXT PRIMARY KEY,
        employee_id TEXT NOT NULL,
        employee_name TEXT NOT NULL,
        period_month TEXT NOT NULL,
        base_salary REAL NOT NULL,
        advances REAL NOT NULL DEFAULT 0,
        deductions REAL NOT NULL DEFAULT 0,
        bonuses REAL NOT NULL DEFAULT 0,
        net_paid REAL NOT NULL,
        paid_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_tenant_devices (
        id TEXT PRIMARY KEY,
        device_serial TEXT UNIQUE NOT NULL,
        platform TEXT NOT NULL,
        employee_name TEXT NOT NULL,
        role TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1,
        permissions_json TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_audit_logs (
        id TEXT PRIMARY KEY,
        actor_name TEXT NOT NULL,
        action TEXT NOT NULL,
        entity_type TEXT NOT NULL,
        summary TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
  }

  static Future<String?> getDatabaseFilePath() async {
    if (kIsWeb) return null;
    final dir = await getApplicationSupportDirectory();
    return p.join(dir.path, 'count_marble_vault.db');
  }
}
