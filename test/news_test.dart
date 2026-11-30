import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_manager/core/news.dart';

void main() {
  test('haber türü simgeye göre belirlenir', () {
    expect(kindOfText('💰 X teklif etti'), NewsKind.offer);
    expect(kindOfText('💼 Y sizi istiyor'), NewsKind.offer);
    expect(kindOfText('🔄 Z transfer'), NewsKind.market);
    expect(kindOfText('📰 Basın haberi'), NewsKind.media);
    expect(kindOfText('🏆 Kupa'), NewsKind.cup);
    expect(kindOfText('❌ Kupadan elendiniz'), NewsKind.cup);
    expect(kindOfText('🩹 Sakatlandı'), NewsKind.club);
  });

  test('medya haberi: koşullar yokken haber çıkmaz', () {
    final rng = Random(1);
    for (var i = 0; i < 50; i++) {
      final s = mediaStory(rng,
          team: 'A', pos: 8, target: 8, teamCount: 20, form: ['W', 'D', 'L', 'D', 'W'], satisfaction: 60, played: 10);
      expect(s, null);
    }
  });

  test('medya haberi: kötü gidişat, lider, mutsuz yıldız haberleri çıkar', () {
    String? find(String? Function(Random) f) {
      for (var i = 0; i < 200; i++) {
        final s = f(Random(i));
        if (s != null) return s;
      }
      return null;
    }

    final bad = find((r) => mediaStory(r,
        team: 'A', pos: 12, target: 8, teamCount: 20, form: ['L', 'L', 'D', 'L', 'L'], satisfaction: 30, played: 12));
    expect(bad != null && bad.startsWith('📰'), true);
    final lead = find((r) => mediaStory(r,
        team: 'A', pos: 1, target: 3, teamCount: 20, form: ['W', 'W', 'W', 'W', 'W'], satisfaction: 90, played: 12));
    expect(lead != null && lead.contains('A'), true);
    final star = find((r) => mediaStory(r,
        team: 'A', pos: 8, target: 8, teamCount: 20, form: ['D', 'D', 'D', 'D', 'D'], satisfaction: 60, played: 12,
        unhappyStar: 'Ali Veli'));
    expect(star != null && star.contains('Ali Veli'), true);
    // her çıktı medya türü olarak sınıflandırılır
    expect(kindOfText(bad!), NewsKind.media);
  });

  test('NewsKind etiketleri', () {
    for (final k in NewsKind.values) {
      expect(k.label.isNotEmpty, true);
    }
  });
}
