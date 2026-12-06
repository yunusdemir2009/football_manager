import 'engine.dart';

/// Ek oyun ozellikleri: zorluk, basarilar, sezon ozeti/oduller ve rakip raporu.
/// Saf Dart; veritabani ve arayuzden bagimsiz.

// ---------------- Zorluk ----------------
enum Difficulty { easy, normal, hard }

extension DifficultyX on Difficulty {
  String get label => const ['Kolay', 'Normal', 'Zor'][index];
  String get desc => const [
        'Yönetim sabırlı, transferler ucuz',
        'Dengeli oyun',
        'Yönetim sabırsız, transferler pahalı',
      ][index];

  /// Kotu sonuclarin memnuniyete etkisi carpani (iyi sonuclar degismez).
  double get satNegFactor => const [0.7, 1.0, 1.3][index];

  /// Oyuncu satin alma fiyati carpani.
  double get buyFactor => const [0.9, 1.0, 1.15][index];
}

/// Zorluga gore memnuniyet degisimi: sadece negatif degisimler olceklenir.
double scaleSatisfaction(double delta, Difficulty d) => delta < 0 ? delta * d.satNegFactor : delta;

// ---------------- Basarilar ----------------
class Achievement {
  final String id;
  final String emoji;
  final String title;
  final String desc;
  const Achievement(this.id, this.emoji, this.title, this.desc);
}

const List<Achievement> kAchievements = [
  Achievement('first_win', '✅', 'İlk galibiyet', 'Bir maç kazan'),
  Achievement('win5', '🔥', 'Seri galibiyet', 'Üst üste 5 maç kazan'),
  Achievement('unbeaten10', '🛡️', 'Yenilmez', '10 maç yenilmeden oyna'),
  Achievement('big_win', '💥', 'Gol yağmuru', 'Bir maçı 4+ farkla kazan'),
  Achievement('target_met', '🎯', 'Hedef tamam', 'Sezonu yönetimin hedefinde bitir'),
  Achievement('champion', '🏆', 'Şampiyon', 'Ligi birinci bitir'),
  Achievement('cup_winner', '🥇', 'Kupa sahibi', 'Ulusal lig kupasını kazan'),
  Achievement('rich', '💰', 'Kasa dolu', 'Sezonu başlangıç bütçesinin 1,5 katıyla bitir'),
  Achievement('veteran', '🎖️', 'Kıdemli', '5 sezon teknik direktörlük yap'),
  Achievement('golden_boot', '👟', 'Gol kralı yetiştirdin', 'Gol krallığını kendi oyuncunla bitir'),
];

/// Basari kontrolu icin anlik bilgiler.
class AchFacts {
  final int wins; // sezon galibiyet sayisi
  final int winStreak; // en uzun galibiyet serisi
  final int unbeaten; // en uzun yenilmezlik serisi
  final int bigWin; // en buyuk galibiyet farki
  final bool seasonClosed;
  final int pos;
  final int target;
  final int cupsWon;
  final int budget;
  final int startBudget;
  final int careerSeasons;
  final bool topScorerIsMine;
  const AchFacts({
    this.wins = 0,
    this.winStreak = 0,
    this.unbeaten = 0,
    this.bigWin = 0,
    this.seasonClosed = false,
    this.pos = 99,
    this.target = 0,
    this.cupsWon = 0,
    this.budget = 0,
    this.startBudget = 0,
    this.careerSeasons = 0,
    this.topScorerIsMine = false,
  });
}

/// Sonuc listesinden (eskiden yeniye; [my]-[opp]) seri bilgileri.
({int wins, int winStreak, int unbeaten, int bigWin}) streaksOf(List<(int, int)> results) {
  var wins = 0, ws = 0, bestWs = 0, ub = 0, bestUb = 0, big = 0;
  for (final r in results) {
    if (r.$1 > r.$2) {
      wins++;
      ws++;
      big = r.$1 - r.$2 > big ? r.$1 - r.$2 : big;
    } else {
      ws = 0;
    }
    if (r.$1 >= r.$2) {
      ub++;
    } else {
      ub = 0;
    }
    if (ws > bestWs) bestWs = ws;
    if (ub > bestUb) bestUb = ub;
  }
  return (wins: wins, winStreak: bestWs, unbeaten: bestUb, bigWin: big);
}

