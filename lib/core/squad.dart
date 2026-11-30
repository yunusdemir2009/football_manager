import 'dart:math';

import 'engine.dart';

/// Kadro gelisimi (Faz 3): antrenman, moral, sozlesme, AI transferleri, genclik ve emeklilik.
/// Saf Dart; veritabani ve arayuzden bagimsiz.

const int kBaseMorale = 70;
const int kRenewYears = 3;
const int kRetireAge = 36;
const Map<String, int> kIdealByGroup = {'GK': 3, 'DEF': 8, 'MID': 8, 'FWD': 6};
const Map<String, int> kMinGroup = {'GK': 2, 'DEF': 5, 'MID': 5, 'FWD': 3};

// ---------------- Antrenman ----------------
enum Training { balanced, attack, defense, youth }

extension TrainingX on Training {
  String get label => const ['Dengeli', 'Hücum', 'Savunma', 'Gençler'][index];
  String get desc => const [
        'Herkes eşit gelişir',
        'Forvet ve orta saha daha hızlı gelişir',
        'Defans ve kaleci daha hızlı gelişir',
        '21 yaş altı çok hızlı gelişir, diğerleri biraz yavaş',
      ][index];
}

/// Haftalik CA degisimi: +1, 0 ya da -1.
int weeklyGrowth(
  Random rng, {
  required int age,
  required int ca,
  required int pa,
  required String grp,
  required Training focus,
  required int morale,
  double boost = 1.0, // tesis seviyesi carpani
}) {
  // Dusus: yasli oyuncular yavas yavas kaybeder
  if (age >= 30) {
    final pDown = age >= 34 ? 0.08 : (age >= 32 ? 0.06 : 0.04);
    return rng.nextDouble() < pDown ? -1 : 0;
  }
  if (ca >= pa) return 0;
  var p = age <= 21 ? 0.06 : (age <= 25 ? 0.03 : 0.0);
  switch (focus) {
    case Training.balanced:
      break;
    case Training.attack:
      p *= (grp == 'FWD' || grp == 'MID') ? 1.4 : 0.7;
      break;
    case Training.defense:
      p *= (grp == 'DEF' || grp == 'GK') ? 1.4 : 0.7;
      break;
    case Training.youth:
      p *= age <= 21 ? 1.8 : 0.8;
      break;
  }
  p *= boost;
  if (morale >= 80) p *= 1.15;
  if (morale <= 40) p *= 0.8;
  return rng.nextDouble() < p ? 1 : 0;
}

// ---------------- Moral ----------------
/// Bir mac haftasi sonrasi oyuncunun morali. [result]: 1 galibiyet, 0 beraberlik, -1 maglubiyet.
/// [star]: ilk 14 icinde ama ilk 11'de olmayan (oynamayan yildiz).
int nextMorale({
  required int morale,
  required int result,
  required bool started,
  required bool star,
  required bool captainInXI,
}) {
  double d = 0;
  if (started) {
    d = result * 3.0;
    if (captainInXI) d += result > 0 ? 1.0 : (result < 0 ? 1.0 : 0.0); // kaptan: galibiyet +4, maglubiyet -2
  } else {
    d = result * 1.0;
    if (star) d -= 2.0;
  }
  var m = morale + d + (kBaseMorale - morale) * 0.08;
  return m.round().clamp(0, 100).toInt();
}

String moodEmoji(int morale) => morale >= 75 ? '😄' : (morale >= 55 ? '🙂' : (morale >= 40 ? '😐' : '😠'));

/// Kaptanlik adayi puani: tecrube (yas) ve vizyon.
double leadershipScore(Player p) => p.age * 1.5 + p.vision;

// ---------------- Sozlesme ----------------
int defaultContract(int id) => 1 + (id * 7) % 4; // 1..4 yil

/// Yenileme: moral dusukse oyuncu reddeder; aksi halde maas zammi moral dustukce artar.
String? renewalRefusal(int morale) => morale < 45 ? 'Oyuncu yeni sözleşme istemiyor (morali düşük)' : null;

int renewedWage(int wage, int morale) => (wage * (1.08 + (100 - morale) * 0.002)).round();

int signingFee(int wage) => (wage * 0.5).round();

int renewYears(int age) => age >= 33 ? 2 : kRenewYears;

// ---------------- AI transferleri ----------------
class AiTrade {
  final Player player; // satin alinan
  final Player swap; // takas edilen (alicinin en zayifi)
  final int from; // satan takim
  final int to; // alan takim
  final int fee; // alicinin odedigi net bedel
  const AiTrade(this.player, this.swap, this.from, this.to, this.fee);
}

int buyPriceOf(Player p) => (p.value * 1.1).round();
int sellPriceOf(Player p) => (p.value * 0.8).round();

/// AI kulupleri arasi tek bir takas planlar (kadro buyuklukleri ve mevki sayilari degismez). Uygun takas yoksa null.
AiTrade? planAiTrade(Random rng, List<Team> teams, Map<int, List<Player>> squads, int excludeTeam) {
  final ai = teams.where((t) => t.id != excludeTeam && t.budget > 0).toList();
  if (ai.length < 2) return null;
  // Alici: butceyle orantili secilir
  final total = ai.fold<double>(0, (a, t) => a + t.budget);
  for (var attempt = 0; attempt < 6; attempt++) {
    var r = rng.nextDouble() * total;
    Team buyer = ai.last;
    for (final t in ai) {
      r -= t.budget;
      if (r <= 0) {
        buyer = t;
        break;
      }
    }
    final grp = const ['GK', 'DEF', 'DEF', 'MID', 'MID', 'FWD', 'FWD'][rng.nextInt(7)];
    final mine = (squads[buyer.id] ?? []).where((p) => p.grp == grp).toList();
    if (mine.isEmpty) continue;
    final weakest = mine.reduce((a, b) => a.ca <= b.ca ? a : b);
    final seller = ai[rng.nextInt(ai.length)];
    if (seller.id == buyer.id) continue;
    final cands = (squads[seller.id] ?? [])
        .where((p) => p.grp == grp && p.ca >= weakest.ca + 4 && p.age <= 33)
        .toList()
      ..sort((a, b) => b.ca.compareTo(a.ca));
    for (final p in cands) {
      final fee = buyPriceOf(p) - sellPriceOf(weakest);
      if (fee > 0 && fee <= buyer.budget * 0.4) {
        return AiTrade(p, weakest, seller.id, buyer.id, fee);
      }
    }
  }
  return null;
}

