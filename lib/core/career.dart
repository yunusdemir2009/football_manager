import 'dart:math';

import 'engine.dart';

/// Kariyer mantigi (Faz 2): sezon hedefleri, yonetim memnuniyeti, itibar ve teklifler.
/// Saf Dart; veritabani ve arayuzden bagimsiz.

const double kStartSatisfaction = 60;
const double kSackBelow = 15; // sezon ici gorevden alinma esigi
const double kSackAtSeasonEnd = 20; // sezon sonu esigi

/// Lig siralamasi icin takim gucu: en iyi 14 oyuncunun ortalama CA'si.
double teamStrength(List<Player> squad) {
  if (squad.isEmpty) return 0;
  final cas = squad.map((p) => p.ca).toList()..sort((a, b) => b.compareTo(a));
  final top = cas.take(14).toList();
  return top.fold<int>(0, (a, b) => a + b) / top.length;
}

/// Gucune gore beklenen sira (1 = en guclu). [strengths]: takim id -> guc.
int expectedRank(Map<int, double> strengths, int teamId) {
  final mine = strengths[teamId] ?? 0;
  return 1 + strengths.entries.where((e) => e.key != teamId && e.value > mine).length;
}

/// Yonetimin hedefledigi bitis sirasi: beklenen sira biraz iyilestirilir; en kotu takimlar icin kume dusmeme.
int targetPosition(int expectedRank, int teamCount) {
  final worst = max(1, teamCount - 3);
  return (expectedRank * 0.85).ceil().clamp(1, worst).toInt();
}

String targetLabel(int target, int teamCount) {
  if (target == 1) return 'Şampiyonluk';
  if (target <= 4) return 'İlk $target';
  if (target >= teamCount - 3) return 'Küme düşmemek';
  return 'İlk $target';
}

/// Siradaki takimin mac basina beklenen puani (1. = 2,3 ... sonuncu = 0,8).
double ppgForPosition(int pos, int teamCount) {
  if (teamCount <= 1) return 2.3;
  return 2.3 - 1.5 * (pos - 1) / (teamCount - 1);
}

int targetPoints(int target, int teamCount, int games) => (ppgForPosition(target, teamCount) * games).round();

/// Bir mac haftasi sonrasi memnuniyet degisimi. [result]: 1 galibiyet, 0 beraberlik, -1 maglubiyet.
/// Sezonun basinda tablo oynak oldugu icin sira etkisi kademeli devreye girer.
double satisfactionDelta({
  required int result,
  required int pos,
  required int target,
  required int played,
  required int totalGames,
}) {
  final w = min(1.0, played / max(1.0, totalGames * 0.3));
  final gap = pos - target;
  final p = gap <= 0 ? 1.2 : -min(2.0, gap * 0.25);
  return result * 1.0 + p * w;
}

/// Sezon sonu degerlendirmesi: hedef tuttuysa +12, tutmadiysa gerideki sira basina -3 (en fazla -15);
/// butce sezon basinin %80'inin altina dustuyse -5, degilse +3.
double seasonEndDelta({required int pos, required int target, required int budget, required int startBudget}) {
  final gap = pos - target;
  var d = gap <= 0 ? 12.0 : -min(15.0, gap * 3.0);
  d += budget < startBudget * 0.8 ? -5.0 : 3.0;
  return d;
}

bool shouldSack({required double satisfaction, required int played, required int totalGames}) =>
    satisfaction < kSackBelow && played >= max(8, (totalGames * 0.25).round());

bool sackedAtSeasonEnd(double satisfaction) => satisfaction < kSackAtSeasonEnd;

/// Sezon sonunda itibar degisimi (0-100 arasi tutulur).
double reputationAfterSeason(double rep, int pos, int target) {
  double d;
  if (pos == 1) {
    d = 8;
  } else if (pos <= target) {
    d = 4 + min(4, target - pos) * 0.5;
  } else {
    d = -(2 + min(6, pos - target) * 0.5);
  }
  return (rep + d).clamp(0.0, 100.0).toDouble();
}

String satisfactionLabel(double s) {
  if (s >= 80) return 'Çok memnun';
  if (s >= 60) return 'Memnun';
  if (s >= 40) return 'Kararsız';
  if (s >= 25) return 'Memnun değil';
  return 'Görevden alma riski';
}

