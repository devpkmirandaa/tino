import 'package:flutter_test/flutter_test.dart';
import 'package:tino/features/shopping/domain/bulk_price.dart';
import 'package:tino/features/shopping/domain/money.dart';

void main() {
  group('atacado no scanner', () {
    test('marca o atacado no mínimo e volta pro varejo abaixo', () {
      expect(priceModeFor(quantity: 6, bulkMin: 6), PriceMode.bulk);
      expect(priceModeFor(quantity: 7, bulkMin: 6), PriceMode.bulk);
      expect(priceModeFor(quantity: 5, bulkMin: 6), PriceMode.retail);
    });

    test('sem mínimo lido fica no varejo', () {
      expect(priceModeFor(quantity: 10, bulkMin: null), PriceMode.retail);
    });

    test('o toque da pessoa vence a regra', () {
      expect(
        priceModeFor(quantity: 6, bulkMin: 6, manual: PriceMode.retail),
        PriceMode.retail,
      );
      expect(
        priceModeFor(quantity: 1, bulkMin: null, manual: PriceMode.bulk),
        PriceMode.bulk,
      );
    });

    test('economia: diferença vezes a quantidade', () {
      expect(
        bulkSavings(const Money(479), const Money(429), 6),
        const Money(300),
      );
      expect(bulkSavings(const Money(429), const Money(479), 6), isNull);
      expect(bulkSavings(const Money(429), const Money(429), 6), isNull);
    });
  });
}
