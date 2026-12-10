# Arkada Takip — Plan ve Mimari

Arkadaşların ve ailelerin birbirinin konumunu sevimli, pastel bir haritada gördüğü
Flutter (Android + iOS) uygulaması. İlk sürüm: yakın çevreyle test edilecek demo.

## 1. Yüksek seviye mimari

```
┌──────────────────────────── Flutter uygulaması ────────────────────────────┐
│  UI (screens/, widgets/)  ── Riverpod provider'ları ──  Servisler/Repolar   │
│                                                                             │
│  features/                                                                  │
│    auth/        şifresiz giriş (SMS kodu, e-posta bağlantısı)               │
│    map/         ana harita, avatarlar, 2D/3D modlar, arkadaş kartı          │
│    friends/     arkadaş listesi, istek gönder/kabul/ret                      │
│    sharing/     konum paylaşımı, hayalet mod, "konumumu kimler görüyor"     │
│    navigation/  uygulama içi yol tarifi (arkadaşa / buluşmaya)              │
│    meetups/     buluşma noktası oluştur/davet/kabul/bitir                   │
│    settings/    dil, hayalet mod, gizlilik                                  │
│                                                                             │
│  core/                                                                      │
│    config/      AppConfig (.env → --dart-define-from-file), Firebase seçimi │
│    backend/     BackendMode: mock | emulator | firebase                     │
│    routing/     RouteService (soyut) → ORS / OSRM / Düz çizgi + Fallback   │
│    location/    LocationService + UploadPolicy (pil dostu)                  │
│    map_style/   Pastel MapLibre stili üretici (OpenFreeMap / PMTiles)        │
│    geo/         haversine, ETA, polyline yardımcıları                       │
│    l10n/        TR / EN (gen-l10n ARB)                                       │
└─────────────────────────────────────────────────────────────────────────────┘
            │ cloud_firestore / firebase_auth (aynı kod, 3 arka uç)
            ▼
  mock:      fake_cloud_firestore + firebase_auth_mocks (uygulama içi, seed +
             hareket eden sahte arkadaşlar) — hiçbir kurulum gerekmez
  emulator:  Firebase Emulator Suite (Auth + Firestore) + Node seed/simülatör
  firebase:  Gerçek Firebase projesi (Spark plan) — sadece .env değişikliği
```

Harita: `maplibre_gl` + OpenFreeMap vektör karoları (OpenMapTiles şeması) + kendi
pastel stilimiz. Stil kod içinde üretilir; karo kaynağı URL'si tek bir yerden gelir, böylece
ileride `pmtiles://` ile gömülü Türkiye haritasına geçmek bir config değişikliğidir.

Rota: `RouteService` arayüzü. `OrsRouteService` (OpenRouteService, anahtar `.env`),
`OsrmRouteService` (kendi sunucun için hazır), `StraightLineRouteService` (anahtar yoksa
düz çizgi + mesafe + tahmini süre), `FallbackRouteService` (önce birincil, hata olursa düz çizgi).

## 2. Firestore veri modeli

