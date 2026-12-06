import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_manager/core/engine.dart';
import 'package:football_manager/core/matchday.dart';

Player pl(int id, String grp, {int finishing = 10}) => Player(
      id: id,
      name: 'O$id',
      age: 25,
      teamId: 1,
      position: grp,
      grp: grp,
      finishing: finishing,
      passing: 10,
      tackling: 10,
      vision: 10,
      stamina: 10,
      ca: 50,
      pa: 55,
      value: 1000,
      wage: 100,
    );

void main() {
  test('hakem: aralıkta ve deterministik', () {
    for (var i = 0; i < 500; i++) {
      final r = refereeStrictness(i * 7 + 3);
      expect(r, inInclusiveRange(0.75, 1.35));
      expect(refereeStrictness(i * 7 + 3), r);
    }
    final all = [for (var i = 0; i < 500; i++) refereeStrictness(i)];
    expect(all.any((x) => x < 0.95), true);
    expect(all.any((x) => x >= 1.15), true);
    expect(refereeLabel(0.8), 'Hoşgörülü');
    expect(refereeLabel(1.0), 'Dengeli');
    expect(refereeLabel(1.3), 'Sert');
  });

  test('seyirci: sadece kullanıcının evinde ve seviyeyle artar', () {
    expect(crowdFactor(stadiumLevel: 5, userIsHome: false), 1.0);
    expect(crowdFactor(stadiumLevel: 1, userIsHome: true), 1.0);
    expect(crowdFactor(stadiumLevel: 5, userIsHome: true), closeTo(1.06, 1e-9));
  });

  test('penaltı: bitiricilik arttıkça olasılık artar, sınırlar', () {
    expect(penaltyConversion(20), greaterThan(penaltyConversion(5)));
    expect(penaltyConversion(1), greaterThanOrEqualTo(0.5));
    expect(penaltyConversion(20), lessThanOrEqualTo(0.9));
    final xi = [pl(1, 'GK', finishing: 19), pl(2, 'DEF', finishing: 6), pl(3, 'FWD', finishing: 15), pl(4, 'MID', finishing: 12)];
    expect(bestPenaltyTaker(xi)!.id, 3); // kaleci seçilmez
    expect(bestPenaltyTaker([pl(1, 'GK')]), null);
  });

  test('oyuncu notu: gol artırır, kart ve kırmızı düşürür, sınırlar', () {
    double r({int g = 0, int a = 0, int y = 0, bool red = false, int res = 0, bool cs = false, String grp = 'MID'}) =>
        matchRating(goals: g, assists: a, yellows: y, red: red, result: res, cleanSheet: cs, grp: grp);
    expect(r(g: 1), greaterThan(r()));
    expect(r(a: 1), greaterThan(r()));
    expect(r(res: 1), greaterThan(r(res: -1)));
    expect(r(y: 1), lessThan(r()));
    expect(r(red: true), lessThan(r(y: 1)));
    expect(r(cs: true, grp: 'DEF'), greaterThan(r(cs: true, grp: 'FWD')));
    expect(r(g: 5, a: 5, res: 1), 10.0);
    expect(r(red: true, y: 3, res: -1), greaterThanOrEqualTo(3.0));
  });

  test('maç raporu: golcü maçın adamı, notlar sıralı', () {
    final a = pl(1, 'FWD'), b = pl(2, 'DEF'), c = pl(3, 'FWD');
    final rep = buildMatchReport(
      rng: Random(1),
      participants: {1: a, 2: b, 3: c},
      isHome: {1: true, 2: true, 3: false},
      goals: {1: 2},
      assists: {},
      yellows: {2: 1},
      bans: {},
      hg: 2,
      ag: 0,
    );
    expect(rep.motm!.player.id, 1);
    expect(rep.ratings.length, 3);
    for (var i = 1; i < rep.ratings.length; i++) {
      expect(rep.ratings[i - 1].rating, greaterThanOrEqualTo(rep.ratings[i].rating));
    }
    final away = rep.ratings.firstWhere((x) => x.player.id == 3);
    expect(away.home, false);
    expect(away.rating, lessThan(rep.ratings.first.rating)); // yenilen taraf
  });
}
