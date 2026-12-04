import 'dart:math';

/// Menajer araclari: transfer pazarligi, basin toplantisi, antrenor/doktor etkileri.
/// Saf Dart; veritabani ve arayuzden bagimsiz.

// ---------------- Transfer pazarligi ----------------
enum BargainKind { accepted, counter, refused }

class BargainResult {
  final BargainKind kind;
  final int price; // kabul edilen ya da karsi teklif fiyati
  const BargainResult(this.kind, this.price);
}

/// Teklif/fiyat orani: >= 1 kabul; < 0,75 ret; arasi olasilikla kabul, karsi teklif ya da ret.
BargainResult bargain(Random rng, int offer, int price) {
  if (price <= 0 || offer >= price) return BargainResult(BargainKind.accepted, offer);
  final ratio = offer / price;
  if (ratio < 0.75) return const BargainResult(BargainKind.refused, 0);
  final pAccept = (ratio - 0.75) / 0.25 * 0.8; // 0,75 -> %0, 1,0 -> %80
  final r = rng.nextDouble();
  if (r < pAccept) return BargainResult(BargainKind.accepted, offer);
  if (r < pAccept + 0.5 * (1 - pAccept)) {
    // karsi teklif: teklif ile fiyat arasinda, fiyata yakin
    final c = (offer + (price - offer) * 0.7).round();
    return BargainResult(BargainKind.counter, min(c, price));
  }
  return const BargainResult(BargainKind.refused, 0);
}

// ---------------- Basin toplantisi ----------------
enum PressChoice { praise, humble, confront }

extension PressChoiceX on PressChoice {
  String get label => const ['Takımı öv', 'Temkinli konuş', 'Oyuncuları eleştir'][index];
  String get desc => const [
        'Moral artar, yönetim etkilenmez',
        'Güvenli: küçük moral ve yönetim kazancı',
        'Riskli: kötü gidişte işe yarayabilir',
      ][index];
}

class PressOutcome {
  final int morale; // tum kadroya moral degisimi
  final double satisfaction; // yonetim memnuniyeti degisimi
  final String text;
  const PressOutcome(this.morale, this.satisfaction, this.text);
}

/// [last]: son maç sonucu 'W', 'D', 'L' ya da null (henuz mac yok).
PressOutcome pressOutcome(Random rng, PressChoice c, String? last) {
  switch (c) {
    case PressChoice.praise:
      return PressOutcome(last == 'W' ? 3 : 2, 0, '🎤 Takımı övdünüz; soyunma odasında moral yükseldi.');
    case PressChoice.humble:
      return const PressOutcome(1, 0.5, '🎤 Temkinli konuştunuz; yönetim sakin tavrınızı beğendi.');
    case PressChoice.confront:
      if (last == 'L') {
        if (rng.nextDouble() < 0.6) {
          return const PressOutcome(3, 1.0, '🎤 Sert çıkışınız oyuncuları silkeledi; takım tepki gösterdi.');
        }
        return const PressOutcome(-4, -0.5, '🎤 Eleştiriniz ters tepti; oyuncular küstü.');
      }
      return const PressOutcome(-3, -0.5, '🎤 İyi gidişte eleştiri yapmanız oyuncuları şaşırttı.');
  }
}

// ---------------- Antrenor ve doktor ----------------
/// Antrenor seviyesi (1-5): antrenman gelisim carpanina +%8 / seviye.
double coachBoost(int level) => 1.0 + (level - 1) * 0.08;

/// Doktor seviyesi (1-5): sakatlik suresi %10 / seviye kisalir (en az 1 hafta).
int doctorReduce(int weeks, int level) => weeks <= 1 ? weeks : max(1, (weeks * (1 - 0.1 * (level - 1))).round());

/// Antrenor/doktor yukseltme bedeli.
int staffUpgradeCost(int level) => level * 2000000;
