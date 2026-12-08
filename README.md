# Arkada 🗺️💕

Arkadaşların ve aileyle birbirinizin konumunu **sevimli, pastel bir haritada** gördüğünüz
Flutter uygulaması (Android + iOS). Zenly benzeri. Tamamen ücretsiz bileşenlerle yapıldı:
MapLibre + OpenFreeMap (OSM), OpenRouteService (isteğe bağlı) ve Firebase Spark planı.

> Mimari: [PLAN.md](PLAN.md) · Kararlar ve gerekçeleri: [DECISIONS.md](DECISIONS.md) ·
> Engeller ve eksikler: [BLOCKERS.md](BLOCKERS.md)

---

## İçindekiler
1. [En hızlı deneme: APK'yı kur (kurulum gerektirmez)](#1-en-hızlı-deneme-apkyı-kur)
2. [Geliştirme ortamı](#2-geliştirme-ortamı)
3. [Çalıştırma modları: mock / emulator / firebase](#3-çalıştırma-modları)
4. [Firebase Emulator Suite ile çalıştırma](#4-firebase-emulator-suite-ile-çalıştırma)
5. [Gerçek Firebase'e geçiş (adım adım)](#5-gerçek-firebasee-geçiş)
6. [Yol tarifi: OpenRouteService anahtarı](#6-yol-tarifi-openrouteservice-anahtarı)
7. [Testler](#7-testler)
8. [Demo senaryosu: neyi nasıl denerim?](#8-demo-senaryosu)
9. [Ne çalışıyor, ne eksik?](#9-ne-çalışıyor-ne-eksik)
10. [iOS](#10-ios)
11. [Çevrimdışı harita (PMTiles) için hazırlık](#11-çevrimdışı-harita-pmtiles)
12. [Proje yapısı](#12-proje-yapısı)

---

## 1. En hızlı deneme: APK'yı kur

Varsayılan mod **`mock`**: Firebase'in sahtesi uygulamanın içinde çalışır. Hazır kullanıcılar ve
**hareket eden sahte arkadaşlar** vardır, hiçbir sunucu ya da anahtar gerekmez.

```bash
flutter build apk --release        # çıktı: build/app/outputs/flutter-apk/app-release.apk
```

> Daha küçük APK için: `flutter build apk --release --split-per-abi`. Çoğu telefon
> `app-arm64-v8a-release.apk` kullanır.
>
> GitHub'da her push'ta **Actions → CI → arkada-mock-apk** çıktısı olarak hazır APK da üretilir
> (Actions dakikası gerektirir).

APK'yı telefona at, kur ("bilinmeyen kaynaklar" izni gerekebilir), aç. Giriş ekranındaki
**Demo hesaplar** çiplerinden birine dokun (ör. *Demo*). Şifre her hesap için `demo1234`.

- Sahte arkadaşlar Kadıköy çevresinde dolaşır. Telefonun 20 km'den uzaktaysa ilk konum alındığında
  senin yanına taşınırlar.
- Mock modda veriler bellekte tutulur; uygulama kapanınca sıfırlanır. Her telefon kendi
  "dünyasını" görür, yani iki gerçek telefon birbirini göremez. Bunun için emulator veya gerçek
  Firebase gerekir.

## 2. Geliştirme ortamı

| Araç | Sürüm (test edilen) |
|---|---|
| Flutter | 3.41.6 (Dart 3.11) |
| Android SDK | platform 36, build-tools 36, NDK 28.2 (Gradle otomatik indirir) |
| JDK | 17 veya 21 |
| Node.js | 20+ (sadece Firebase emulator, seed ve kural testleri için) |
| Java | Firebase emulator için de gerekli (JDK 11+) |

```bash
git clone <repo> && cd arkada-takip
flutter pub get
cp .env.example .env               # ayarları burada yap (gitignore'da, commit EDİLMEZ)
flutter run --dart-define-from-file=.env
```

> `.env` olmadan `flutter run` de çalışır; o zaman tüm ayarlar varsayılan olur (mock + düz çizgi rota).

## 3. Çalıştırma modları

`.env` içindeki `BACKEND` değeri:

| Mod | Ne işe yarar | Gerekenler |
|---|---|---|
| `mock` (varsayılan) | Tek telefonda tüm özellikleri hemen dene | Hiçbir şey |
| `emulator` | Gerçek Firebase SDK'ları + güvenlik kuralları, **birden fazla telefon** aynı veriyi görür | Bilgisayarda Firebase Emulator Suite |
| `firebase` | Gerçek kullanım | Firebase projesi (ücretsiz Spark) |

Kod üç modda da aynı; sadece `lib/core/backend/backend.dart` bağlantıyı değiştirir.

## 4. Firebase Emulator Suite ile çalıştırma

```bash
cd firebase
npm install                         # firebase-tools, firebase-admin, test kütüphaneleri

# Terminal 1: emülatörler (Auth :9099, Firestore :8080, UI :4000)
npm run emulators

# Terminal 2: seed kullanıcıları yaz ve sahte arkadaşları hareket ettir
npm run seed
npm run simulate                    # Ctrl+C ile durur
# Kendi şehrinde denemek için:  npm run simulate -- --lat 39.93 --lng 32.85
# (seed'i de aynı merkezle çalıştır: npm run seed -- --lat 39.93 --lng 32.85)
```

Uygulama tarafında `.env`:

```dotenv
BACKEND=emulator
# Android emülatörü için boş bırak (10.0.2.2). Gerçek telefon için bilgisayarının yerel IP'si:
EMULATOR_HOST=192.168.1.20
```

```bash
flutter run --dart-define-from-file=.env
```

- Telefon ve bilgisayar aynı Wi-Fi ağında olmalı. `firebase.json` emülatörleri `0.0.0.0` adresinde
  dinletir. Bilgisayarın güvenlik duvarı 8080 ve 9099 portlarına izin vermeli.
- Emulator UI: <http://localhost:4000>. Firestore verisini ve kullanıcıları buradan izleyebilirsin.
- Telefonla girişte SMS gönderilmez. Doğrulama kodu emulator terminalinde ve Emulator UI'da görünür.
- Simülatör botları kendilerine gelen arkadaşlık isteklerini ~4 sn sonra, buluşma davetlerini
  ~5 sn sonra kabul eder.

## 5. Gerçek Firebase'e geçiş

Kod değişikliği gerekmez, sadece `.env` doldurulur.

1. <https://console.firebase.google.com> adresinde **proje oluştur** (Analytics gerekmez). Plan: **Spark (ücretsiz)**.
2. **Authentication → Sign-in method**: *Email/Password* ve (istersen) *Phone* sağlayıcılarını aç.
3. **Firestore Database → Create database** (production mode, sana yakın bir bölge, ör. `europe-west`).
4. **Kuralları ve indeksi yükle:**
   ```bash
   cd firebase && npx firebase login
   npx firebase use --add            # projeni seç
   npx firebase deploy --only firestore:rules,firestore:indexes --config ../firebase.json
   ```
5. **Proje ayarları → Uygulamalarınız → Android uygulaması ekle**
   - Paket adı: `com.arkadatakip.app`
   - `google-services.json` indirmen **gerekmez**. Ekrandaki değerleri `.env`'e yazacaksın.
   - Telefonla giriş kullanacaksan SHA-1 / SHA-256 ekle:
     `cd android && ./gradlew signingReport`
6. (iOS için) **iOS uygulaması ekle**, bundle id: `com.arkadatakip.app`.
7. `.env` dosyasını doldur (değerler: Proje ayarları → Genel → Uygulamalarınız → SDK yapılandırması):
   ```dotenv
   BACKEND=firebase
   FIREBASE_API_KEY=AIza...
   FIREBASE_PROJECT_ID=arkada-xxxxx
   FIREBASE_MESSAGING_SENDER_ID=1234567890
   FIREBASE_ANDROID_APP_ID=1:1234567890:android:abc123
   FIREBASE_IOS_APP_ID=1:1234567890:ios:def456
   FIREBASE_IOS_BUNDLE_ID=com.arkadatakip.app
   ```
8. `flutter run --dart-define-from-file=.env`, dağıtım için:
   `flutter build apk --release --dart-define-from-file=.env`

> **Spark plan sınırları:** günde 50.000 okuma / 20.000 yazma. Pil dostu yükleme politikası
> (hareket varken ~15 sn, dururken 5 dk) ile 10-20 kişilik bir test grubu rahatça sığar.
> Telefonla girişte günlük SMS kotası düşüktür. Test için Authentication → Phone → *test numaraları* tanımla.

## 6. Yol tarifi: OpenRouteService anahtarı

1. <https://openrouteservice.org/dev/#/signup> adresinden ücretsiz hesap aç ve API anahtarı oluştur.
2. `.env` → `ORS_API_KEY=...`
3. Anahtar yoksa ya da ORS hata verirse uygulama **düz çizgi + mesafe + tahmini süre** gösterir.
   Navigasyon ekranında "yaklaşık" etiketi ve kesikli çizgi çıkar.
4. Kendi OSRM sunucuna geçmek için: `ROUTING_PROVIDER=osrm`, `OSRM_BASE_URL=https://osrm.senin-sunucun.com`.
   Rota servisi soyut bir katman (`lib/core/routing/route_service.dart`). Yeni bir servis eklemek tek bir sınıf yazmak demek.

## 7. Testler

```bash
flutter analyze                     # statik analiz: temiz
flutter test                        # 41 test: geo, rota, pil politikası, hayalet mod,
                                    # navigasyon, repolar, demo dünyası, ekranlar
cd firebase && npm install && npm run test:rules
                                    # 20 Firestore güvenlik kuralı testi (emulator'ü kendisi açar)
```

Kural testleri şunları doğrular: kabul edilmeden konum okunamıyor, istek gönderen kişi kendini
karşı tarafın arkadaşı yapamıyor, paylaşım tek kişiye kapatılınca o kişi okuyamıyor, buluşma
davetlisi sadece kendi durumunu/ETA'sını yazabiliyor, vb.

## 8. Demo senaryosu

Mock modda *Demo* hesabıyla gir:

| Deneyeceğin şey | Nasıl |
|---|---|
| Canlı hareket eden arkadaşlar | Ayşe (dairesel yürüyüş), Mehmet (ileri-geri), Can (araçla büyük daire), Zeynep (sabit) |
| Hayalet moddaki arkadaş | Elif listede var ama haritada yok ("konumunu paylaşmıyor") |
| Konumunu senden gizleyen arkadaş | Selin listede var, haritada yok |
| Gelen arkadaşlık isteği | Arkadaşlar → Deniz'in isteğini kabul et. Hemen haritada belirir |
| Arkadaş ekleme | Arkadaşlar → Arkadaş ekle → `burak@arkada.app` veya `+905550000008` → istek gönder → Burak ~4 sn sonra kabul eder |
| Yanına git | Haritada avatara dokun → **Yanına git** → uygulama içi rota, kalan mesafe/ETA. Arkadaş hareket ettikçe hedef güncellenir, rota ~30 sn'de bir ve hedef 50 m kayınca yeniden hesaplanır |
| 2D / 3D | Üstteki **Normal / Yürüyüş / Araç** seçimi. Yürüyüşte 60° eğik kamera ve kat yüksekliğine göre yükseltilmiş binalar |
| Hayalet mod | Sağ üstteki 🙂 / 👻 düğmesi. Açıkken konum hiç gönderilmez, sunucudaki konum silinir |
| Konumumu kimler görüyor | Ayarlar → Konumumu kimler görüyor → kişi bazında aç/kapat |
| Buluşma | Ayşe'nin "Kahve ☕" davetini Buluşmalar'dan kabul et → pin haritada belirir → katılımcı mesafe/ETA listesi → Yol tarifi al |
| Buluşma oluşturma | Haritaya **uzun bas** → başlık, süre, davetliler → Oluştur. Süre dolunca ya da "Buluşmayı bitir" ile pin kaybolur |
| Dil | Giriş ekranı veya Ayarlar → TR / EN |

## 9. Ne çalışıyor, ne eksik?

### ✅ Çalışıyor (kodda var, testlerle doğrulandı)
- E-posta/şifre ve telefon (SMS) ile kayıt/giriş, profil (isim + fotoğraf)
- Arkadaşlık isteği → **kabul edilmeden konum görünmez** (hem uygulama mantığı hem Firestore kuralı)
- Onaylı arkadaşların canlı konumu, fotoğraflı/emoji'li yuvarlak avatarlar, eski konum soluk gösterilir
- Hayalet mod, arka planda paylaşım (Android ön plan servisi + bildirim, iOS arka plan konum modu)
- İzinler iki adımlı ve her adımda nedeni açıklanarak isteniyor (önce "kullanırken", sonra "her zaman")
- Pil dostu güncelleme: hareketsizken 5 dk'da bir, hareketliyken ~15 sn, araçta ~10 sn
- Konumumu kimler görüyor ekranı (kişi bazında kapatma)
- Uygulama içi navigasyon: canlı hedef, periyodik/sapma/hedef kayması ile yeniden hesaplama, kalan mesafe ve ETA
- ORS → düz çizgi fallback, OSRM'e hazır soyut rota katmanı
- Buluşma noktası: oluştur, davet et, kabul/ret, pin sadece kabul edenlerde, katılımcı mesafe/ETA listesi, manuel ve süreli bitiş
- Pastel MapLibre stili (OpenFreeMap), 2D ve 3D (fill-extrusion, OSM yükseklik/kat verisi, verisi yoksa 6 m)
- TR / EN arayüz, uygulama içinden değiştirilebilir
- Mock / Emulator / Firebase modları, seed ve hareket simülatörü
- `flutter analyze` temiz, 41 Dart testi, 20 kural testi, Android APK derleniyor

### ⚠️ Eksik / doğrulanmadı (ayrıntılar [BLOCKERS.md](BLOCKERS.md))
- Arayüz bu ortamda gerçek cihazda/emülatörde **görsel olarak** denenemedi (Android emülatörü yoktu, harita
  karolarına erişim kapalıydı). İlk denemede renk/ölçü ayarı gerekebilir.
- iOS derlemesi Mac gerektiriyor (kod ve ayarlar hazır).
- Uygulama görev listesinden kaydırılıp kapatılınca paylaşım durur.
- Sesli navigasyon yok. Talimat metni sadece ORS anahtarı varken gösterilir.
- Çevrimdışı harita: yapı hazır, Türkiye PMTiles dosyası gömülü değil.
- Sohbet ve bildirimler (ör. "X eve vardı") bu sürümde yok. Veri modeli ve mimari bunlara açık
  (`meetups.progress.arrived` alanı varış bildirimi için hazır).

## 10. iOS

iOS kodu hazır ama **Mac olmadan derlenemez**. Mac'te:

```bash
flutter pub get
cd ios && pod install && cd ..
open ios/Runner.xcworkspace          # Signing & Capabilities → kendi Team'ini seç
flutter run --dart-define-from-file=.env
```

- Minimum iOS 15. Info.plist'te konum izni açıklamaları (TR/EN) ve `UIBackgroundModes: location` tanımlı.
- Xcode'da *Signing & Capabilities → Background Modes → Location updates* işaretli olmalı (Info.plist'ten gelir).

## 11. Çevrimdışı harita (PMTiles)

Harita kaynağı tek bir ayardan gelir (`TILE_SOURCE`). Stil OpenMapTiles şemasını kullanır.

1. OpenMapTiles şemasında bir Türkiye arşivi üret. Örneğin [Planetiler](https://github.com/onthegomap/planetiler)
   ile `turkey.osm.pbf` → `--output=turkey.pmtiles`.
2. Dosyayı telefona koy (ör. uygulamanın dosya klasörüne indir).
3. `.env` → `TILE_SOURCE=pmtiles://file:///data/user/0/com.arkadatakip.app/files/turkey.pmtiles`
4. Tam çevrimdışı için glyph'leri de yerel bir klasöre koyup `TileSource.pmtiles(..., glyphs: ...)` ile ver.

## 12. Proje yapısı

```
lib/
  core/        config, backend (mock/emulator/firebase), auth, geo, routing, location,
               navigation, map_style
  data/        modeller + Firestore repoları
  demo/        seed verisi okuma + hareket eden sahte arkadaşlar (mock mod)
  features/    auth, map, friends, navigation, meetups, settings, sharing (izin akışı)
  state/       Riverpod provider'ları, ayarlar, konum takipçisi
  l10n/        app_en.arb, app_tr.arb (+ gen/)
assets/seed/seed_data.json   tek kaynak seed (uygulama + emulator scriptleri)
firebase/      firestore.rules, indeksler, kural testleri, seed.mjs, simulate.mjs
```

Harita: © [OpenFreeMap](https://openfreemap.org) · © [OpenMapTiles](https://www.openmaptiles.org/) ·
Veri © [OpenStreetMap](https://www.openstreetmap.org/copyright) katkıcıları.
