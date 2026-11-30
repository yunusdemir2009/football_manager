import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_manager/core/engine.dart';
import 'package:football_manager/core/squad.dart';

Player _p(int id, String grp, int ca, {int age = 25, int pa = 70, int teamId = 1, int vision = 10}) => Player(
      id: id,
      name: 'Ad$id Soyad$id',
      age: age,
      teamId: teamId,
      position: grp == 'GK' ? 'GK' : 'M C',
      grp: grp,
      finishing: 10,
      passing: 10,
      tackling: 10,
      vision: vision,
      stamina: 10,
      ca: ca,
      pa: pa,
      value: valueOf(ca, age),
      wage: 100000,
    );

List<Player> _squad(int teamId, int baseId, {int ca = 50}) {
  final out = <Player>[];
  var id = baseId;
  const counts = {'GK': 3, 'DEF': 8, 'MID': 8, 'FWD': 6};
  counts.forEach((g, n) {
    for (var i = 0; i < n; i++) {
      out.add(_p(id++, g, ca + i, teamId: teamId));
    }
  });
  return out;
}

void main() {
  test('effCa: moral 70 nötr, yüksek moral artırır, düşük azaltır', () {
    final p = _p(1, 'MID', 50);
    expect(p.effCa, 50);
    p.morale = 100;
    expect(p.effCa, closeTo(51.5, 1e-9));
    p.morale = 0;
    expect(p.effCa, closeTo(46.5, 1e-9));
  });

  test('antrenman: genç gelişir, yaşlı düşer, potansiyele ulaşan gelişmez', () {
    final rng = Random(1);
    var up = 0, down = 0, capped = 0;
    for (var i = 0; i < 4000; i++) {
      up += weeklyGrowth(rng, age: 19, ca: 40, pa: 80, grp: 'MID', focus: Training.balanced, morale: 70);
      down += weeklyGrowth(rng, age: 34, ca: 60, pa: 60, grp: 'MID', focus: Training.balanced, morale: 70);
      capped += weeklyGrowth(rng, age: 19, ca: 80, pa: 80, grp: 'MID', focus: Training.youth, morale: 70);
    }
    expect(up > 0, true);
    expect(down < 0, true);
    expect(capped, 0);
  });

  test('antrenman odağı mevkiye göre hızı değiştirir', () {
    int total(Training f, String grp) {
      final rng = Random(7);
      var s = 0;
      for (var i = 0; i < 20000; i++) {
        s += weeklyGrowth(rng, age: 19, ca: 40, pa: 90, grp: grp, focus: f, morale: 70);
      }
      return s;
    }

    expect(total(Training.attack, 'FWD') > total(Training.defense, 'FWD'), true);
    expect(total(Training.defense, 'DEF') > total(Training.attack, 'DEF'), true);
    expect(total(Training.youth, 'MID') > total(Training.balanced, 'MID'), true);
  });

  test('moral: galibiyet artırır, mağlubiyet azaltır, kaptan mağlubiyeti hafifletir, 0-100', () {
    int m(int res, {bool started = true, bool star = false, bool cap = false, int morale = 70}) =>
        nextMorale(morale: morale, result: res, started: started, star: star, captainInXI: cap);
    expect(m(1) > 70, true);
    expect(m(-1) < 70, true);
    expect(m(-1, cap: true) > m(-1), true);
    expect(m(0, started: false, star: true) < m(0, started: false), true);
    expect(m(1, morale: 100) <= 100, true);
    expect(m(-1, morale: 0) >= 0, true);
    // uzun galibiyet serisinde 100'e yaklaşır ama taşmaz
    var x = 70;
    for (var i = 0; i < 100; i++) {
      x = nextMorale(morale: x, result: 1, started: true, star: false, captainInXI: true);
    }
    expect(x <= 100 && x > 90, true);
  });

  test('sözleşme: yenileme moral düşükse reddedilir, maaş artar', () {
    expect(renewalRefusal(30) != null, true);
    expect(renewalRefusal(70), null);
    expect(renewedWage(100000, 70) > 100000, true);
    expect(renewedWage(100000, 50) > renewedWage(100000, 90), true);
    expect(renewYears(35), 2);
    expect(renewYears(25), kRenewYears);
    for (var id = 0; id < 50; id++) {
      final c = defaultContract(id);
      expect(c >= 1 && c <= 4, true);
    }
  });

  test('AI takası: kadro boyutları ve mevki sayıları korunur, bütçe tutarlı', () {
    final rng = Random(3);
    final teams = [Team(1, 'A', 1, 80000000), Team(2, 'B', 1, 60000000), Team(3, 'C', 1, 50000000)];
    var squads = {1: _squad(1, 100, ca: 45), 2: _squad(2, 200, ca: 55), 3: _squad(3, 300, ca: 50)};
    var found = 0;
    for (var i = 0; i < 40; i++) {
      final t = planAiTrade(rng, teams, squads, 3); // 3 numarali takim kullanici: dokunulmaz
      if (t == null) continue;
      found++;
      expect(t.from != 3 && t.to != 3, true);
      expect(t.player.grp, t.swap.grp);
      expect(t.fee > 0, true);
      final buyer = teams.firstWhere((x) => x.id == t.to);
      expect(t.fee <= buyer.budget * 0.4, true);
      // uygula
      buyer.budget -= t.fee;
      teams.firstWhere((x) => x.id == t.from).budget += t.fee;
      t.player.teamId = t.to;
      t.swap.teamId = t.from;
      final all = [...squads[1]!, ...squads[2]!, ...squads[3]!];
      squads = {for (final tid in [1, 2, 3]) tid: all.where((p) => p.teamId == tid).toList()};
      expect(squads[1]!.length, 25);
      expect(squads[2]!.length, 25);
    }
    expect(found > 0, true);
  });

  test('teklif: oyuncu kullanıcıda, alıcı fiyatın iki katını ödeyebilir', () {
    final rng = Random(5);
    final teams = [Team(1, 'A', 1, 80000000), Team(2, 'B', 1, 60000000)];
    final mine = _squad(1, 100, ca: 60);
    var got = 0;
    for (var i = 0; i < 200; i++) {
      final b = maybeBid(rng, mine, teams, 1, chance: 0.5);
      if (b == null) continue;
      got++;
      expect(b.team.id, 2);
      expect(b.price >= b.player.value, true);
      expect(b.team.budget >= b.price * 2, true);
    }
    expect(got > 0, true);
    expect(maybeBid(rng, [], teams, 1), null);
  });

  test('gençlik: sayı, yaş, potansiyel ve eksik mevki önceliği', () {
    final rng = Random(11);
    final pool = [..._squad(1, 100), ..._squad(2, 200)];
    final squad = _squad(1, 100).where((p) => p.grp != 'GK').toList(); // kaleci yok
    final y = generateYouth(rng, pool, squad, 3);
    expect(y.length, 3);
    for (final n in y) {
      expect(n.age >= 16 && n.age <= 18, true);
      expect(n.pa >= n.ca + 10, true);
      expect(n.pa <= 85, true);
      expect(n.ca >= 22 && n.ca <= 38, true);
      expect(n.name.isNotEmpty, true);
      for (final a in [n.finishing, n.passing, n.tackling, n.vision, n.stamina]) {
        expect(a >= 1 && a <= 20, true);
      }
    }
    // kaleci eksigi agirlikli: cok sayida uretimde en az bir kaleci cikmali
    final many = generateYouth(Random(2), pool, squad, 30);
    expect(many.any((n) => n.grp == 'GK'), true);
    expect(generateYouth(rng, pool, squad, 0), isEmpty);
    expect(generateYouth(rng, [], squad, 3), isEmpty);
  });

  test('emeklilik ve kadro kırpma: mevki asgarileri korunur', () {
    final sq = _squad(1, 100);
    // yaslilar
    sq[0].age = 38; // GK
    sq[1].age = 37; // GK  (3 GK'dan 2'si emekli olursa asgari 2'nin altina duser -> biri kalmali)
    sq[2].age = 29;
    sq[5].age = 38; // DEF
    final out = releaseCandidates(sq, 999);
    expect(out.where((p) => p.grp == 'GK').length <= 1, true);
    expect(out.any((p) => p.id == sq[5].id), true);
    final left = sq.where((p) => !out.contains(p)).toList();
    for (final g in kMinGroup.keys) {
      expect(left.where((p) => p.grp == g).length >= kMinGroup[g]!, true);
    }
    // kirpma
    final big = [..._squad(1, 100), ..._squad(1, 500)];
    final trimmed = releaseCandidates(big, 27, retire: false);
    expect(big.length - trimmed.length, 27);
    final remain = big.where((p) => !trimmed.contains(p)).toList();
    for (final g in kMinGroup.keys) {
      expect(remain.where((p) => p.grp == g).length >= kMinGroup[g]!, true);
    }
  });

  test('kaptan adayı: yaşlı ve vizyonlu oyuncu daha yüksek puan', () {
    final young = _p(1, 'MID', 50, age: 20, vision: 8);
    final old = _p(2, 'MID', 50, age: 32, vision: 15);
    expect(leadershipScore(old) > leadershipScore(young), true);
  });

  test('tesis çarpanı gelişimi artırır, gençlik bonusu kaliteyi artırır', () {
    int total(double boost) {
      final rng = Random(9);
      var s = 0;
      for (var i = 0; i < 30000; i++) {
        s += weeklyGrowth(rng, age: 19, ca: 40, pa: 90, grp: 'MID', focus: Training.balanced, morale: 70, boost: boost);
      }
      return s;
    }

    expect(total(1.48) > total(1.0), true);
    final pool = _squad(1, 100);
    final plain = generateYouth(Random(4), pool, pool, 20);
    final boosted = generateYouth(Random(4), pool, pool, 20, bonus: 4);
    int avg(List<NewPlayer> l) => l.fold<int>(0, (a, n) => a + n.ca) ~/ l.length;
    expect(avg(boosted) > avg(plain), true);
    for (final n in boosted) {
      expect(n.pa <= 90, true);
    }
  });
}
