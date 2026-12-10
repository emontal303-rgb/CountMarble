import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';
import '../database/local_db.dart';
import '../security/rbac_service.dart';
import '../sync/smart_sync_engine.dart';

class ErpDataState {
  final String companyName;
  final String invoiceHeader;
  final String invoiceFooter;
  final int invoiceTemplateId;
  final List<Map<String, dynamic>> items;
  final List<String> supplierCategories;
  final List<Map<String, dynamic>> suppliers;
  final List<Map<String, dynamic>> customers;
  final List<Map<String, dynamic>> invoices;
  final List<Map<String, dynamic>> ledger;
  final List<Map<String, dynamic>> deliveries;
  final List<String> expenseCategories;
  final List<Map<String, dynamic>> expenses;
  final List<Map<String, dynamic>> employeesHr;
  final List<Map<String, dynamic>> payrollRecords;
  final List<Map<String, dynamic>> linkedDevices;
  final List<Map<String, dynamic>> auditLogs;

  const ErpDataState({
    this.companyName = 'CountMarble للرخام والجرانيت',
    this.invoiceHeader = 'توريد وتصنيع كافة أنواع الرخام والجرانيت المصري والمستورد',
    this.invoiceFooter = 'شكراً لتعاملكم معنا — البضاعة المباعة تسلّم بموجب إذن تسليم رسمي',
    this.invoiceTemplateId = 1,
    this.items = const [],
    this.supplierCategories = const ['بلوكات', 'حاويات', 'طاولات', 'مون تصنيع'],
    this.suppliers = const [],
    this.customers = const [],
    this.invoices = const [],
    this.ledger = const [],
    this.deliveries = const [],
    this.expenseCategories = const ['كهرباء', 'مياه', 'غاز', 'إيجار', 'صيانة'],
    this.expenses = const [],
    this.employeesHr = const [],
    this.payrollRecords = const [],
    this.linkedDevices = const [],
    this.auditLogs = const [],
  });

  double get totalSales => invoices.fold(0.0, (s, e) => s + ((e['total_amount'] as num?)?.toDouble() ?? 0));
  double get totalProfit => invoices.fold(0.0, (s, e) => s + ((e['net_profit'] as num?)?.toDouble() ?? 0));
  double get totalCustomerDebt => customers.fold(0.0, (s, e) => s + ((e['current_balance'] as num?)?.toDouble() ?? 0));
  double get totalSupplierDueEgp => suppliers
      .where((e) => e['currency'] == 'EGP')
      .fold(0.0, (s, e) => s + ((e['current_balance'] as num?)?.toDouble() ?? 0));
  double get totalSupplierDueUsd => suppliers
      .where((e) => e['currency'] == 'USD')
      .fold(0.0, (s, e) => s + ((e['current_balance'] as num?)?.toDouble() ?? 0));
  double get totalExpenses => expenses.fold(0.0, (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0));
  double get totalPayroll => payrollRecords.fold(0.0, (s, e) => s + ((e['net_paid'] as num?)?.toDouble() ?? 0));

  ErpDataState copyWith({
    String? companyName,
    String? invoiceHeader,
    String? invoiceFooter,
    int? invoiceTemplateId,
    List<Map<String, dynamic>>? items,
    List<String>? supplierCategories,
    List<Map<String, dynamic>>? suppliers,
    List<Map<String, dynamic>>? customers,
    List<Map<String, dynamic>>? invoices,
    List<Map<String, dynamic>>? ledger,
    List<Map<String, dynamic>>? deliveries,
    List<String>? expenseCategories,
    List<Map<String, dynamic>>? expenses,
    List<Map<String, dynamic>>? employeesHr,
    List<Map<String, dynamic>>? payrollRecords,
    List<Map<String, dynamic>>? linkedDevices,
    List<Map<String, dynamic>>? auditLogs,
  }) =>
      ErpDataState(
        companyName: companyName ?? this.companyName,
        invoiceHeader: invoiceHeader ?? this.invoiceHeader,
        invoiceFooter: invoiceFooter ?? this.invoiceFooter,
        invoiceTemplateId: invoiceTemplateId ?? this.invoiceTemplateId,
        items: items ?? this.items,
        supplierCategories: supplierCategories ?? this.supplierCategories,
        suppliers: suppliers ?? this.suppliers,
        customers: customers ?? this.customers,
        invoices: invoices ?? this.invoices,
        ledger: ledger ?? this.ledger,
        deliveries: deliveries ?? this.deliveries,
        expenseCategories: expenseCategories ?? this.expenseCategories,
        expenses: expenses ?? this.expenses,
        employeesHr: employeesHr ?? this.employeesHr,
        payrollRecords: payrollRecords ?? this.payrollRecords,
        linkedDevices: linkedDevices ?? this.linkedDevices,
        auditLogs: auditLogs ?? this.auditLogs,
      );
}

