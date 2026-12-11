import 'package:flutter_test/flutter_test.dart';

import 'package:count_marble/core/math/marble_calculator.dart';

void main() {
  test('MarbleCalculator.calculateBlocks computes expected totals', () {
    final result = MarbleCalculator.calculateBlocks(
      const BlocksCalcInput(
        weightTons: 30.0,
        tonPriceUsd: 200.0,
        usdToEgpRate: 50.0,
        transportClearanceEgp: 10000.0,
        sellPricePerM2Egp: 800.0,
        otherExpensesEgp: 5000.0,
      ),
    );

    expect(result.rawUsdTotal, 6000.0);
    expect(result.netToEgyptEgp, 300000.0);
    expect(result.cubicMeters, 10.0);
    expect(result.squareMeters, 480.0);
    expect(result.totalCostEgp, 315000.0);
    expect(result.netSalesEgp, 384000.0);
    expect(result.netProfitEgp, 69000.0);
  });
}
