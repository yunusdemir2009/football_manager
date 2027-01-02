# Futbol Menajer (Android)

Flutter ile yazılmış, SQLite tabanlı futbol menajerlik oyunu.

## Çalıştırma
```
flutter create --platforms=android .   # android/ klasörünü üretir (lib/ ve pubspec.yaml korunur; git diff ile kontrol edin)
flutter pub get
flutter run
flutter build apk --release --split-per-abi
```

## Veri
`assets/game.db` oyunun veritabanıdır (32 lig, 478 takım, ~12 bin oyuncu). Üretmek için:
```
python tools/build_game_db.py --src Small_Database.db --out assets/game.db
```
- Gerçek kadrolar: Premier League, La Liga, Serie A, Bundesliga, Ligue 1 (`tools/squads/top5_2026_11.csv`; kaynak: [Transfermarkt Player Market Values, Kasım 2026](https://huggingface.co/datasets/minmaxxxer/transfermarkt-player-market-values-2026-11), CC BY 4.0; güç ve özellikler piyasa değerinden türetilir) ve Süper Lig (`tools/squads/super_lig.txt`; İngilizce Vikipedi, CC BY-SA 4.0; yaş ve güçler kısmen tahmin).
- Diğer 26 lig: eski havuzdan dağıtılır (temsilîdir). Denge denetimi: `python tools/check_balance.py assets/game.db 20`.
- Takım/oyuncu isimlerini değiştirmek: `game.db` içindeki `Teams.name`, `Players.name` sütunlarını düzenleyin (veya `tools/leagues.csv` ve `tools/teams_super_lig.csv` ile yeniden üretin).
- Yeni lig: `tools/leagues.csv`'ye satır ekleyin.
- Uygulama DB'yi ilk açılışta asset'ten kopyalar; yeni `game.db` için uygulama verisini silin/yeniden kurun ("Yeni Oyun" da DB'yi asset'ten sıfırlar).

## Oyun
- Diziliş (6 seçenek), mentalite (defansif/dengeli/hücum), ilk 11 seçimi (sekme: Taktik).
- Canlı maç: dakika dakika, devre arasında durur; mentalite ve oyuncu değişikliği (5 hak, aynı mevki). Kondisyon düşük oyuncular 50. dakikadan sonra yorulur.
- Takım isimleri `tools/teams_real.csv` (lig başına güç sırasıyla); değiştirip `build_game_db.py`'yi yeniden çalıştırın.

## Kariyer (Faz 2)
- Sezon başında takım gücüne göre yönetim hedefi (bitiş sırası, puan, bütçe); yönetim memnuniyeti 0-100 haftalık güncellenir.
- Memnuniyet 15'in altına düşerse (en erken 8. maçtan sonra) ya da sezon sonunda 20'nin altındaysa görevden alınma; daha küçük kulüplerden teklif gelir.
- Hedef tutturulursa (memnuniyet ≥ 55) daha büyük kulüplerden teklif gelir. Teklifler farklı ligden de olabilir.
- Oyunun oluşturduğu ek tablolar (asset DB'de yok): `Save` (sat, rep, target, start_budget, sacked, closed sütunları), `Offers(team_id, reason)`, `Career(season, team_name, league_name, pos, target, sat, note)`.
- Kod: `lib/core/career.dart` (saf Dart), testler: `test/career_test.dart`.

## Kadro gelişimi (Faz 3)
- Antrenman odağı (dengeli/hücum/savunma/gençler): haftalık CA gelişimi (genç +, 30 yaş üstü −); kullanıcının kadrosu için.
- Moral 0-100: galibiyet/mağlubiyet, oynamayan yıldız, kaptan; maç gücüne ±1,5 CA'ya kadar yansır.
- Sözleşme (yıl): bitince oyuncu gider; yenileme imza parası + maaş zammı, moral < 45 ise reddeder.
- AI kulüpleri arasında haftalık takaslar ve sezon arası transfer dönemi; kullanıcının oyuncusuna gelen teklifler (kabul/red).
- Sezon arası: emeklilik (36+), gençlik akademisi (kullanıcıya 3, AI'ya 2 oyuncu), AI kadro düzeni (27).
- Ek tablo: `PlayerState(player_id, morale, contract)`; `Save` sütunları `captain`, `training`. Yeni oyuncular `Players` tablosuna eklenir (isimler mevcut havuzdan türetilir).
- Kod: `lib/core/squad.dart` (saf Dart), testler: `test/squad_test.dart`.

## Ana sayfa, kayıt ve haberler
- Alt menüde 5 sekme: Maç (Genel, Tablo, Fikstür), Kadro (sıralanabilir tablo; oyuncuya dokununca profil sayfası), Taktik, Transfer, Kulüp. Haberler üstteki zil simgesinde; ayarlar ve ana menüye dönüş de üst çubukta.
- 5 kayıt slotu (`game.db`, `game_slot_2..5.db`); oyun otomatik kaydedilir.
- Haberler: kalıcı gelen kutusu (`News` tablosu); okunmamışlar ✉ simgesi ve sarı yazıyla görünür, hafta geçerken yeni haber varsa kısa bir tık sesi çalar (Ses: Açık/Kapalı). Türler: kulüp, teklif, piyasa, medya, kupa.
- Avrupa kupaları (Kulüp sekmesi): sezon sonu sıralamaya göre CL/EL/ECL hakkı, 4 tur eleme, ikramiye. Uygulama kimliği `com.yunusdemir.futbolmenajer`.
- Menajer araçları: transfer pazarlığı, basın toplantısı, antrenör/doktor seviyeleri, oyuncu sezon geçmişi. Play Store notları: `docs/PLAY_STORE.md`.
- Ek özellikler: zorluk seviyesi (Kulüp sekmesi), 10 başarı (`Achievements` tablosu), sezon sonu özeti/ödüller, Maç sekmesinde rakip raporu.

## Durum
Bkz. proje özeti. UEFA kupaları henüz simüle edilmiyor (veride `Competitions` tablosu var).
