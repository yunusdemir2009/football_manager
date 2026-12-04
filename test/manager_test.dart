import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_manager/core/manager.dart';

void main() {
  test('pazarlık: tam fiyat kabul, çok düşük teklif ret', () {
    final rng = Random(1);
    expect(bargain(rng, 100, 100).kind, BargainKind.accepted);
    expect(bargain(rng, 120, 100).kind, BargainKind.accepted);
    for (var i = 0; i < 100; i++) {
      expect(bargain(rng, 70, 100).kind, BargainKind.refused);
    }
  });

  test('pazarlık: %90 teklif çoğunlukla kabul/karşı teklif, karşı teklif aralıkta', () {
    final rng = Random(2);
    var acc = 0, counter = 0, ref = 0;
    for (var i = 0; i < 4000; i++) {
      final r = bargain(rng, 90, 100);
      switch (r.kind) {
        case BargainKind.accepted:
          acc++;
          expect(r.price, 90);
        case BargainKind.counter:
          counter++;
          expect(r.price, inInclusiveRange(90, 100));
        case BargainKind.refused:
          ref++;
      }
    }
    expect(acc / 4000, closeTo(0.48, 0.05));
    expect(counter, greaterThan(0));
    expect(ref, greaterThan(0));
  });

  test('basın toplantısı sonuçları', () {
    final rng = Random(3);
    expect(pressOutcome(rng, PressChoice.praise, 'W').morale, 3);
    expect(pressOutcome(rng, PressChoice.humble, null).satisfaction, 0.5);
    expect(pressOutcome(rng, PressChoice.confront, 'W').morale, lessThan(0));
    var up = 0, down = 0;
    for (var i = 0; i < 500; i++) {
      final o = pressOutcome(rng, PressChoice.confront, 'L');
      o.morale > 0 ? up++ : down++;
    }
    expect(up, greaterThan(down));
    expect(down, greaterThan(0));
  });

  test('antrenör ve doktor etkileri', () {
    expect(coachBoost(1), 1.0);
    expect(coachBoost(5), closeTo(1.32, 1e-9));
    expect(doctorReduce(10, 1), 10);
    expect(doctorReduce(10, 5), 6);
    expect(doctorReduce(1, 5), 1);
    expect(doctorReduce(2, 5), greaterThanOrEqualTo(1));
    expect(staffUpgradeCost(3), 6000000);
  });
}
