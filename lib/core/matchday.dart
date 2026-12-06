import 'dart:math';

import 'engine.dart';

/// Mac gunu ayrintilari: hakem, seyirci, penalti, oyuncu notlari ve mac ozeti. Saf Dart.

// ---------------- Hakem ve seyirci ----------------
const double kPenaltyPerMinute = 0.0016; // takim basi dakika basi (savunmanin faul egilimiyle carpilir)

/// Hakem sertligi 0,75 (hosgoruli) .. 1,35 (sert); tohumdan belirlenir, ayni mac hep ayni hakemi alir.
double refereeStrictness(int seed) {
  var h = (seed * 2654435761) & 0x7fffffff;
  h = (h ^ (h >> 15)) & 0x7fffffff;
  return 0.75 + (h % 1000) / 1000.0 * 0.6;
}

String refereeLabel(double s) => s < 0.95 ? 'Hoşgörülü' : (s < 1.15 ? 'Dengeli' : 'Sert');

/// Stadyum seviyesine gore ev sahibi avantaji carpani (seviye 1: x1,0 ... seviye 5: x1,06). Sadece kullanicinin evinde.
double crowdFactor({required int stadiumLevel, required bool userIsHome}) =>
    userIsHome ? 1.0 + (stadiumLevel.clamp(1, 5) - 1) * 0.015 : 1.0;

// ---------------- Penalti ----------------
/// Penalti golu olasiligi: bitiricilik 1..20.
double penaltyConversion(int finishing) => (0.55 + 0.016 * finishing).clamp(0.5, 0.9).toDouble();

Player? bestPenaltyTaker(List<Player> xi) {
  final c = xi.where((p) => p.grp != 'GK').toList();
  if (c.isEmpty) return null;
  return c.reduce((a, b) => b.finishing > a.finishing ? b : a);
}

// ---------------- Oyuncu notlari ----------------
/// Mac notu 3,0..10,0. [result]: 1 galibiyet, 0 beraberlik, -1 maglubiyet. [noise]: -0,4..0,4.
double matchRating({
  required int goals,
  required int assists,
  required int yellows,
  required bool red,
  required int result,
  required bool cleanSheet,
  required String grp,
  double noise = 0,
}) {
  var r = 6.2 + goals * 1.1 + assists * 0.6 + result * 0.3;
  if (cleanSheet) r += (grp == 'GK' || grp == 'DEF') ? 0.6 : (grp == 'MID' ? 0.2 : 0);
  r -= yellows * 0.3;
  if (red) r -= 1.5;
  return (r + noise).clamp(3.0, 10.0).toDouble();
}

class PlayerMatchRating {
  final Player player;
  final bool home;
  final double rating;
  final int goals, assists;
  const PlayerMatchRating(this.player, this.home, this.rating, this.goals, this.assists);
}

class MatchReport {
  final List<PlayerMatchRating> ratings; // en yuksek not basta
  final PlayerMatchRating? motm;
  const MatchReport(this.ratings, this.motm);
}

/// Mac boyunca sahada bulunan oyuncular icin not uretir ve macin adamini secer.
MatchReport buildMatchReport({
  required Random rng,
  required Map<int, Player> participants,
  required Map<int, bool> isHome,
  required Map<int, int> goals,
  required Map<int, int> assists,
  required Map<int, int> yellows,
  required Map<int, int> bans,
  required int hg,
  required int ag,
}) {
  final list = <PlayerMatchRating>[];
  participants.forEach((id, p) {
    final home = isHome[id] ?? true;
    final my = home ? hg : ag;
    final opp = home ? ag : hg;
    final r = matchRating(
      goals: goals[id] ?? 0,
      assists: assists[id] ?? 0,
      yellows: yellows[id] ?? 0,
      red: (bans[id] ?? 0) > 0,
      result: my > opp ? 1 : (my == opp ? 0 : -1),
      cleanSheet: opp == 0,
      grp: p.grp,
      noise: (rng.nextDouble() - 0.5) * 0.8,
    );
    list.add(PlayerMatchRating(p, home, r, goals[id] ?? 0, assists[id] ?? 0));
  });
  list.sort((a, b) => b.rating.compareTo(a.rating));
  return MatchReport(list, list.isEmpty ? null : list.first);
}