class ErpRepository extends StateNotifier<ErpDataState> {
  final Ref ref;
  final _uuid = const Uuid();

  ErpRepository(this.ref) : super(const ErpDataState()) {
    loadAll();
  }

  Future<void> loadAll() async {
    final db = await LocalDb.instance;
    if (db == null) return;
    final items = await db.query('local_items', orderBy: 'updated_at DESC');
    final suppliers = await db.query('local_suppliers', orderBy: 'updated_at DESC');
    final customers = await db.query('local_customers', orderBy: 'updated_at DESC');
    final invoices = await db.query('local_invoices', orderBy: 'issued_at DESC');
    final ledger = await db.query('local_account_ledger', orderBy: 'entry_date DESC');
    final deliveries = await db.query('local_delivery_custody', orderBy: 'logged_at DESC');
    final expenses = await db.query('local_expenses', orderBy: 'spent_at DESC');
    final employees = await db.query('local_employees_hr', orderBy: 'full_name ASC');
    final payroll = await db.query('local_payroll_records', orderBy: 'paid_at DESC');
    final devices = await db.query('local_tenant_devices');
    final audits = await db.query('local_audit_logs', orderBy: 'created_at DESC', limit: 200);

    state = state.copyWith(
      items: items,
      suppliers: suppliers,
      customers: customers,
      invoices: invoices,
      ledger: ledger,
      deliveries: deliveries,
      expenses: expenses,
      employeesHr: employees,
      payrollRecords: payroll,
      linkedDevices: devices,
      auditLogs: audits,
    );
  }

  Future<void> _logAudit(String action, String entityType, String summary) async {
    final rec = {
      'id': _uuid.v4(),
      'actor_name': 'المدير العام',
      'action': action,
      'entity_type': entityType,
      'summary': summary,
      'created_at': DateTime.now().toIso8601String(),
    };
    final db = await LocalDb.instance;
    if (db != null) await db.insert('local_audit_logs', rec);
    state = state.copyWith(auditLogs: [rec, ...state.auditLogs]);
  }

  void updateCompanySettings({String? name, String? header, String? footer, int? templateId}) {
    state = state.copyWith(
      companyName: name ?? state.companyName,
      invoiceHeader: header ?? state.invoiceHeader,
      invoiceFooter: footer ?? state.invoiceFooter,
      invoiceTemplateId: templateId ?? state.invoiceTemplateId,
    );
    _logAudit('UPDATE_SETTINGS', 'settings', 'تحديث إعدادات الشركة وقالب الفاتورة (${state.invoiceTemplateId})');
  }

  // ---- ITEMS (Menu) ----
  Future<void> saveItem({String? id, required String name, required String categoryKey, required String unitType, required double costPrice, required double sellPrice, String notes = ''}) async {
    final rec = {
      'id': id ?? _uuid.v4(),
      'name': name,
      'category_key': categoryKey,
      'unit_type': unitType,
      'cost_price': costPrice,
      'sell_price': sellPrice,
      'notes': notes,
      'updated_at': DateTime.now().toIso8601String(),
    };
    final db = await LocalDb.instance;
    if (db != null) await db.insert('local_items', rec, conflictAlgorithm: ConflictAlgorithm.replace);
    final updated = [rec, ...state.items.where((e) => e['id'] != rec['id'])];
    state = state.copyWith(items: updated);
    await ref.read(syncEngineProvider.notifier).enqueue(localUuid: rec['id'] as String, entityType: 'items', operation: 'upsert', payload: rec);
    await _logAudit('SAVE_ITEM', 'item', 'حفظ صنف: $name (بيع: $sellPrice)');
  }

