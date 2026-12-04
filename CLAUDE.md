# Futbol Menajer – Claude Code proje notları

Android için Flutter (Dart) ile yazılan futbol menajerlik oyunu. Dil: Türkçe (UI metinleri, commit mesajları, açıklamalar).

## Hedef ve kararlar
- Avrupa ulusal ligleri + UEFA kupaları. Oyuncu bir lig/takım seçer, hafta hafta oynar.
- Veri: `assets/game.db` (SQLite). Takım/oyuncu isimleri sadece bu veritabanından değiştirilir; kod isme bağlı olmamalı.
- Öncelik: küçük APK boyutu, sade ve hızlı arayüz. Gereksiz paket ekleme (şu an yalnızca `sqflite`, `path`).
- Gerçek kulüp isimleri kullanılıyor (kullanıcı kararı). Lisans riski kullanıcıya bildirilmiş durumda.

## Mimari
- `lib/core/engine.dart`: modeller (Player, Team, Fixture, Standing), fikstür (circle method), puan tablosu, değer formülü. Saf Dart.
- `lib/core/match.dart`: diziliş (6), mentalite (3), savunma anlayışı/baskı (3), `MatchSession` dakika dakika maç motoru: şut → gol/kurtarış/auta, sarı/kırmızı kart, sakatlık (zorunlu değişiklik), yorgunluk, 5 değişiklik, istatistikler (şut, isabet, topa sahip olma, kart). Saf Dart.
- `lib/core/game_state.dart`: oyun durumu; yönetilen lig bellekte, değişiklikler SQLite'a yazılır. `beginWeek` / `finishWeek` / `quickPlayWeek`, transfer, finans, yeni sezon.
- `lib/data/game_db.dart`: asset DB'yi yazılabilir konuma kopyalar; `Save`, `Fixtures`, `Lineup` (formation, mentality, press, xi), `PlayerStatus` (sakatlık/ceza/sarı kart) tablolarını oluşturur. "Yeni Oyun" DB'yi asset'ten sıfırlar.
- `lib/ui/`: `screens.dart` (başlangıç, lig/takım seçimi, 5 sekme: Maç/haberler/yaklaşan maçlar, Tablo/form, Taktik, Transfer, Finans), `live_match.dart` (canlı maç: skor tablosu, istatistik çubukları, olay akışı, hız, taktik), `widgets.dart` (takım rozeti, form noktaları, StatBar).
- `tools/build_game_db.py`: `Small_Database.db` (159 bin oyuncu havuzu, repoda yok) → `assets/game.db`. Girdi: `leagues.csv`, `teams_real.csv` (güçten zayıfa sıralı), `teams_super_lig.csv` (bütçeli).

## Maç motoru sabitleri (match.dart) – değiştirirsen dengeyi yeniden doğrula
BASE 1.34, HOME 1.12, AWAY 0.90, SPREAD 5.0, FATIGUE 0.12; olay sabitleri: kConversion 0.11 (şut/dk = (1−exp(−λ))/0.11, gol olasılığı korunur), sarı 0.022/dk, kırmızı 0.0002/dk, sakatlık 0.0006/dk, eksik oyuncu −1.2 CA. Hedef (Python eşdeğeriyle doğrulandı): ~2,7 gol, ~25 şut, ~4 sarı, ~0,17 kırmızı, ~0,1 sakatlık / maç; ~%45 ev galibiyeti, ~%23 beraberlik.

