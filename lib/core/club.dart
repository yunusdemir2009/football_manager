import 'dart:math';

import 'engine.dart';
import 'euro.dart' show poisson;

/// Kulup yonetimi (Parti C): menajer sozlesmesi, sponsor ve bilet, gozlemci, U19 ligi. Saf Dart.

// ---------------- Menajer sozlesmesi ----------------
/// Yillik menajer maasi: itibara (0-100) baglidir.
int managerBaseWage(double rep) => 300000 + (rep.clamp(0, 100) * 20000).round();

int managerWageWithRaise(double rep, int askPercent) => (managerBaseWage(rep) * (1 + askPercent / 100)).round();

/// Yenileme pazarligi kabul olasiligi: istek buyudukce azalir; memnuniyet ve itibar arttirir.
double managerRenewalChance({required double rep, required double sat, required int askPercent}) =>
    (0.9 - askPercent * 0.016 + (sat - 60) / 200 + (rep - 50) / 300).clamp(0.05, 0.95).toDouble();

// ---------------- Sponsor ve bilet ----------------
enum SponsorKind { fixed, performance, fans }

extension SponsorKindX on SponsorKind {
  String get label => const ['Sabit gelir', 'Performans primi', 'Taraftar paketi'][index];
}

class Sponsor {
  final String name;
  final SponsorKind kind;
  final int years;
  final int fixed; // yillik sabit gelir
  final int perWin; // galibiyet basina
  final int perHome; // ic saha maci basina
  const Sponsor(this.name, this.kind, this.years, this.fixed, this.perWin, this.perHome);

  String get summary {
    final parts = <String>['${(fixed / 1000).round()}K/yıl'];
    if (perWin > 0) parts.add('galibiyet başına ${(perWin / 1000).round()}K');
    if (perHome > 0) parts.add('ev maçı başına ${(perHome / 1000).round()}K');
    return '${kind.label} • $years yıl • ${parts.join(' • ')}';
  }
}

const List<String> kSponsorNames = [
  'Yerel Banka',
  'Enerji Şirketi',
  'Telekom Operatörü',
  'İnşaat Grubu',
  'Havayolu',
  'Sigorta Şirketi',
  'Otomotiv Bayii',
  'Gıda Markası',
];

/// Uc teklif uretir. [prestige]: kulup itibari 0-100.
List<Sponsor> sponsorOffers(Random rng, {required double prestige, required int stadiumLevel}) {
  final base = 500000 + prestige.clamp(0, 100) * 60000;
  final names = [...kSponsorNames]..shuffle(rng);
  int years() => 1 + rng.nextInt(3);
  double v() => 0.9 + rng.nextDouble() * 0.2;
  final fixed = (base * v()).round();
  final perf = (base * 0.6 * v()).round();
  final fans = (base * 0.7 * v()).round();
  return [
    Sponsor(names[0], SponsorKind.fixed, years(), fixed, 0, 0),
    Sponsor(names[1], SponsorKind.performance, years(), perf, (base * 0.035).round(), 0),
    Sponsor(names[2], SponsorKind.fans, years(), fans, 0, (base * 0.02 * (1 + 0.25 * (stadiumLevel - 1))).round()),
  ];
}

int sponsorFixedWeekly(Sponsor s, int totalWeeks) => (s.fixed / max(1, totalWeeks)).round();

int sponsorMatchBonus(Sponsor s, {required bool won, required bool home}) =>
    (won ? s.perWin : 0) + (home ? s.perHome : 0);

const List<String> kTicketLabels = ['Ucuz', 'Normal', 'Pahalı'];

/// Bilet fiyati: mac gelirini carpar.
double ticketIncomeFactor(int level) => const [0.85, 1.0, 1.2][level.clamp(0, 2).toInt()];

/// Bilet fiyatinin ic saha macindaki memnuniyet etkisi (ucuz: +, pahali: -).
double ticketMood(int level) => const [0.1, 0.0, -0.15][level.clamp(0, 2).toInt()];

// ---------------- Gozlemci ----------------
int scoutUpgradeCost(int level) => level * 2000000;

/// Potansiyel yildizi 1-5.
int potentialStars(int pa) => ((pa - 40) ~/ 10).clamp(1, 5).toInt();

/// Haftalik kesif: yetenekli genc oyuncu bulur ya da null. Seviye 1: %30 ... 5: %70 haftalik sans.
Player? scoutFind(Random rng, List<Player> pool, {required int level, required int myTeamId, required Set<int> exclude}) {
  if (rng.nextDouble() >= 0.2 + 0.1 * level.clamp(1, 5)) return null;
  final need = 11 - level.clamp(1, 5); // seviye 5: pa - ca >= 6
  final c = pool
      .where((p) => p.teamId != myTeamId && !exclude.contains(p.id) && p.age <= 22 && p.pa - p.ca >= need && p.pa >= 55)
      .toList()
    ..sort((a, b) => b.pa.compareTo(a.pa));
  if (c.isEmpty) return null;
  return c[rng.nextInt(min(10, c.length))];
}

// ---------------- U19 ligi ----------------
/// Takimin U19 kadrosu: en genc 14 oyuncu (esitlikte guclu olan).
List<Player> u19Squad(List<Player> squad) =>
    ([...squad]..sort((a, b) {
          final c = a.age.compareTo(b.age);
          return c != 0 ? c : b.ca.compareTo(a.ca);
        }))
        .take(14)
        .toList();

double u19Strength(List<Player> squad) {
  final u = u19Squad(squad);
  if (u.isEmpty) return 0;
  return u.fold<int>(0, (a, p) => a + p.ca) / u.length;
}

/// U19 maci: (ev, deplasman) golleri.
(int, int) simulateU19(Random rng, double homeStr, double awayStr) {
  final d = (homeStr - awayStr).clamp(-15.0, 15.0);
  return (poisson(rng, 1.5 * exp(0.06 * d)), poisson(rng, 1.2 * exp(-0.06 * d)));
}

/// U19'da oynayan (ilk 11 disinda kalan genc) oyuncularin gelisim carpani.
const double kU19GrowthBoost = 1.4;