  Future<void> deleteItem(String id) async {
    final db = await LocalDb.instance;
    if (db != null) await db.delete('local_items', where: 'id = ?', whereArgs: [id]);
    state = state.copyWith(items: state.items.where((e) => e['id'] != id).toList());
    await _logAudit('DELETE_ITEM', 'item', 'حذف صنف ($id)');
  }

  // ---- CUSTOMERS & CURRENT ACCOUNT ----
  Future<void> saveCustomer({String? id, required String name, String phone = '', String address = '', double openingBalance = 0}) async {
    final cid = id ?? _uuid.v4();
    final existing = state.customers.where((e) => e['id'] == cid).firstOrNull;
    final currentBal = existing != null ? (existing['current_balance'] as num).toDouble() : openingBalance;
    final rec = {
      'id': cid,
      'name': name,
      'phone': phone,
      'address': address,
      'opening_balance': openingBalance,
      'current_balance': currentBal,
      'credit_limit': 0.0,
      'updated_at': DateTime.now().toIso8601String(),
    };
    final db = await LocalDb.instance;
    if (db != null) await db.insert('local_customers', rec, conflictAlgorithm: ConflictAlgorithm.replace);
    state = state.copyWith(customers: [rec, ...state.customers.where((e) => e['id'] != cid)]);
    await ref.read(syncEngineProvider.notifier).enqueue(localUuid: cid, entityType: 'customers', operation: 'upsert', payload: rec);
    await _logAudit('SAVE_CUSTOMER', 'customer', 'حفظ عميل: $name');
  }

  // ---- SUPPLIERS (Local Egypt vs Foreign Import + Custom Categories) ----
  void addSupplierCategory(String cat) {
    final clean = cat.trim();
    if (clean.isEmpty || state.supplierCategories.contains(clean)) return;
    state = state.copyWith(supplierCategories: [...state.supplierCategories, clean]);
  }

  Future<void> saveSupplier({
    String? id,
    required String name,
    required String scope, // 'local' or 'foreign'
    required String categoryName,
    String phone = '',
    double openingBalance = 0,
  }) async {
    final sid = id ?? _uuid.v4();
    final currency = scope == 'foreign' ? 'USD' : 'EGP';
    final existing = state.suppliers.where((e) => e['id'] == sid).firstOrNull;
    final currentBal = existing != null ? (existing['current_balance'] as num).toDouble() : openingBalance;
    final rec = {
      'id': sid,
      'name': name,
      'scope': scope,
      'currency': currency,
      'category_name': categoryName,
      'phone': phone,
      'address': '',
      'opening_balance': openingBalance,
      'current_balance': currentBal,
      'updated_at': DateTime.now().toIso8601String(),
    };
    final db = await LocalDb.instance;
    if (db != null) await db.insert('local_suppliers', rec, conflictAlgorithm: ConflictAlgorithm.replace);
    state = state.copyWith(suppliers: [rec, ...state.suppliers.where((e) => e['id'] != sid)]);
    await ref.read(syncEngineProvider.notifier).enqueue(localUuid: sid, entityType: 'suppliers', operation: 'upsert', payload: rec);
    await _logAudit('SAVE_SUPPLIER', 'supplier', 'حفظ مورد ($scope - $categoryName): $name');
  }

