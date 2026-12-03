import 'dart:math';

import 'career.dart';

/// Avrupa kupalari (Faz 4): Sampiyonlar Ligi, Avrupa Ligi, Konferans Ligi.
/// Sade bicim: 4 eleme turu (Son 16, Ceyrek, Yari, Final), tek mac. Rakipler diger liglerin kulupleridir
/// (kadro yuklenmez; guc, kulup itibarindan turetilir). Saf Dart.

enum EuroComp { none, cl, el, ecl }

extension EuroCompX on EuroComp {
  String get label => const ['Katılım yok', 'Şampiyonlar Ligi', 'Avrupa Ligi', 'Konferans Ligi'][index];
  String get emoji => const ['', '⭐', '🟠', '🟢'][index];

  /// Tur basina temel ikramiye.
  int get basePrize => const [0, 4000000, 2500000, 1500000][index];

  /// Rakip havuzu: kulup itibar siralamasinda ust yuzdelik araligi (0 = en iyi).
  (double, double) get poolRange => const [(0.0, 0.0), (0.0, 0.2), (0.15, 0.5), (0.35, 0.75)][index];
}

const List<String> kEuroRounds = ['Son 16', 'Çeyrek Final', 'Yarı Final', 'Final'];

/// Lig bitis sirasina gore ertesi sezonun kupasi. [leagueStrength] 1-10.
EuroComp qualifyComp(int pos, int teamCount, int leagueStrength) {
  final int cl, el, ecl;
  if (leagueStrength >= 7) {
    cl = 4;
    el = 2;
    ecl = 1;
  } else if (leagueStrength >= 4) {
    cl = 2;
    el = 1;
    ecl = 1;
  } else {
    cl = 1;
    el = 1;
    ecl = 1;
  }
  if (teamCount < 8) return EuroComp.none;
  if (pos <= cl) return EuroComp.cl;
  if (pos <= cl + el) return EuroComp.el;
  if (pos <= cl + el + ecl) return EuroComp.ecl;
  return EuroComp.none;
}

/// Eleme turlari sezonun %20 / %40 / %60 / %80'inde oynanir.
int euroWeek(int round, int totalWeeks) => max(1, (totalWeeks * round / 5).round());

/// Kulup itibarindan (0-100) takim gucu (CA olcegi, kadro ortalamasi ~30-60).
double euroStrength(double prestige) => 30 + prestige.clamp(0, 100) * 0.3;

/// Kupaya uygun rakip secer: diger liglerden, itibar yuzdeligi araliginda; tur ilerledikce rakipler guclenir.
Club? pickEuroOpponent(Random rng, List<Club> clubs, Map<int, double> prestige, EuroComp comp, int round, Club me) {
  if (comp == EuroComp.none) return null;
  final all = clubs.where((c) => prestige.containsKey(c.id)).toList()
    ..sort((a, b) => prestige[b.id]!.compareTo(prestige[a.id]!));
  if (all.isEmpty) return null;
  final r = comp.poolRange;
  // tur 1..4: havuzun ust dilimine dogru kay
  final shift = (round - 1) * 0.04;
  final lo = ((r.$1 - shift).clamp(0.0, 1.0) * all.length).floor();
  final hi = max(lo + 1, ((r.$2 - shift).clamp(0.0, 1.0) * all.length).ceil());
  final pool = all.sublist(lo, min(hi, all.length)).where((c) => c.leagueId != me.leagueId).toList();
  if (pool.isEmpty) {
    final others = all.where((c) => c.id != me.id).toList();
    return others.isEmpty ? null : others[rng.nextInt(others.length)];
  }
  return pool[rng.nextInt(pool.length)];
}

int _poisson(Random rng, double lambda) {
  final l = exp(-lambda);
  var k = 0;
  var p = 1.0;
  do {
    k++;
    p *= rng.nextDouble();
  } while (p > l && k < 12);
  return k - 1;
}

class TieResult {
  final int my;
  final int opp;
  final bool penalties; // berabere kalip penaltilarla belirlendi
  final bool won;
  const TieResult(this.my, this.opp, this.penalties, this.won);
  String get score => penalties ? '$my-$opp (penaltılarla)' : '$my-$opp';
}

/// Tek mac: gol beklentisi guc farkina baglidir; beraberlikte penalti (guce hafif bagli).
TieResult playTie(Random rng, double myStr, double oppStr) {
  final diff = (myStr - oppStr).clamp(-20.0, 20.0);
  final myG = _poisson(rng, 1.3 * exp(0.05 * diff));
  final oppG = _poisson(rng, 1.3 * exp(-0.05 * diff));
  if (myG != oppG) return TieResult(myG, oppG, false, myG > oppG);
  final pWin = (0.5 + diff * 0.005).clamp(0.3, 0.7);
  return TieResult(myG, oppG, true, rng.nextDouble() < pWin);
}

/// Tur galibiyeti ikramiyesi (final x2).
int euroPrize(EuroComp comp, int round) => comp.basePrize * round * (round >= 4 ? 2 : 1);
