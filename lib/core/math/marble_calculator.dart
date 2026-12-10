import 'dart:convert';
import 'package:http/http.dart' as http;

enum MarbleCategory {
  blocks('blocks', 'بلوكات'),
  basins('basins', 'حوض وش'),
  surfaces('surfaces', 'مسطحات'),
  kitchens('kitchens', 'مطابخ');

  final String key;
  final String labelAr;
  const MarbleCategory(this.key, this.labelAr);
}

class BlocksFormulaConfig {
  final double tonToM3Divisor;   // Default: 3.0 tons per m3
  final double m3ToM2Multiplier; // Default: 48.0 m2 per m3

  const BlocksFormulaConfig({
    this.tonToM3Divisor = 3.0,
    this.m3ToM2Multiplier = 48.0,
  });
}

class BlocksCalcInput {
  final double weightTons;
  final double tonPriceUsd;
  final double usdToEgpRate;
  final double transportClearanceEgp;
  final double sellPricePerM2Egp;
  final double otherExpensesEgp;

  const BlocksCalcInput({
    required this.weightTons,
    required this.tonPriceUsd,
    required this.usdToEgpRate,
    required this.transportClearanceEgp,
    required this.sellPricePerM2Egp,
    required this.otherExpensesEgp,
  });
}

class BlocksCalcResult {
  final double rawUsdTotal;
  final double netToEgyptEgp;
  final double cubicMeters;
  final double squareMeters;
  final double totalCostEgp;
  final double netSalesEgp;
  final double netProfitEgp;

  const BlocksCalcResult({
    required this.rawUsdTotal,
    required this.netToEgyptEgp,
    required this.cubicMeters,
    required this.squareMeters,
    required this.totalCostEgp,
    required this.netSalesEgp,
    required this.netProfitEgp,
  });
}

class MarbleCalculator {
  /// Exact Blocks Formula:
  /// 1) rawUsd = weightTons * tonPriceUsd
  /// 2) netToEgyptEgp = rawUsd * usdToEgpRate
  /// 3) cubicMeters (m3) = weightTons / 3
  /// 4) squareMeters (m2) = m3 * 48
  /// 5) netSalesEgp = m2 * sellPricePerM2Egp
  /// 6) totalCostEgp = netToEgyptEgp + transportClearanceEgp + otherExpensesEgp
  /// 7) netProfitEgp = netSalesEgp - totalCostEgp
  static BlocksCalcResult calculateBlocks(
    BlocksCalcInput input, {
    BlocksFormulaConfig config = const BlocksFormulaConfig(),
  }) {
    final rawUsd = input.weightTons * input.tonPriceUsd;
    final netEgypt = rawUsd * input.usdToEgpRate;
    final m3 = config.tonToM3Divisor > 0 ? (input.weightTons / config.tonToM3Divisor) : 0.0;
    final m2 = m3 * config.m3ToM2Multiplier;
    final totalCost = netEgypt + input.transportClearanceEgp + input.otherExpensesEgp;
    final netSales = m2 * input.sellPricePerM2Egp;
    final netProfit = netSales - totalCost;

    return BlocksCalcResult(
      rawUsdTotal: _round2(rawUsd),
      netToEgyptEgp: _round2(netEgypt),
      cubicMeters: _round3(m3),
      squareMeters: _round2(m2),
      totalCostEgp: _round2(totalCost),
      netSalesEgp: _round2(netSales),
      netProfitEgp: _round2(netProfit),
    );
  }

  /// Fetches live USD -> EGP exchange rate (falls back cleanly when offline)
  static Future<double?> fetchLiveUsdToEgp() async {
    try {
      final res = await http
          .get(Uri.parse('https://open.er-api.com/v6/latest/USD'))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final rates = json['rates'] as Map<String, dynamic>?;
        final egp = rates?['EGP'];
        if (egp is num) return _round2(egp.toDouble());
      }
    } catch (_) {}
    return null;
  }

  static double _round2(double v) => double.parse(v.toStringAsFixed(2));
  static double _round3(double v) => double.parse(v.toStringAsFixed(3));
}
