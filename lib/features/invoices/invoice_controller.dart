import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/math/marble_calculator.dart';
import '../../core/repositories/erp_repository.dart';
import '../../core/sync/smart_sync_engine.dart';

class InvoiceDraftState {
  final MarbleCategory selectedCategory;
  final double usdRate;
  final double weightTons;
  final double tonPriceUsd;
  final double transportEgp;
  final double sellPriceM2;
  final double otherExpensesEgp;
  final String customerName;
  final String customerPhone;
  final String supplierName; // Internal only — NEVER shown on printed invoice
  final double paidAmount;

  const InvoiceDraftState({
    this.selectedCategory = MarbleCategory.blocks,
    this.usdRate = 50.0,
    this.weightTons = 0,
    this.tonPriceUsd = 0,
    this.transportEgp = 0,
    this.sellPriceM2 = 0,
    this.otherExpensesEgp = 0,
    this.customerName = '',
    this.customerPhone = '',
    this.supplierName = '',
    this.paidAmount = 0,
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

  InvoiceDraftState copyWith({
    MarbleCategory? selectedCategory,
    double? usdRate,
    double? weightTons,
    double? tonPriceUsd,
    double? transportEgp,
    double? sellPriceM2,
    double? otherExpensesEgp,
    String? customerName,
    String? customerPhone,
    String? supplierName,
    double? paidAmount,
  }) =>
      InvoiceDraftState(
        selectedCategory: selectedCategory ?? this.selectedCategory,
        usdRate: usdRate ?? this.usdRate,
        weightTons: weightTons ?? this.weightTons,
        tonPriceUsd: tonPriceUsd ?? this.tonPriceUsd,
        transportEgp: transportEgp ?? this.transportEgp,
        sellPriceM2: sellPriceM2 ?? this.sellPriceM2,
        otherExpensesEgp: otherExpensesEgp ?? this.otherExpensesEgp,
        customerName: customerName ?? this.customerName,
        customerPhone: customerPhone ?? this.customerPhone,
        supplierName: supplierName ?? this.supplierName,
        paidAmount: paidAmount ?? this.paidAmount,
      );
}

class InvoiceController extends StateNotifier<InvoiceDraftState> {
  final Ref ref;
  InvoiceController(this.ref) : super(const InvoiceDraftState()) {
    refreshLiveUsdRate();
  }

  Future<void> refreshLiveUsdRate() async {
    final live = await MarbleCalculator.fetchLiveUsdToEgp();
    if (live != null) state = state.copyWith(usdRate: live);
  }

  void update(InvoiceDraftState next) => state = next;

  Future<String> saveInvoiceOfflineFirst() async {
    final localUuid = const Uuid().v4();
    final tempNo = 'OFF-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    final r = state.blocksResult;
    final payload = {
      'p_local_uuid': localUuid,
      'p_local_temp_no': tempNo,
      'p_invoice_type': 'sale',
      'p_usd_rate': state.usdRate,
      'p_subtotal': r.netSalesEgp,
      'p_discount': 0,
      'p_total_amount': r.netSalesEgp,
      'p_total_cost': r.totalCostEgp,
      'p_net_profit': r.netProfitEgp,
      'p_paid_amount': state.paidAmount,
      'p_notes': 'المورد الداخلي: ${state.supplierName}',
      'p_lines': [
        {
          'category_key': state.selectedCategory.key,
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
        }
      ],
    };

    await ref.read(erpRepositoryProvider.notifier).recordLocalInvoice({
      'local_uuid': localUuid,
      'local_temp_no': tempNo,
      'customer_name': state.customerName.isEmpty ? 'عميل نقدي' : state.customerName,
      'supplier_name': state.supplierName,
      'category_key': state.selectedCategory.key,
      'total_amount': r.netSalesEgp,
      'total_cost': r.totalCostEgp,
      'net_profit': r.netProfitEgp,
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