/// Yeni kazanilan basarilarin kimlikleri ([have]'de olmayanlar).
List<String> newAchievements(Set<String> have, AchFacts f) {
  final ok = <String>[
    if (f.wins >= 1) 'first_win',
    if (f.winStreak >= 5) 'win5',
    if (f.unbeaten >= 10) 'unbeaten10',
    if (f.bigWin >= 4) 'big_win',
    if (f.seasonClosed && f.target > 0 && f.pos <= f.target) 'target_met',
    if (f.seasonClosed && f.pos == 1) 'champion',
    if (f.cupsWon >= 1) 'cup_winner',
    if (f.seasonClosed && f.startBudget > 0 && f.budget >= f.startBudget * 1.5) 'rich',
    if (f.careerSeasons >= 5) 'veteran',
    if (f.seasonClosed && f.topScorerIsMine) 'golden_boot',
  ];
  return ok.where((id) => !have.contains(id)).toList();
}

Achievement? achievementById(String id) {
  for (final a in kAchievements) {
    if (a.id == id) return a;
  }
  return null;
}

// ---------------- Sezon ozeti ve oduller ----------------
class SeasonSummary {
  final String champion;
  final String? topScorer; // "Ad (Takim) - N gol"
  final String? topAssister;
  final String? playerOfSeason;
  final String bestAttack; // "Takim (N gol)"
  final String bestDefense;
  const SeasonSummary(this.champion, this.topScorer, this.topAssister, this.playerOfSeason, this.bestAttack,
      this.bestDefense);

  List<String> get lines => [
        '🏆 Şampiyon: $champion',
        if (topScorer != null) '👟 Gol kralı: $topScorer',
        if (topAssister != null) '🎯 Asist kralı: $topAssister',
        if (playerOfSeason != null) '⭐ Sezonun oyuncusu: $playerOfSeason',
        '⚔️ En golcü takım: $bestAttack',
        '🛡️ En az gol yiyen: $bestDefense',
      ];
}

/// [standings] puan siralamasinda (ilk = sampiyon) olmalidir. Bos tablo icin null doner.
SeasonSummary? buildSummary(List<Standing> standings, List<Player> players, String Function(int) teamName) {
  if (standings.isEmpty) return null;
  final leagueTeams = standings.map((s) => s.teamId).toSet();
  final pool = players.where((p) => leagueTeams.contains(p.teamId)).toList();
  String? pick(int Function(Player) score, String Function(Player) label) {
    if (pool.isEmpty) return null;
    final best = pool.reduce((a, b) => score(b) > score(a) ? b : a);
    return score(best) <= 0 ? null : label(best);
  }

  final attack = [...standings]..sort((a, b) => b.gf.compareTo(a.gf));
  final defense = [...standings]..sort((a, b) => a.ga.compareTo(b.ga));
  return SeasonSummary(
    teamName(standings.first.teamId),
    pick((p) => p.goalsScored, (p) => '${p.name} (${teamName(p.teamId)}) - ${p.goalsScored} gol'),
    pick((p) => p.assists, (p) => '${p.name} (${teamName(p.teamId)}) - ${p.assists} asist'),
    pick((p) => (p.goalsScored * 10 + p.assists * 7 + p.appearances) , (p) => '${p.name} (${teamName(p.teamId)})'),
    '${teamName(attack.first.teamId)} (${attack.first.gf} gol)',
    '${teamName(defense.first.teamId)} (${defense.first.ga} gol)',
  );
}

// ---------------- Rakip raporu ----------------
class OpponentReport {
  final int strengthDiff; // rakip - biz (en iyi 14 ortalama CA)
  final String strengthText;
  final String? danger; // en tehlikeli oyuncu
  final int absent; // rakibin ilk 14'unde sakat/cezali sayisi
  final String tip;
  final List<String> form; // rakibin son maclari (W/D/L)
  const OpponentReport(this.strengthDiff, this.strengthText, this.danger, this.absent, this.tip, [this.form = const []]);
}

double _top14(List<Player> squad) {
  if (squad.isEmpty) return 0;
  final cas = squad.map((p) => p.ca).toList()..sort((a, b) => b.compareTo(a));
  final top = cas.take(14).toList();
  return top.fold<int>(0, (a, b) => a + b) / top.length;
}

