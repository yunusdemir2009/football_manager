# Play Store hazırlık notları

> Uyarı: Oyun gerçek kulüp isimleri kullanıyor. Mağazaya yüklemeden önce marka/lisans riskini değerlendirin (isimleri `assets/game.db` içinde değiştirmek yeterlidir).

## 1. İmza anahtarı
```
keytool -genkey -v -keystore %USERPROFILE%\upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```
Şifreleri ve `.jks` dosyasını güvenli saklayın; depoya EKLEMEYİN.

## 2. `android/key.properties` (depoya eklemeyin)
```
storePassword=...
keyPassword=...
keyAlias=upload
storeFile=C:/Users/<ad>/upload-keystore.jks
```
`android/app/build.gradle.kts` içinde `signingConfigs` / `release` tanımı bu dosyadan okunmalıdır (Flutter belgesi: "Build and release an Android app").

## 3. Paket
```
flutter build appbundle --release
```
Çıktı: `build/app/outputs/bundle/release/app-release.aab`. Uygulama kimliği: `com.yunusdemir.futbolmenajer` (yayından sonra değiştirilemez).

## 4. Mağaza kaydı
- Gizlilik politikası: uygulama kişisel veri toplamaz, internete bağlanmaz; kayıtlar cihazdaki SQLite dosyalarında tutulur. Bu metni bir web sayfasında yayınlayıp bağlantısını verin.
- Veri güvenliği formu: "Veri toplanmıyor / paylaşılmıyor".
- İçerik derecelendirmesi: spor simülasyonu, şiddet/kumar yok (anket doldurulmalı).
- Ekran görüntüleri (telefon), 512x512 ikon, 1024x500 öne çıkan görsel gerekir.