// ---------------- Hedef ilerlemesi ----------------
class Objective {
  final String title;
  final String detail;
  final double progress; // 0..1
  final bool done; // su an basarili mi
  const Objective(this.title, this.detail, this.progress, this.done);
}

List<Objective> buildObjectives({
  required int pos,
  required int target,
  required int teamCount,
  required int points,
  required int played,
  required int totalGames,
  required int budget,
  required int startBudget,
}) {
  final tp = targetPoints(target, teamCount, totalGames);
  final pace = played == 0 ? 0 : (points / played * totalGames).round();
  final posProgress = pos <= target ? 1.0 : (1 - (pos - target) / max(1, teamCount - target)).clamp(0.0, 1.0).toDouble();
  final floor = (startBudget * 0.8).round();
  final budgetProgress = startBudget <= 0 ? 1.0 : (budget / startBudget).clamp(0.0, 1.0).toDouble();
  return [
    Objective(
      'Lig sırası: ${targetLabel(target, teamCount)}',
      'Şu an $pos. sıra • hedef $target. veya daha iyi',
      posProgress,
      pos <= target,
    ),
    Objective(
      'Puan hedefi: $tp',
      '$points puan • sezon temposu $pace',
      tp == 0 ? 1.0 : (points / tp).clamp(0.0, 1.0).toDouble(),
      pace >= tp,
    ),
    Objective(
      'Bütçeyi koru',
      'Bütçe sezon başının %80\'inin altına düşmesin (alt sınır $floor)',
      budgetProgress,
      budget >= floor,
    ),
  ];
}

// ---------------- Kulup itibari ve teklifler ----------------
class Club {
  final int id;
  final String name;
  final int leagueId;
  final String country;
  final String leagueName;
  final int strength; // lig gucu 1-10
  final int budget;
  const Club(this.id, this.name, this.leagueId, this.country, this.leagueName, this.strength, this.budget);
}

/// Kulup itibari 0-100: lig gucu (en fazla 70) + lig icindeki butce siralamasi (en fazla 30).
Map<int, double> clubPrestige(List<Club> clubs) {
  final byLeague = <int, List<Club>>{};
  for (final c in clubs) {
    byLeague.putIfAbsent(c.leagueId, () => []).add(c);
  }
  final out = <int, double>{};
  byLeague.forEach((_, list) {
    list.sort((a, b) => a.budget.compareTo(b.budget));
    for (var i = 0; i < list.length; i++) {
      final pct = list.length <= 1 ? 1.0 : i / (list.length - 1);
      out[list[i].id] = list[i].strength * 7.0 + pct * 30.0;
    }
  });
  return out;
}

class Offer {
  final Club club;
  final double prestige;
  final String reason;
  const Offer(this.club, this.prestige, this.reason);
}

/// Teklif uretir. Isten cikarilinca daha kucuk kulupler, sezon sonunda basarili olununca daha buyuk kulupler gelir.
List<Offer> generateOffers({
  required List<Club> clubs,
  required Map<int, double> prestige,
  required int currentId,
  required double rep,
  required bool sacked,
  required Random rng,
  int count = 3,
}) {
  final cur = prestige[currentId] ?? rep;
  final others = clubs.where((c) => c.id != currentId && prestige.containsKey(c.id)).toList();
  List<Club> pool;
  String reason;
  if (sacked) {
    reason = 'Sizi kurtarıcı olarak istiyor';
    pool = others.where((c) => prestige[c.id]! <= cur - 5 && prestige[c.id]! >= cur - 35).toList();
    if (pool.length < count) pool = others.where((c) => prestige[c.id]! < cur).toList();
    if (pool.length < count) {
      // En kotu durumda bile teklif gelsin: itibari en dusuk kulupler arasindan.
      pool = ([...others]..sort((a, b) => prestige[a.id]!.compareTo(prestige[b.id]!))).take(max(count, 6)).toList();
    }
  } else {
    reason = 'Başarınız dikkat çekti';
    pool = others.where((c) => prestige[c.id]! >= cur + 3 && prestige[c.id]! <= rep + 6).toList();
  }
  pool.shuffle(rng);
  final picked = pool.take(count).toList()..sort((a, b) => prestige[b.id]!.compareTo(prestige[a.id]!));
  return [for (final c in picked) Offer(c, prestige[c.id]!, reason)];
}
