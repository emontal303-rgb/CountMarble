import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/math/marble_calculator.dart';
import '../../core/repositories/erp_repository.dart';
import '../../core/sync/smart_sync_engine.dart';

class InvoiceItemLine {
  final String id;
  final double quantity;
  final String itemName;
  final double lengthCm;
  final double widthCm;
  final double areaM2;
  final String thickness;
  final String notes;
  final double lineTotal;

  const InvoiceItemLine({
    required this.id,
    this.quantity = 1,
    this.itemName = '',
    this.lengthCm = 0,
    this.widthCm = 0,
    this.areaM2 = 0,
    this.thickness = '',
    this.notes = '',
    this.lineTotal = 0,
  });

  InvoiceItemLine copyWith({
    double? quantity,
    String? itemName,
    double? lengthCm,
    double? widthCm,
    double? areaM2,
    String? thickness,
    String? notes,
    double? lineTotal,
  }) =>
      InvoiceItemLine(
        id: id,
        quantity: quantity ?? this.quantity,
        itemName: itemName ?? this.itemName,
        lengthCm: lengthCm ?? this.lengthCm,
        widthCm: widthCm ?? this.widthCm,
        areaM2: areaM2 ?? this.areaM2,
        thickness: thickness ?? this.thickness,
        notes: notes ?? this.notes,
        lineTotal: lineTotal ?? this.lineTotal,
      );
}

class InvoiceDraftState {
  final MarbleCategory selectedCategory;
  final double usdRate;
  final bool isFetchingUsdRate;
  final bool isLiveUsdRate;
  final double weightTons;
  final double tonPriceUsd;
  final double transportEgp;
  final double sellPriceM2;
  final double otherExpensesEgp;
  final String customerName;
  final String customerPhone;
  final String supplierName; // Internal only — NEVER shown on printed invoice
  final double paidAmount;
  final List<InvoiceItemLine> lines;

  const InvoiceDraftState({
    this.selectedCategory = MarbleCategory.blocks,
    this.usdRate = 50.0,
    this.isFetchingUsdRate = false,
    this.isLiveUsdRate = false,
    this.weightTons = 0,
    this.tonPriceUsd = 0,
    this.transportEgp = 0,
    this.sellPriceM2 = 0,
    this.otherExpensesEgp = 0,
    this.customerName = '',
    this.customerPhone = '',
    this.supplierName = '',
    this.paidAmount = 0,
    this.lines = const [],
  });

  BlocksCalcResult get blocksResult => MarbleCalculator.calculateBlocks(
        BlocksCalcInput(
          weightTons: weightTons,
          tonPriceUsd: tonPriceUsd,
          usdToEgpRate: usdRate,
          transportClearanceEgp: transportEgp,
          sellPricePerM2Egp: sellPriceM2,
          otherExpensesEgp: otherExpensesEgp,
        ),
      );

  double get linesTotalAmount =>
      lines.fold(0.0, (sum, l) => sum + l.lineTotal);

  double get linesTotalArea =>
      lines.fold(0.0, (sum, l) => sum + l.areaM2);

  double get effectiveTotalAmount =>
      linesTotalAmount > 0 ? linesTotalAmount : blocksResult.netSalesEgp;

  double get remainingAmount => effectiveTotalAmount - paidAmount;

  InvoiceDraftState copyWith({
    MarbleCategory? selectedCategory,
    double? usdRate,
    bool? isFetchingUsdRate,
    bool? isLiveUsdRate,
    double? weightTons,
    double? tonPriceUsd,
    double? transportEgp,
    double? sellPriceM2,
    double? otherExpensesEgp,
    String? customerName,
    String? customerPhone,
    String? supplierName,
    double? paidAmount,
    List<InvoiceItemLine>? lines,
  }) =>
      InvoiceDraftState(
        selectedCategory: selectedCategory ?? this.selectedCategory,
        usdRate: usdRate ?? this.usdRate,
        isFetchingUsdRate: isFetchingUsdRate ?? this.isFetchingUsdRate,
        isLiveUsdRate: isLiveUsdRate ?? this.isLiveUsdRate,
        weightTons: weightTons ?? this.weightTons,
        tonPriceUsd: tonPriceUsd ?? this.tonPriceUsd,
        transportEgp: transportEgp ?? this.transportEgp,
        sellPriceM2: sellPriceM2 ?? this.sellPriceM2,
        otherExpensesEgp: otherExpensesEgp ?? this.otherExpensesEgp,
        customerName: customerName ?? this.customerName,
        customerPhone: customerPhone ?? this.customerPhone,
        supplierName: supplierName ?? this.supplierName,
        paidAmount: paidAmount ?? this.paidAmount,
        lines: lines ?? this.lines,
      );
}

class InvoiceController extends StateNotifier<InvoiceDraftState> {
  final Ref ref;
  InvoiceController(this.ref)
      : super(
          InvoiceDraftState(
            lines: [InvoiceItemLine(id: const Uuid().v4())],
          ),
        ) {
    refreshLiveUsdRate();
  }