class Bid {
  final Player player;
  final Team team;
  final int price;
  const Bid(this.player, this.team, this.price);
}

/// Kullanicinin oyuncusuna AI teklifi (olasilik [chance]). Teklif degerin %100-135'i; alici bunu odeyebilmeli.
Bid? maybeBid(Random rng, List<Player> mySquad, List<Team> teams, int myTeamId, {double chance = 0.12}) {
  if (mySquad.isEmpty || rng.nextDouble() >= chance) return null;
  final sorted = [...mySquad]..sort((a, b) => b.value.compareTo(a.value));
  final p = sorted[rng.nextInt(max(1, sorted.length ~/ 2))]; // degerli yarisindan
  final price = (p.value * (1.0 + rng.nextDouble() * 0.35)).round();
  final buyers = teams.where((t) => t.id != myTeamId && t.budget >= price * 2).toList();
  if (buyers.isEmpty) return null;
  return Bid(p, buyers[rng.nextInt(buyers.length)], price);
}

// ---------------- Genclik ve emeklilik ----------------
class NewPlayer {
  final String name;
  final int age;
  final String position;
  final String grp;
  final int finishing, passing, tackling, vision, stamina;
  final int ca, pa, value, wage;
  const NewPlayer(this.name, this.age, this.position, this.grp, this.finishing, this.passing, this.tackling,
      this.vision, this.stamina, this.ca, this.pa, this.value, this.wage);
}

/// Genclik oyuncusu uretir. Isim ve ozellik sablonlari mevcut oyuncu havuzundan gelir (veritabani odakli);
/// eksik mevkilere oncelik verilir.
List<NewPlayer> generateYouth(Random rng, List<Player> pool, List<Player> squad, int count, {int bonus = 0}) {
  if (pool.isEmpty || count <= 0) return [];
  final out = <NewPlayer>[];
  final counts = {for (final g in kIdealByGroup.keys) g: squad.where((p) => p.grp == g).length};
  for (var i = 0; i < count; i++) {
    // Eksik mevki agirlikli secim
    final weights = {for (final g in kIdealByGroup.keys) g: max(0, kIdealByGroup[g]! - counts[g]!) + 0.5};
    var r = rng.nextDouble() * weights.values.fold<double>(0, (a, b) => a + b);
    var grp = 'MID';
    for (final e in weights.entries) {
      r -= e.value;
      if (r <= 0) {
        grp = e.key;
        break;
      }
    }
    counts[grp] = counts[grp]! + 1;
    final templates = pool.where((p) => p.grp == grp).toList();
    final t = templates.isEmpty ? pool[rng.nextInt(pool.length)] : templates[rng.nextInt(templates.length)];
    final a = pool[rng.nextInt(pool.length)];
    final b = pool[rng.nextInt(pool.length)];
    final first = a.name.split(' ').first;
    final last = b.name.split(' ').last;
    final name = first == last ? a.name : '$first $last';
    final age = 16 + rng.nextInt(3);
    final ca = 22 + rng.nextInt(17) + bonus * 2; // 22-38 (+ tesis bonusu)
    final pa = max(ca + 10, 50 + rng.nextInt(36) + bonus * 2).clamp(1, 90).toInt(); // 50-85 (+ tesis bonusu)
    int attr(int v) => max(1, min(20, (v * (0.6 + rng.nextDouble() * 0.3)).round()));
    final value = valueOf(ca, age);
    out.add(NewPlayer(name, age, t.position, grp, attr(t.finishing), attr(t.passing), attr(t.tackling),
        attr(t.vision), attr(t.stamina), ca, pa, value, max(20000, (value * 0.12).round())));
  }
  return out;
}

/// Gelecek degeri puani: yuksek = tutulur. Yasli ve zayif oyuncular dusuk puan alir.
double keepScore(Player p) => p.ca + max(0, p.pa - p.ca) * 0.7 - (p.age >= 32 ? (p.age - 31) * 3.0 : 0.0);

/// Emekli olanlar (>= [kRetireAge]) ve kadro [maxSize]'i asiyorsa en dusuk puanlilar; mevki asgarilerine uyulur.
List<Player> releaseCandidates(List<Player> squad, int maxSize, {bool retire = true}) {
  final left = [...squad];
  final out = <Player>[];
  bool canRemove(Player p) => left.where((x) => x.grp == p.grp).length > (kMinGroup[p.grp] ?? 0);
  if (retire) {
    for (final p in [...left]..sort((a, b) => b.age.compareTo(a.age))) {
      if (p.age >= kRetireAge && canRemove(p)) {
        left.remove(p);
        out.add(p);
      }
    }
  }
  final byScore = [...left]..sort((a, b) => keepScore(a).compareTo(keepScore(b)));
  for (final p in byScore) {
    if (left.length <= maxSize) break;
    if (canRemove(p)) {
      left.remove(p);
      out.add(p);
    }
  }
  return out;
}