  // ---- LEDGER PAYMENTS / RECEIPTS (Customers & Suppliers) ----
  Future<void> addLedgerEntry({
    required String partyType, // 'customer' | 'supplier'
    required String partyId,
    required String partyName,
    required String entryType, // 'invoice' | 'receipt' | 'payment'
    required String currency,
    double exchangeRate = 1.0,
    double debit = 0,
    double credit = 0,
    required String description,
  }) async {
    final lid = _uuid.v4();
    final rec = {
      'id': lid,
      'party_type': partyType,
      'party_id': partyId,
      'party_name': partyName,
      'entry_type': entryType,
      'currency': currency,
      'exchange_rate': exchangeRate,
      'debit': debit,
      'credit': credit,
      'description': description,
      'entry_date': DateTime.now().toIso8601String(),
    };
    final db = await LocalDb.instance;
    if (db != null) await db.insert('local_account_ledger', rec);

    // Update running balance atomically
    final delta = debit - credit;
    if (partyType == 'customer') {
      final updated = state.customers.map((c) {
        if (c['id'] == partyId) {
          final nextBal = ((c['current_balance'] as num).toDouble()) + delta;
          final copy = Map<String, dynamic>.from(c)..['current_balance'] = nextBal;
          if (db != null) db.update('local_customers', {'current_balance': nextBal}, where: 'id = ?', whereArgs: [partyId]);
          return copy;
        }
        return c;
      }).toList();
      state = state.copyWith(customers: updated, ledger: [rec, ...state.ledger]);
    } else {
      final updated = state.suppliers.map((s) {
        if (s['id'] == partyId) {
          final nextBal = ((s['current_balance'] as num).toDouble()) + delta;
          final copy = Map<String, dynamic>.from(s)..['current_balance'] = nextBal;
          if (db != null) db.update('local_suppliers', {'current_balance': nextBal}, where: 'id = ?', whereArgs: [partyId]);
          return copy;
        }
        return s;
      }).toList();
      state = state.copyWith(suppliers: updated, ledger: [rec, ...state.ledger]);
    }
    await ref.read(syncEngineProvider.notifier).enqueue(localUuid: lid, entityType: 'account_ledger', operation: 'insert', payload: rec);
    await _logAudit('LEDGER_ENTRY', partyType, '$description — مدين: $debit / دائن: $credit ($currency)');
  }

  // ---- RECORD SAVED INVOICE LOCALLY ----
  Future<void> recordLocalInvoice(Map<String, dynamic> invoiceRec) async {
    final db = await LocalDb.instance;
    if (db != null) await db.insert('local_invoices', invoiceRec, conflictAlgorithm: ConflictAlgorithm.replace);
    state = state.copyWith(invoices: [invoiceRec, ...state.invoices]);
    await _logAudit('CREATE_INVOICE', 'invoice', 'فاتورة ${invoiceRec['local_temp_no']} للعميل ${invoiceRec['customer_name']} بإجمالي ${invoiceRec['total_amount']}');
  }

  // ---- DELIVERY & CUSTODY TRACKING ----
  Future<void> addDeliveryLog({
    required String trackingType, // customer_delivery | supplier_receive | cash_custody
    required String partyName,
    double qty = 0,
    String unit = 'م²',
    double cashAmount = 0,
    required String handedOverBy,
    required String receivedBy,
    String status = 'completed',
    String notes = '',
  }) async {
    final id = _uuid.v4();
    final rec = {
      'id': id,
      'tracking_type': trackingType,
      'party_name': partyName,
      'delivered_qty': qty,
      'unit_label': unit,
      'cash_amount': cashAmount,
      'handed_over_by': handedOverBy,
      'received_by': receivedBy,
      'status': status,
      'notes': notes,
      'logged_at': DateTime.now().toIso8601String(),
    };
    final db = await LocalDb.instance;
    if (db != null) await db.insert('local_delivery_custody', rec);
    state = state.copyWith(deliveries: [rec, ...state.deliveries]);
    await ref.read(syncEngineProvider.notifier).enqueue(localUuid: id, entityType: 'delivery_custody_logs', operation: 'insert', payload: rec);
    await _logAudit('DELIVERY_LOG', 'delivery', 'توثيق تسليم/تسلّم ($trackingType) — $partyName');
  }

  // ---- GENERAL EXPENSES ----
  void addExpenseCategory(String cat) {
    final clean = cat.trim();
    if (clean.isEmpty || state.expenseCategories.contains(clean)) return;
    state = state.copyWith(expenseCategories: [...state.expenseCategories, clean]);
  }

  Future<void> addExpense({required String categoryName, required double amount, String notes = ''}) async {
    final id = _uuid.v4();
    final rec = {
      'id': id,
      'category_name': categoryName,
      'amount': amount,
      'notes': notes,
      'spent_at': DateTime.now().toIso8601String(),
    };
    final db = await LocalDb.instance;
    if (db != null) await db.insert('local_expenses', rec);
    state = state.copyWith(expenses: [rec, ...state.expenses]);
    await ref.read(syncEngineProvider.notifier).enqueue(localUuid: id, entityType: 'expenses', operation: 'insert', payload: rec);
    await _logAudit('ADD_EXPENSE', 'expense', 'مصروف ($categoryName): $amount ج.م');
  }

