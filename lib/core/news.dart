import 'dart:math';

/// Haber kutusu (gelen kutusu) ve medya haberleri. Saf Dart; veritabani ve arayuzden bagimsiz.

enum NewsKind { club, offer, market, media, cup }

extension NewsKindX on NewsKind {
  String get label => const ['Kulüp', 'Teklifler', 'Piyasa', 'Medya', 'Kupa'][index];
}

class NewsItem {
  int id;
  final int season;
  final int week;
  final NewsKind kind;
  final String text;
  bool read;
  NewsItem(this.id, this.season, this.week, this.kind, this.text, this.read);
}

/// Metnin basindaki simgeye gore haber turu: 💰/💼 teklif, 🔄 piyasa, 📰 medya, 🏆/🎉/❌ kupa, digerleri kulup.
NewsKind kindOfText(String t) {
  if (t.startsWith('💰') || t.startsWith('💼')) return NewsKind.offer;
  if (t.startsWith('🔄')) return NewsKind.market;
  if (t.startsWith('📰')) return NewsKind.media;
  if (t.startsWith('🏆') || t.startsWith('🎉') || t.startsWith('❌')) return NewsKind.cup;
  return NewsKind.club;
}

/// Haftalik medya haberi uretir (her hafta degil). [form]: son maclar 'W','D','L' (en yeni sonda).
/// [unhappyStar]: oynamayan mutsuz yildiz; [topScorer]/[topGoals]: lig gol kralı.
String? mediaStory(
  Random rng, {
  required String team,
  required int pos,
  required int target,
  required int teamCount,
  required List<String> form,
  required double satisfaction,
  required int played,
  String? unhappyStar,
  String? topScorer,
  int topGoals = 0,
}) {
  final stories = <String>[];
  final wins = form.where((f) => f == 'W').length;
  final losses = form.where((f) => f == 'L').length;
  var unbeaten = 0;
  for (final f in form.reversed) {
    if (f == 'L') break;
    unbeaten++;
  }
  if (satisfaction < 35 && played >= 6) {
    stories.add('📰 Yönetimden sızan haber: teknik direktörün koltuğu sallanıyor.');
  }
  if (form.length >= 5 && losses >= 3) {
    stories.add('📰 Basın $team\'ı eleştiriyor: son haftalardaki kötü gidişat sürüyor.');
  }
  if (form.length >= 5 && wins >= 4) {
    stories.add('📰 $team yükselişte: son 5 maçın $wins\'ini kazandı, taraftar coştu.');
  }
  if (unbeaten >= 6) {
    stories.add('📰 $team $unbeaten maçtır yenilmiyor; yorumcular rakipleri uyarıyor.');
  }
  if (pos == 1 && played >= 5) {
    stories.add('📰 $team liderliği bırakmıyor: "Şampiyonluk için en büyük aday."');
  } else if (pos > target + 4 && played >= 8) {
    stories.add('📰 Taraftarlar tepkili: $team hedefin ${pos - target} sıra gerisinde.');
  }
  if (topScorer != null && topGoals >= 4) {
    stories.add('📰 Ligin gol krallığında $topScorer $topGoals golle önde.');
  }
  if (unhappyStar != null) {
    stories.add('📰 $unhappyStar oynamak istiyor; menajerinin kulüple görüşeceği konuşuluyor.');
  }
  if (stories.isEmpty || rng.nextDouble() > 0.55) return null;
  return stories[rng.nextInt(stories.length)];
}
