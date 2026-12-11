# Güvenlik politikası · Security policy

*English below.*

## Güvenlik açığı bildirimi

**Lütfen güvenlik açıklarını herkese açık bir issue, tartışma ya da PR olarak paylaşma.**

1. Bu repoda **Security** sekmesi → **Report a vulnerability** (GitHub'ın özel bildirim
   formu). Bildirimi yalnız repo sahibi görür.
2. Şunları yaz:
   - etkilenen bölüm (uygulama, Firestore kuralları, yönetici betikleri, CI iş akışları);
   - adım adım nasıl tekrarlanacağı;
   - etkisi: kim, kimin hangi verisine erişebiliyor.
3. Hedefimiz ilk yanıtı 7 gün içinde vermek. Düzeltme yayınlanana kadar ayrıntıları gizli tut.
   İstersen düzeltme notunda adınla teşekkür ederiz.

Kişisel veri sızıntısı şüphesinde süreç [docs/OLAY_MUDAHALE.md](docs/OLAY_MUDAHALE.md)'de
(KVKK 72 saat bildirimi dahil).

### Kapsam

- **Kapsamda:**
  - Firestore güvenlik kuralları (`firebase/firestore.rules`): başkasının konumunu, durumunu ya
    da kişisel verisini okuyabilmek veya değiştirebilmek;
  - uygulama kodu (`lib/`);
  - yönetici betikleri (`firebase/scripts/`);
  - CI iş akışları (`.github/workflows/`): gizli değişkenlere ya da imza anahtarına ulaşmak.
- **Kapsam dışı:**
  - üçüncü taraf hizmetlerin kendileri (Firebase, OpenFreeMap, OpenRouteService, Photon);
  - demo APK'daki OpenRouteService anahtarının çıkarılabilmesi. Bu bilinen ve kabul edilmiş bir
    durum (BLOCKERS.md §7, DECISIONS.md D78);
  - mock moddaki sahte demo kullanıcıları ve verisi.

### Lütfen yapma

- Gerçek kullanıcıların verisine erişmeye ya da başkalarının hesaplarını denemeye çalışma.
- Hizmeti aksatma: yük testi, kota tüketme, toplu hesap açma.
- Kendi test hesaplarını ya da Firebase Emulator Suite'i kullan (README §4). Kurallar
  `cd firebase && npm run test:rules` ile yerelde denenebilir.

### Desteklenen sürümler

Yalnız varsayılan daldaki son kod ve **Releases → demo** sürümü. Eski APK'lar güncellenmez.

---

## Reporting a vulnerability

**Please do not report security issues in public issues, discussions or pull requests.**

1. Use this repository's **Security** tab → **Report a vulnerability** (GitHub private
   vulnerability reporting). Only the repository owner can see the report.
2. Include:
   - the affected part (app, Firestore rules, admin scripts, CI workflows);
   - steps to reproduce;
   - the impact: who can access whose data.
3. We aim to respond within 7 days. Please keep details private until a fix is released.
   We are happy to credit you in the fix notes.

Suspected personal-data breaches follow [docs/OLAY_MUDAHALE.md](docs/OLAY_MUDAHALE.md).

**In scope:**
- Firestore rules (`firebase/firestore.rules`);
- app code (`lib/`);
- admin scripts (`firebase/scripts/`);
- CI workflows (`.github/workflows/`).

**Out of scope:**
- third-party services themselves (Firebase, OpenFreeMap, OpenRouteService, Photon);
- the extractable OpenRouteService key in the demo APK, which is a known and accepted risk;
- mock-mode demo data.

Do not access real users' data, test other people's accounts, or degrade the service (load
tests, quota exhaustion, mass sign-ups). Use your own test accounts or the Firebase Emulator
Suite instead (`cd firebase && npm run test:rules`).

Only the latest code on the default branch and the **demo** release are supported.
