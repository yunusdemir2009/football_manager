import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_manager/core/career.dart';

List<Club> _clubs() {
  final out = <Club>[];
  var id = 1;
  // Guclu lig (strength 10) ve zayif lig (strength 3); her birinde 10 takim, butce artan
  for (final (lid, st) in [(1, 10), (2, 3)]) {
    for (var i = 0; i < 10; i++) {
      out.add(Club(id++, 'K$id', lid, 'Ülke$lid', 'Lig$lid', st, 10000000 + i * 5000000));
    }
  }
  return out;
}

void main() {
  test('hedef sira: beklenen siradan biraz iyi, en kotu takimlarda kume dusmeme', () {
    expect(targetPosition(1, 20), 1);
    expect(targetPosition(4, 20), 4); // ceil(3.4) = 4
    expect(targetPosition(10, 20), 9); // ceil(8.5) = 9
    expect(targetPosition(20, 20), 17); // en fazla n-3
    expect(targetLabel(1, 20), 'Şampiyonluk');
    expect(targetLabel(17, 20), 'Küme düşmemek');
  });

  test('beklenen sira guce gore', () {
    final st = {1: 70.0, 2: 60.0, 3: 65.0};
    expect(expectedRank(st, 1), 1);
    expect(expectedRank(st, 3), 2);
    expect(expectedRank(st, 2), 3);
  });

  test('puan hedefi sira ile azalir', () {
    expect(ppgForPosition(1, 20), closeTo(2.3, 1e-9));
    expect(ppgForPosition(20, 20), closeTo(0.8, 1e-9));
    expect(targetPoints(1, 20, 38) > targetPoints(10, 20, 38), true);
  });

  test('memnuniyet: hedefteki takim artar, geride olan azalir', () {
    final good = satisfactionDelta(result: 1, pos: 2, target: 3, played: 20, totalGames: 38);
    final bad = satisfactionDelta(result: -1, pos: 10, target: 3, played: 20, totalGames: 38);
    expect(good > 0, true);
    expect(bad < 0, true);
    // sezon basinda sira etkisi kademeli
    final early = satisfactionDelta(result: 0, pos: 15, target: 3, played: 2, totalGames: 38);
    final late = satisfactionDelta(result: 0, pos: 15, target: 3, played: 20, totalGames: 38);
    expect(early > late, true);
  });

  test('gorevden alinma: erken sezonda yok, dusuk memnuniyette var', () {
    expect(shouldSack(satisfaction: 5, played: 3, totalGames: 38), false);
    expect(shouldSack(satisfaction: 5, played: 12, totalGames: 38), true);
    expect(shouldSack(satisfaction: 40, played: 30, totalGames: 38), false);
    expect(sackedAtSeasonEnd(10), true);
    expect(sackedAtSeasonEnd(50), false);
  });

  test('sezon sonu: hedef tutunca artis, kacirinca dusus', () {
    expect(seasonEndDelta(pos: 3, target: 3, budget: 100, startBudget: 100) > 0, true);
    expect(seasonEndDelta(pos: 9, target: 3, budget: 100, startBudget: 100) < 0, true);
    expect(seasonEndDelta(pos: 3, target: 3, budget: 50, startBudget: 100),
        lessThan(seasonEndDelta(pos: 3, target: 3, budget: 100, startBudget: 100)));
  });

  test('itibar: sampiyonluk en cok artirir, hedefi kacirmak dusurur, 0-100 arasi', () {
    expect(reputationAfterSeason(50, 1, 3), 58);
    expect(reputationAfterSeason(50, 3, 3), 54);
    expect(reputationAfterSeason(50, 9, 3), lessThan(50));
    expect(reputationAfterSeason(99, 1, 1), 100);
    expect(reputationAfterSeason(1, 20, 1), greaterThanOrEqualTo(0));
  });

  test('hedef ilerlemesi', () {
    final o = buildObjectives(
        pos: 2, target: 3, teamCount: 20, points: 50, played: 20, totalGames: 38, budget: 90, startBudget: 100);
    expect(o.length, 3);
    expect(o[0].done, true);
    expect(o[0].progress, 1.0);
    expect(o[2].done, true); // 90 >= 80
    final bad = buildObjectives(
        pos: 12, target: 3, teamCount: 20, points: 15, played: 20, totalGames: 38, budget: 50, startBudget: 100);
    expect(bad[0].done, false);
    expect(bad[0].progress, lessThan(1.0));
    expect(bad[2].done, false);
    for (final x in [...o, ...bad]) {
      expect(x.progress >= 0 && x.progress <= 1, true);
    }
  });

  test('kulup itibari: guclu lig ve yuksek butce daha yuksek', () {
    final clubs = _clubs();
    final pr = clubPrestige(clubs);
    expect(pr.length, clubs.length);
    // guclu ligin en zayifi (ilk) 70, zayif ligin en zengini 3*7+30 = 51
    expect(pr[clubs[0].id]!, closeTo(70, 1e-9));
    expect(pr[clubs[19].id]!, closeTo(51, 1e-9));
    expect(pr[clubs[9].id]!, closeTo(100, 1e-9));
  });

  test('teklifler: gorevden alinirsa daha kucuk, basariliysa daha buyuk kulupler', () {
    final clubs = _clubs();
    final pr = clubPrestige(clubs);
    final mid = clubs[14]; // zayif ligin ortasi
    final sacked = generateOffers(
        clubs: clubs, prestige: pr, currentId: mid.id, rep: 40, sacked: true, rng: Random(1));
    expect(sacked.isNotEmpty, true);
    expect(sacked.length <= 3, true);
    for (final o in sacked) {
      expect(o.club.id != mid.id, true);
      expect(o.prestige < pr[mid.id]!, true);
    }
    final up = generateOffers(
        clubs: clubs, prestige: pr, currentId: mid.id, rep: 70, sacked: false, rng: Random(2));
    expect(up.isNotEmpty, true);
    for (final o in up) {
      expect(o.prestige >= pr[mid.id]! + 3, true);
      expect(o.prestige <= 76, true);
    }
    // itibar dusukse ust duzey teklif gelmez
    final none = generateOffers(
        clubs: clubs, prestige: pr, currentId: mid.id, rep: 30, sacked: false, rng: Random(3));
    expect(none.isEmpty, true);
  });

  test('en zayif kulup bile gorevden alinirsa teklif alir (yedek havuz)', () {
    final clubs = _clubs();
    final pr = clubPrestige(clubs);
    final weakest = clubs[10]; // zayif ligin en dusugu
    final o = generateOffers(
        clubs: clubs, prestige: pr, currentId: weakest.id, rep: 10, sacked: true, rng: Random(4));
    expect(o.isNotEmpty, true);
  });
}
