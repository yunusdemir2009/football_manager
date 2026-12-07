import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_manager/core/club.dart';
import 'package:football_manager/core/engine.dart';

void main() {
  test('menajer maasi itibarla artar, yenileme sansi istege gore azalir', () {
    expect(managerBaseWage(80), greaterThan(managerBaseWage(20)));
    expect(managerWageWithRaise(50, 25), greaterThan(managerBaseWage(50)));
    final a = managerRenewalChance(rep: 50, sat: 60, askPercent: 0);
    final b = managerRenewalChance(rep: 50, sat: 60, askPercent: 25);
    expect(a, greaterThan(b));
    expect(b, inInclusiveRange(0.05, 0.95));
  });

  test('sponsor teklifleri 3 tur ve gelirler mantikli', () {
    final o = sponsorOffers(Random(1), prestige: 60, stadiumLevel: 3);
    expect(o.length, 3);
    expect(o.map((e) => e.kind).toSet().length, 3);
    for (final s in o) {
      expect(s.years, inInclusiveRange(1, 3));
      expect(s.fixed, greaterThan(0));
    }
    final perf = o.firstWhere((e) => e.kind == SponsorKind.performance);
    expect(sponsorMatchBonus(perf, won: true, home: true), greaterThan(sponsorMatchBonus(perf, won: false, home: true)));
    expect(sponsorFixedWeekly(o.first, 38), (o.first.fixed / 38).round());
  });

  test('bilet fiyati gelir carpani ve memnuniyet', () {
    expect(ticketIncomeFactor(2), greaterThan(ticketIncomeFactor(0)));
    expect(ticketMood(0), greaterThan(ticketMood(2)));
  });

  test('gozlemci ve potansiyel yildizi', () {
    expect(potentialStars(30), 1);
    expect(potentialStars(95), 5);
    expect(scoutUpgradeCost(2), 4000000);
  });

  test('U19 simulasyonu gucluyu daha cok kazandirir', () {
    final r = Random(7);
    var strong = 0, weak = 0;
    for (var i = 0; i < 2000; i++) {
      final x = simulateU19(r, 70, 55);
      if (x.$1 > x.$2) strong++;
      if (x.$2 > x.$1) weak++;
    }
    expect(strong, greaterThan(weak * 2));
  });

  test('U19 kadrosu en genc 14 oyuncudur', () {
    final sq = [
      for (var i = 0; i < 20; i++)
        Player(id: i, name: 'P$i', age: 17 + i, teamId: 1, position: 'ST', grp: 'FWD',
            finishing: 50, passing: 50, tackling: 50, vision: 50, stamina: 50, ca: 50 + i, pa: 70, value: 1, wage: 1)
    ];
    final u = u19Squad(sq);
    expect(u.length, 14);
    expect(u.every((p) => p.age <= 30), isTrue);
    expect(u19Strength(sq), greaterThan(0));
  });
}