OpponentReport buildReport({
  required List<Player> mine,
  required List<Player> opp,
  required bool oppIsHome,
  required List<String> oppForm,
}) {
  final diff = (_top14(opp) - _top14(mine)).round();
  final text = diff >= 4
      ? 'Rakip belirgin şekilde güçlü (+$diff)'
      : diff >= 1
          ? 'Rakip biraz daha güçlü (+$diff)'
          : diff <= -4
              ? 'Rakip belirgin şekilde zayıf ($diff)'
              : diff <= -1
                  ? 'Rakip biraz daha zayıf ($diff)'
                  : 'Takımlar denk';
  final ranked = [...opp]..sort((a, b) {
      final c = b.goalsScored.compareTo(a.goalsScored);
      return c != 0 ? c : b.ca.compareTo(a.ca);
    });
  final danger = ranked.isEmpty
      ? null
      : '${ranked.first.name} (${ranked.first.position}, CA ${ranked.first.ca}'
          '${ranked.first.goalsScored > 0 ? ', ${ranked.first.goalsScored} gol' : ''})';
  final top14 = ([...opp]..sort((a, b) => b.ca.compareTo(a.ca))).take(14);
  final absent = top14.where((p) => !p.available).length;
  final badForm = oppForm.where((f) => f == 'L').length >= 3;
  String tip;
  if (diff >= 4) {
    tip = 'Savunmayı sık tutun, kontra oynayın.';
  } else if (diff <= -4) {
    tip = 'Hücum mentalitesi ve yüksek baskı deneyin.';
  } else if (oppIsHome) {
    tip = 'Rakip evinde; ilk yarıda dengeli kalın.';
  } else {
    tip = 'Dengeli başlayın, maça göre ayarlayın.';
  }
  if (absent >= 2) tip += ' Rakipte $absent önemli eksik var.';
  if (badForm) tip += ' Rakip kötü formda.';
  return OpponentReport(diff, text, danger, absent, tip, oppForm);
}

// ---------------- Haftalik seriler (grafikler) ----------------
class WeeklySeries {
  final List<double> points; // kumulatif puan
  final List<double> positions; // her hafta sonu lig sirasi (1 = en iyi)
  final List<double> gf; // kumulatif atilan gol
  final List<double> ga; // kumulatif yenilen gol
  const WeeklySeries(this.points, this.positions, this.gf, this.ga);
  bool get isEmpty => points.isEmpty;
}

/// Oynanan her hafta icin kullanici takiminin puan, sira ve gol serileri.
WeeklySeries weeklySeries(List<Fixture> fixtures, int teamId, List<int> teamIds, Map<int, String> names) {
  final played = fixtures.where((f) => f.played).toList();
  final weeks = (played.map((f) => f.week).toSet().toList()..sort());
  final pts = <double>[], pos = <double>[], gf = <double>[], ga = <double>[];
  for (final w in weeks) {
    final upTo = played.where((f) => f.week <= w).toList();
    final st = computeStandings(teamIds, upTo, names);
    final i = st.indexWhere((s) => s.teamId == teamId);
    if (i < 0) continue;
    pts.add(st[i].points.toDouble());
    pos.add((i + 1).toDouble());
    gf.add(st[i].gf.toDouble());
    ga.add(st[i].ga.toDouble());
  }
  return WeeklySeries(pts, pos, gf, ga);
}

// ---------------- Kulup karnesi ----------------
/// Karne notu: hedef ile bitis sirasi farkina gore A-F.
String clubGrade(int pos, int target) {
  final d = target - pos; // pozitif: hedefin ustunde
  if (d >= 3) return 'A';
  if (d >= 0) return 'B';
  if (d >= -3) return 'C';
  if (d >= -7) return 'D';
  return 'F';
}

List<String> clubReportLines({
  required int pos,
  required int target,
  required int teamCount,
  required int points,
  required int gf,
  required int ga,
  required int budget,
  required int startBudget,
  required String mood,
}) {
  final diff = budget - startBudget;
  return [
    '📋 Karne notu: ${clubGrade(pos, target)}',
    '📍 Sıra: $pos. / $teamCount (hedef $target.)',
    '⚽ $points puan • averaj ${gf - ga >= 0 ? '+' : ''}${gf - ga} ($gf-$ga)',
    '💰 Bütçe değişimi: ${diff >= 0 ? '+' : '-'}${diff.abs() ~/ 1000}K',
    '🏢 Yönetim: $mood',
  ];
}
