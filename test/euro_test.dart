import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_manager/core/career.dart';
import 'package:football_manager/core/euro.dart';

void main() {
  test('kalifikasyon: güçlü ligde daha çok kontenjan', () {
    expect(qualifyComp(1, 20, 9), EuroComp.cl);
    expect(qualifyComp(4, 20, 9), EuroComp.cl);
    expect(qualifyComp(5, 20, 9), EuroComp.el);
    expect(qualifyComp(7, 20, 9), EuroComp.ecl);
    expect(qualifyComp(8, 20, 9), EuroComp.none);
    expect(qualifyComp(2, 18, 5), EuroComp.cl);
    expect(qualifyComp(3, 18, 5), EuroComp.el);
    expect(qualifyComp(2, 16, 2), EuroComp.el);
    expect(qualifyComp(1, 6, 9), EuroComp.none);
  });

  test('tur haftaları artan ve sezon içinde', () {
    final w = [for (var r = 1; r <= 4; r++) euroWeek(r, 38)];
    expect(w, [8, 15, 23, 30]);
    expect(euroWeek(1, 2), greaterThanOrEqualTo(1));
  });

  test('ikramiye turla artar, final iki katı', () {
    expect(euroPrize(EuroComp.cl, 2), greaterThan(euroPrize(EuroComp.cl, 1)));
    expect(euroPrize(EuroComp.cl, 4), euroPrize(EuroComp.cl, 3) * 8 ~/ 3);
    expect(euroPrize(EuroComp.none, 1), 0);
  });

  test('maç: güçlü takım daha sık kazanır, beraberlikte penaltı', () {
    final rng = Random(7);
    var strongWins = 0, pens = 0;
    for (var i = 0; i < 2000; i++) {
      final r = playTie(rng, 56, 46);
      if (r.won) strongWins++;
      if (r.penalties) {
        pens++;
        expect(r.my, r.opp);
      }
    }
    expect(strongWins / 2000, greaterThan(0.75));
    expect(pens, greaterThan(0));
    var weakWins = 0;
    for (var i = 0; i < 2000; i++) {
      if (playTie(rng, 46, 56).won) weakWins++;
    }
    expect(weakWins / 2000, lessThan(0.3));
  });

  test('rakip seçimi: başka ligden ve havuz sınırlarında', () {
    final clubs = [
      for (var i = 0; i < 100; i++) Club(i, 'K$i', i % 5, 'Ü${i % 5}', 'L${i % 5}', 1 + i % 10, 1000 + i),
    ];
    final prestige = clubPrestige(clubs);
    final me = clubs.first;
    final rng = Random(3);
    for (var round = 1; round <= 4; round++) {
      for (var i = 0; i < 50; i++) {
        final o = pickEuroOpponent(rng, clubs, prestige, EuroComp.cl, round, me)!;
        expect(o.leagueId, isNot(me.leagueId));
      }
    }
    expect(pickEuroOpponent(rng, clubs, prestige, EuroComp.none, 1, me), null);
    expect(euroStrength(0), 30);
    expect(euroStrength(100), 60);
  });
}