  // ---- SEPARATED HR & PAYROLL ----
  Future<void> saveEmployeeHr({required String fullName, required String jobTitle, String phone = '', required double baseSalary}) async {
    final id = _uuid.v4();
    final rec = {
      'id': id,
      'full_name': fullName,
      'job_title': jobTitle,
      'phone': phone,
      'base_salary': baseSalary,
      'is_active': 1,
    };
    final db = await LocalDb.instance;
    if (db != null) await db.insert('local_employees_hr', rec);
    state = state.copyWith(employeesHr: [...state.employeesHr, rec]);
    await ref.read(syncEngineProvider.notifier).enqueue(localUuid: id, entityType: 'employees_hr', operation: 'upsert', payload: rec);
    await _logAudit('ADD_EMPLOYEE_HR', 'hr', 'إضافة موظف: $fullName ($jobTitle)');
  }

  Future<void> recordPayroll({
    required String employeeId,
    required String employeeName,
    required String periodMonth,
    required double baseSalary,
    double advances = 0,
    double deductions = 0,
    double bonuses = 0,
  }) async {
    final id = _uuid.v4();
    final netPaid = (baseSalary + bonuses) - (advances + deductions);
    final rec = {
      'id': id,
      'employee_id': employeeId,
      'employee_name': employeeName,
      'period_month': periodMonth,
      'base_salary': baseSalary,
      'advances': advances,
      'deductions': deductions,
      'bonuses': bonuses,
      'net_paid': netPaid,
      'paid_at': DateTime.now().toIso8601String(),
    };
    final db = await LocalDb.instance;
    if (db != null) await db.insert('local_payroll_records', rec);
    state = state.copyWith(payrollRecords: [rec, ...state.payrollRecords]);
    await ref.read(syncEngineProvider.notifier).enqueue(localUuid: id, entityType: 'payroll_records', operation: 'insert', payload: rec);
    await _logAudit('PAY_SALARY', 'payroll', 'صرف راتب $employeeName لشهر $periodMonth — صافي: $netPaid ج.م');
  }

  // ---- LINKED DEVICES (UP TO 10) + GRANULAR RBAC PERMISSIONS ----
  Future<bool> saveLinkedDevice({
    String? id,
    required String deviceSerial,
    required String platform,
    required String employeeName,
    required String role,
    required Map<String, dynamic> permissionsMap,
  }) async {
    final isNew = id == null;
    if (isNew && state.linkedDevices.length >= 10) return false;
    final did = id ?? _uuid.v4();
    final rec = {
      'id': did,
      'device_serial': deviceSerial.trim().toUpperCase(),
      'platform': platform,
      'employee_name': employeeName.trim(),
      'role': role,
      'is_active': 1,
      'permissions_json': jsonEncode(permissionsMap),
    };
    final db = await LocalDb.instance;
    if (db != null) await db.insert('local_tenant_devices', rec, conflictAlgorithm: ConflictAlgorithm.replace);
    state = state.copyWith(linkedDevices: [rec, ...state.linkedDevices.where((e) => e['id'] != did)]);
    await ref.read(syncEngineProvider.notifier).enqueue(localUuid: did, entityType: 'tenant_devices', operation: 'upsert', payload: rec);
    await _logAudit('MANAGE_DEVICE', 'device', 'ربط/تعديل جهاز موظف: $employeeName ($deviceSerial)');
    return true;
  }

  Future<void> deleteLinkedDevice(String id) async {
    final db = await LocalDb.instance;
    if (db != null) await db.delete('local_tenant_devices', where: 'id = ?', whereArgs: [id]);
    state = state.copyWith(linkedDevices: state.linkedDevices.where((e) => e['id'] != id).toList());
    await _logAudit('DELETE_DEVICE', 'device', 'إلغاء ربط جهاز موظف ($id)');
  }
}

final erpRepositoryProvider = StateNotifierProvider<ErpRepository, ErpDataState>((ref) => ErpRepository(ref));