## Durum
- GitHub `main` dalındaki Faz 1 (şut/kurtarış/auta, sarı/kırmızı kartlar, cezalar, sakatlıklar, baskı taktiği, maç istatistikleri, haber kutusu, form noktaları, takım rozetleri) `claude/ilk-surum` dalı ile birleştirildi.
- `flutter pub get`, `flutter analyze` (0 hata/0 uyarı) ve `flutter test` (motor testleri dahil) başarıyla geçmektedir.
- Uygulama Android emülatöründe derlendi ve çalıştırıldı; canlı maç, kart/sakatlık/şut anlatımı, haberler, tablo ve form görünümü test edilip doğrulandı.
- Yol haritası: Faz 2 Kariyer ve hedefler (yönetim hedefleri, memnuniyet, görevden alınma, teklifler); Faz 3 Kadro gelişimi (antrenman, form/moral, sözleşmeler, AI transferleri, gençlik); Faz 4 UEFA kupaları (CL/EL/ECL, kalifikasyon); ayrıca canlı maçta diziliş değişikliği, ikon/ses.
- Faz 2 (Kariyer) yazıldı; kullanıcı 2026-11-29'da Faz 3 ile birlikte çalıştığını bildirdi (Claude ortamında Flutter yok): `lib/core/career.dart` (hedef, memnuniyet, itibar, teklifler; saf Dart), `game_state.dart` (haftalık memnuniyet, görevden alınma, sezon sonu değerlendirme, `acceptOffer`), `game_db.dart` (Save sütunları, `Offers`, `Career`), `screens.dart` (Maç sekmesinde yönetim kartı, "Kulüp" sekmesi = yönetim+hedefler+kariyer+finans, sezon sonu/görevden alınma ekranı), `test/career_test.dart`. Memnuniyet sabitleri Python simülasyonuyla dengelendi (hedefteki takım için görevden alınma %1-3).
- Faz 3 (Kadro gelişimi) yazıldı, kullanıcı çalıştığını bildirdi: `lib/core/squad.dart` (antrenman, moral, sözleşme, AI takasları, teklifler, gençlik, emeklilik; saf Dart), `engine.dart` (Player.morale/contract/effCa), `match.dart` (effCa kullanır), `game_state.dart` (`_weeklyDevelopment`, `_weeklyMarket`, `_offseasonRoster`, `renewContract`, `acceptBid`, kaptan/antrenman), `game_db.dart` (PlayerState, Save.captain/training), `screens.dart` (Kulüp sekmesinde antrenman/kaptan/teklif/sözleşme; Taktik'te moral ve sözleşme; Maç'ta transfer piyasası), `test/squad_test.dart`. Not: kullanıcıya gelen teklifler bellekte tutulur (kalıcı değil).
- Kullanıcının eklediği (2026-11-29, `5046bd8`): 5 kayıt slotu (`GameDb.open(slot:)`, `game_slot_N.db`), sahada oyuncu dizilişi + sürükle-bırak (`TacticalPitchView`), haber sayfası, ulusal lig kupası, stadyum/altyapı seviyeleri, kiralama, gol/asist istatistikleri, canlı maçta hızlı taktik emirleri.
- Claude'un eklediği (2026-11-29, **henüz derlenmedi/test edilmedi**): ana sayfa menüsü (`HomeScreen` tab=-1, 6 bölüm + kayıt/ses), kalıcı haber kutusu (`News` tablosu, `lib/core/news.dart`: okunmamış mektup simgesi + sarı yazı, medya haberleri), gün geçerken tık sesi (`SystemSound.click`, `Save.sound`), kupa turları hafta kapılı (`cupWeek`), kupa elenme durumu kalıcı (cup_round negatif), sezon sonu: kiralık dönüşü, gol/asist/kupa sıfırlama, tesis seviyesi antrenman hızı ve gençlik kalitesini etkiler; `$_mil(...)` yazım hataları düzeltildi; `test/news_test.dart`.
- Claude'un eklediği (2026-12-03, **derlenmedi/test edilmedi**): `lib/core/extras.dart` (zorluk seviyesi Kolay/Normal/Zor: kötü sonuç etkisi ×0,7/1/1,3, satın alma fiyatı ×0,9/1/1,15; 10 başarı; sezon özeti/ödüller; rakip raporu; saf Dart), `game_state.dart` (`difficulty`, `achieved`, `seasonSummary`, `opponentReport`, `_checkAchievements`, sezon sonu özet haberi), `game_db.dart` (`Save.difficulty`, `Achievements` tablosu), `screens.dart` (Maç sekmesinde rakip raporu, sezon sonunda özet kartı, Kulüp sekmesinde başarılar ve zorluk, oyuncu kartında potansiyel), `test/extras_test.dart`.
- Claude'un eklediği (2026-12-03, **derlenmedi/test edilmedi**): Faz 4 sade sürüm — `lib/core/euro.dart` (CL/EL/ECL, lig sırasına ve lig gücüne göre kalifikasyon, 4 eleme turu tek maç: Son 16/Çeyrek/Yarı/Final, sezonun %20/40/60/80'inde; rakipler diğer liglerin kulüpleri, güç = 30 + itibar×0,3; Poisson maç + penaltı; tur ikramiyesi), `game_state.dart` (`euroComp/euroQual/euroRound/euroElim/euroTitles`, `playEuroMatch`, sezon sonu hak kazanma, ilk sezon hedef sırasına göre katılım), `game_db.dart` (Save.euro_*), `screens.dart` (Kulüp sekmesinde `_euroSection`), `test/euro_test.dart`. Uygulama kimliği `com.yunusdemir.futbolmenajer` (MainActivity taşındı; eski kimlikle kurulu uygulama ayrı sayılır, kayıtlar yeni kuruluma taşınmaz), etiket "Futbol Menajer", üretilmiş ikon (mipmap) ve açılış ekranı (`drawable/launch_background.xml`, `splash_icon.png`).
- Claude'un eklediği (2026-12-03, **derlenmedi/test edilmedi**): `lib/core/manager.dart` (transfer pazarlığı: %80/%90/tam teklif, kabul/karşı teklif/ret; maç öncesi basın toplantısı: öv/temkinli/eleştir, moral ve memnuniyet etkisi; antrenör seviyesi antrenman gelişimine +%8/seviye, doktor seviyesi sakatlık süresini −%10/seviye), `game_state.dart` (`negotiate`, `buyAt`, `pressConference`, `upgradeStaff`, `coachLevel/doctorLevel`, oyuncu sezon geçmişi kaydı), `game_db.dart` (Save.coach_level/doctor_level, `PlayerHistory` tablosu), `screens.dart` (pazarlık penceresi, basın kartı, antrenör/doktor kartları, oyuncu kartında sezon geçmişi), `test/manager_test.dart`, `docs/PLAY_STORE.md`.
- Yok: kalan lig verisi (`Small_Database.db` repoda yok; 32 lig var), yedek takım/gençlik ligi, Avrupa grup aşaması, menajer sözleşmesi, ses efektleri, canlı Avrupa maçı (şimdilik hızlı sonuç).

## Çalışma kuralları
- Küçük, doğrulanabilir adımlarla ilerle; her adımdan sonra `flutter analyze` ve `flutter test` çalıştır.
- Veri şemasını değiştirirsen `tools/build_game_db.py` ve `README.md` da güncellenmeli; `assets/game.db`'yi betikle yeniden üret.
- Kod yorumları ve UI metinleri Türkçe.
- Her önemli değişiklikten sonra bu dosyanın "Durum" bölümünü güncelle.