  Future<void> refreshLiveUsdRate() async {
    state = state.copyWith(isFetchingUsdRate: true);
    final live = await MarbleCalculator.fetchLiveUsdToEgp();
    if (live != null) {
      state = state.copyWith(
        usdRate: live,
        isFetchingUsdRate: false,
        isLiveUsdRate: true,
      );
    } else {
      state = state.copyWith(isFetchingUsdRate: false);
    }
  }

  void update(InvoiceDraftState next) => state = next;

  void addLine() {
    state = state.copyWith(
      lines: [...state.lines, InvoiceItemLine(id: const Uuid().v4())],
    );
  }

  void updateLine(int index, InvoiceItemLine updated, {bool recalcArea = false}) {
    if (index < 0 || index >= state.lines.length) return;
    final nextLines = [...state.lines];
    if (recalcArea && updated.lengthCm > 0 && updated.widthCm > 0) {
      final computedArea = double.parse(
        ((updated.quantity * updated.lengthCm * updated.widthCm) / 10000.0)
            .toStringAsFixed(2),
      );
      nextLines[index] = updated.copyWith(areaM2: computedArea);
    } else {
      nextLines[index] = updated;
    }
    state = state.copyWith(lines: nextLines);
  }

  void removeLine(int index) {
    if (state.lines.length <= 1) {
      state = state.copyWith(lines: [InvoiceItemLine(id: const Uuid().v4())]);
      return;
    }
    final nextLines = [...state.lines]..removeAt(index);
    state = state.copyWith(lines: nextLines);
  }

  Future<String> saveInvoiceOfflineFirst() async {
    final localUuid = const Uuid().v4();
    final tempNo = 'OFF-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    final r = state.blocksResult;
    final total = state.effectiveTotalAmount;
    final payloadLines = state.lines
        .where((l) => l.itemName.trim().isNotEmpty || l.lineTotal > 0 || l.areaM2 > 0)
        .map((l) => {
              'category_key': state.selectedCategory.key,
              'quantity': l.quantity,
              'description': l.itemName.trim().isEmpty ? 'رخام ${state.selectedCategory.labelAr}' : l.itemName.trim(),
              'length_cm': l.lengthCm,
              'width_cm': l.widthCm,
              'calc_m2': l.areaM2,
              'thickness': l.thickness,
              'notes': l.notes,
              'net_sales_egp': l.lineTotal,
            })
        .toList();

    if (payloadLines.isEmpty) {
      payloadLines.add({
        'category_key': state.selectedCategory.key,
        'quantity': 1,
        'description': 'حساب ${state.selectedCategory.labelAr}',
        'weight_tons': state.weightTons,
        'ton_price_usd': state.tonPriceUsd,
        'transport_clearance_egp': state.transportEgp,
        'other_expenses_egp': state.otherExpensesEgp,
        'sell_price_per_m2': state.sellPriceM2,
        'calc_net_egypt_egp': r.netToEgyptEgp,
        'calc_m3': r.cubicMeters,
        'calc_m2': r.squareMeters,
        'total_cost_egp': r.totalCostEgp,
        'net_sales_egp': r.netSalesEgp,
        'net_profit_egp': r.netProfitEgp,
      });
    }

    final payload = {
      'p_local_uuid': localUuid,
      'p_local_temp_no': tempNo,
      'p_invoice_type': 'sale',
      'p_usd_rate': state.usdRate,
      'p_subtotal': total,
      'p_discount': 0,
      'p_total_amount': total,
      'p_total_cost': r.totalCostEgp,
      'p_net_profit': total - r.totalCostEgp,
      'p_paid_amount': state.paidAmount,
      'p_notes': 'المورد الداخلي: ${state.supplierName}',
      'p_lines': payloadLines,
    };

    await ref.read(erpRepositoryProvider.notifier).recordLocalInvoice({
      'local_uuid': localUuid,
      'local_temp_no': tempNo,
      'customer_name': state.customerName.isEmpty ? 'عميل نقدي' : state.customerName,
      'supplier_name': state.supplierName,
      'category_key': state.selectedCategory.key,
      'total_amount': total,
      'total_cost': r.totalCostEgp,
      'net_profit': total - r.totalCostEgp,
      'paid_amount': state.paidAmount,
      'sync_status': 'pending',
      'payload_json': jsonEncode(payload),
      'issued_at': DateTime.now().toIso8601String(),
    });

    await ref.read(syncEngineProvider.notifier).enqueue(
      localUuid: localUuid,
      entityType: 'invoice',
      operation: 'insert',
      payload: payload,
    );
    return tempNo;
  }
}

final invoiceControllerProvider =
    StateNotifierProvider<InvoiceController, InvoiceDraftState>((ref) => InvoiceController(ref));