| Koleksiyon | Açıklama | Kim okur | Kim yazar |
|---|---|---|---|
| `users/{uid}` | Herkese açık profil: displayName, photo(base64), emoji, color, ghost. **E-posta/telefon yok** (D37) | giriş yapmış herkes uid ile (`get`); listeleme kapalı | sadece sahibi; sahibi silebilir |
| `users/{uid}/private/consent` | Açık rıza kaydı: version, acceptedAt (sunucu zamanı), locale, ageConfirmed (D42) | yalnız sahibi | yalnız sahibi; sahibi silebilir |
| `users/{uid}/blocked/{other}` | Engellediklerim: createdAt (D43) | yalnız sahibi | yalnız sahibi |
| `reports/{id}` | Şikâyet: from, target, reason, note?, createdAt (D43) | yalnız gönderen (hesap silmek için); şikâyet edilen göremez | gönderen oluşturur; değiştirilemez |
| `lookup/{e_sha256 \| p_sha256}` | `{uid}`: doğrulanmış e-posta/telefon özetinden kişiye (D37) | tam anahtarı bilen (`get`); listeleme kapalı | yalnız o e-postanın/telefonun Auth'taki sahibi |
| `friendRequests/{from_to}` | Bekleyen istek: from, to, fromName, toName?, createdAt, expireAt (TTL: +30 gün) | from veya to | from oluşturur; from/to siler |
| `users/{uid}/friends/{fid}` | Arkadaşlık: since, shareLocation (uid'in konumunu fid görsün mü) | uid veya fid | kabul eden (istek varken) oluşturur; uid shareLocation'ı değiştirir; iki taraf da silebilir |
| `locations/{uid}` | lat, lng, accuracy, heading, speed, updatedAt, expireAt (TTL: +7 gün, D44) | sahibi + `users/{uid}/friends/{okuyan}` var VE shareLocation==true | sadece sahibi |
| `meetups/{id}` | owner, title, lat, lng, invitees[], participants{uid:status}, progress{uid:{distanceM,etaS}}, active, expiresAt | owner + davetliler | owner oluşturur/bitirir/siler; davetli sadece kendi durum/progress anahtarını yazar ya da kendini buluşmadan çıkarır (D38) |

Hayalet mod: açılınca `locations/{uid}` silinir ve gönderim tamamen durur.

İleride: `chats/`, `notifications/` ve Cloud Functions (Blaze gerekir) — model buna açık.

## 3. Aşamalar

1. **Altyapı**: Flutter projesi, bağımlılıklar, Android/iOS izinleri, .env yapısı, l10n. ✅
2. **Belgeler**: PLAN.md, DECISIONS.md, BLOCKERS.md. ✅
3. **Core**: config, backend seçimi, geo yardımcıları, rota servisleri (+ testler). ✅
4. **Veri katmanı**: modeller + repolar (users, friends, locations, meetups) (+ testler fake_cloud_firestore ile). ✅
5. **Mock arka uç**: seed kullanıcılar + hareket eden sahte arkadaş simülatörü. ✅
6. **Harita**: pastel stil, 2D/3D mod, avatar sembolleri, arkadaş kartı "Yanına git". ✅
7. **Konum paylaşımı**: izin akışı (açıklamalı), arka plan, pil dostu politika, hayalet mod, görünürlük ekranı. ✅
8. **Navigasyon**: uygulama içi rota, canlı hedef, periyodik yeniden hesaplama, kalan mesafe/ETA. ✅
9. **Buluşma**: nokta seç, davet, kabul/ret, katılımcı mesafe/ETA, bitir/otomatik sona erme. ✅
10. **Firebase**: firebase.json, firestore.rules, emulator seed + simülatör scriptleri, kural testleri. ✅
11. **Kalite**: `flutter analyze`, `flutter test`, kural testleri, `flutter build apk`. ✅
12. **README**: kurulum, çalıştırma, anahtarlar, çalışan/eksik özellikler. ✅
13. **Telefonda deneme düzeltmeleri**: release'de mock çökmesi (D25), "Uygulama yüklenmedi"
    (ayrı demo kimliği + sabit imza + artan sürüm kodu, D26–D27), izin akışı iyileştirmeleri. ✅
14. **Gerçek cihaz testleri (CI)**: Android emülatöründe kurulum/güncelleme, gerçek izin akışı,
    release APK duman testi, uçtan uca entegrasyon testi (mock + Firebase emulator modu), ekran
    görüntüleri ve piksel analizi (D28, D32); bulunan hatalar düzeltildi (D29, D31, D33, D34,
    D35 — arka planda paylaşımın ~1 dk sonra durması dahil; D36 — pencere kapanınca harita
    görüntüsünün donması: Android'de harita artık Hybrid Composition ile gömülü);
    doğrulanmış APK GitHub Releases'ta; isteğe bağlı iOS simülatör işi. ✅
15. **Güvenlik ve gizlilik denetimi**: kullanıcı listesinin kapatılması, e-posta/telefonun
    profilden çıkarılıp özetli arama dizinine taşınması (D37), hesabı silme ve çıkışta konum
    silme (D38), Android ağ/yedekleme sertleştirmesi (D39), kural doğrulamaları ve CI en az
    yetki (D40). Uzun vadeli yol haritası: GELISTIRME_PLANI.md. ✅
16. **Mağaza temeli (gizlilik/yasal)**: şifremi unuttum, güçlü şifre kuralı, alan sınırları
    (D41); KVKK açık rıza ekranı + 13+ beyanı, uygulama içi gizlilik politikası, Firebase
    Hosting'de gizlilik ve hesap silme sayfaları (D42); engelleme ve şikâyet, gerçek kurallarda
    istek gönderme hatası düzeltildi (D43); eski verilerin kendiliğinden silinmesi (TTL, D44). ✅

Durum: demo hazır. Eksikler ve doğrulanamayanlar için BLOCKERS.md.
