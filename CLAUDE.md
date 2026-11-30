# Yakın: Çiftler için Widget Uygulaması (iOS)

> **Kod adı:** Yakın (App Store'da isim müsaitliğine göre değişebilir)
> **Platform:** iPhone (iOS)
> Bu dosya projenin ana talimatı ve yol haritasıdır. Claude Code her oturumda bu dosyayı baştan sona okumalıdır.

---

## 0. Claude Code için çalışma kuralları

1. **Fazları sırayla uygula.** Bir faz bitip onaylanmadan sonrakine geçme.
2. **Her faza başlamadan önce** kısa bir plan yaz (dokunacağın dosyalar, adımlar, riskler) ve onayımı bekle.
3. **Her fazın sonunda dur** ve şunları raporla:
   - Ne yapıldı
   - Nasıl test edilir (adım adım)
   - **Benim elle yapmam gerekenler:** Xcode signing, capability'ler, Apple Developer portalı, App Store Connect, Supabase ayarları, API anahtarları
   - Ardından bu dosyanın sonundaki **"İlerleme"** bölümünü güncelle.
4. **iOS 26 ve iOS 27 API'leri senin eğitim verinden yeni olabilir.** Emin olmadığın bir API adını uydurma. Apple dokümanından doğrula, emin olamazsan bana sor. Bu dosyada geçen yeni API adları da (ör. `WidgetPushHandler`, `glassEffect`, iOS 27 extra-large widget ailesi) kullanılmadan önce doğrulanmalı.
5. Swift 6 (strict concurrency), SwiftUI, Observation (`@Observable`), async/await kullan. UIKit'i yalnızca zorunlu yerlerde (ör. kamera önizlemesi) sarmalayarak kullan.
6. **Gizli anahtarlar asla repoya girmez.** İstemci tarafında `Config.xcconfig` (gitignore'da), sunucu tarafında Supabase secrets kullan.
7. Tüm kullanıcıya görünen metinler `Localizable.xcstrings` içinde olacak. Ana dil Türkçe, ikinci dil İngilizce. Kod, değişken adları ve yorumlar İngilizce.
8. Bölüm 3'teki izinli paketler dışında bağımlılık eklemeden önce sor.
9. Her ekran için mock veriyle SwiftUI Preview yaz. İş mantığına (seri hesabı, sayaçlar, eşleşme, premium kuralları) unit test yaz.
10. Widget extension hafif kalmalı: ağır bağımlılık yok, sadece küçültülmüş görseller. Widget'ların bellek limiti düşüktür.
11. Anlamlı her adımda açıklayıcı mesajla git commit at.

---

## 1. Ürün özeti

Çiftler birbirinin **ana ekranına ve kilit ekranına** fotoğraf, not ve çizim gönderir. Gönderilen içerik, uygulama açılmadan partnerin widget'ında belirir.

**Tek cümlelik vaat:** *"Sevgilin telefonunu her açtığında seni görsün."*

**Hedef kitle:** 18–30 yaş çiftler. Özellikle uzak mesafe ilişkiler: askerlik, Erasmus, Work and Travel, farklı şehirlerde üniversite. Önce Türkiye, ama ilk günden İngilizce destekle global pazar.

**Ne değildir:** Sosyal ağ değildir. Akış, takipçi, beğeni ve reklam yoktur. Sadece iki kişi vardır.

---

## 2. Büyüme tezi: Bu uygulama nasıl tutar?

Her özellik aşağıdaki dört döngüden en az birine hizmet etmelidir. Hizmet etmeyen özellik eklenmez.

| Döngü | Mekanizma | Ana ölçü |
|---|---|---|
| **Davet** `[DAVET]` | Uygulama partner olmadan çalışmaz, yani her kullanıcı en az bir kişi daha getirir. Davet tek dokunuşla WhatsApp veya iMessage'dan gider. | Eşleşme oranı, eşleşme süresi |
| **İçerik** `[VİRAL]` | Uygulama TikTok videosu çıkaran anlar üretir: sürpriz açılış, partnerin tepkisi, şafak bitişi, tam sayfa widget, Wrapped kartları. Her paylaşım kartında filigran bulunur. | Paylaşılan kart sayısı |
| **Alışkanlık** `[ALIŞKANLIK]` | Her gün geri getiren küçük ritüeller: seri, günlük soru, "seni düşünüyorum" dokunuşu. | D1 / D7 / D30 tutunma |
| **Gelir** `[GELİR]` | Tek abonelik iki kişiyi birden açar ve sevgiliye hediye edilebilir. | Deneme başlatma, dönüşüm |

### Altın kurallar
- **Davet ve temel gönderim asla paywall arkasına konmaz.** Davet döngüsü kırılırsa uygulama büyümez.
- **Widget ürünün kendisidir.** Uygulama kamerayla açılır ve gönderim en fazla 2 dokunuş sürer.
- **Partner katılmadan önce de değer ver.** Kullanıcı ilişki başlangıç tarihini girdiği anda "Birlikte 487 gün" sayacını görür.
- **Her güçlü an paylaşılabilir olmalı.** Kilometre taşları, Wrapped ve sürprizler 9:16 kart olarak dışa aktarılabilir.

---

## 3. Teknoloji yığını

| Katman | Seçim | Not |
|---|---|---|
| Dil / UI | Swift 6, SwiftUI, Observation | |
| Minimum iOS | **18.0** | Etkileşimli widget (iOS 17), Control Center kontrolleri ve tonlu ana ekran (iOS 18) gerekiyor. Türkiye'de eski iPhone'lar yaygın olduğu için daha yüksek tutulmadı. iOS 26 ve 27 özellikleri `if #available` ile eklenir. |
| Widget | WidgetKit + App Intents | Etkileşimli widget, kilit ekranı widget'ları, Control Center ve Action Button kontrolü |
| Live Activity | ActivityKit | Buluşma günü geri sayımı |
| Çizim | PencilKit | |
| Kamera | AVFoundation (özel kamera), PhotosUI (galeri) | |
| Backend | **Supabase** | Auth (Sign in with Apple), Postgres + RLS, Storage (private bucket), Edge Functions, Realtime |
| Push | APNs, token tabanlı (.p8) | Supabase Edge Function'dan doğrudan gönderim |
| Abonelik | StoreKit 2 + **RevenueCat** (+ RevenueCatUI) | |
| Analitik | **PostHog** | Huni analizi, feature flag, A/B testi |
| Hata takibi | **Sentry** | |
| Görsel önbellek | Nuke (opsiyonel) | |
| Web | Tek sayfa landing + `apple-app-site-association` | Faz 3'te, Vercel veya Netlify üzerinde |

**İzinli SPM paketleri:** `supabase-swift`, `purchases-ios` (RevenueCat + RevenueCatUI), `posthog-ios`, `sentry-cocoa`, `Nuke`.

---

## 4. Mimari

### 4.1 Xcode target'ları
- `Yakin`: ana uygulama
- `YakinWidgets`: Widget Extension (widget'lar, kontroller, Live Activity)
- `YakinNotificationService`: Notification Service Extension
- `YakinKit`: yerel Swift paketi. Ortak modeller, `AppGroupStore`, `WidgetSnapshot`, API istemcisi burada durur ve tüm target'lar bunu kullanır.
- Ortak **App Group:** `group.<bundle-prefix>.yakin`
- **Keychain sharing:** Widget'taki App Intent'in ("seni düşünüyorum") oturum token'ına erişebilmesi için gerekli.

### 4.2 Klasör yapısı
```
Yakin/
  App/                  YakinApp.swift, AppDelegate (push kaydı), RootView, DeepLinkRouter
  Features/
    Onboarding/
    Pairing/
    Camera/             Kamera, foto/not/çizim modları, gönderim
    Memories/           Anılar
    Us/                 "Biz" sekmesi: sayaçlar, seri, günlük soru, istatistikler
    Wrapped/
    Paywall/
    Settings/
  DesignSystem/         Renkler, tipografi, bileşenler, haptik
  Resources/            Localizable.xcstrings, Assets, daily_questions.json
YakinWidgets/
  PartnerWidget/        Partnerin son gönderisi
  CounterWidget/        Gün sayacı, şafak, kavuşma
  NudgeWidget/          "Seni düşünüyorum" butonu
  LockScreen/           Kilit ekranı widget'ları
  Controls/             Control Center / Action Button
  LiveActivity/
YakinNotificationService/
YakinKit/               Swift paketi (ortak kod)
supabase/
  migrations/
  functions/            on-post-created, send-nudge, revenuecat-webhook, distance, ...
  seed/
web/                    Landing, gizlilik, koşullar, AASA (Faz 3)
```

### 4.3 Widget güncelleme hattı (uygulamanın kalbi)

Partner gönderdiği anda widget'ın güncellenmesi her şeydir. Bu yüzden iki yollu bir hat kurulur:

1. Gönderen cihaz, tam boy görseli ve **widget thumbnail'ını** (uzun kenar ~1000 px, ~200 KB altı) Storage'a yükler ve `posts` tablosuna satır ekler.
2. Database Webhook, `on-post-created` Edge Function'ını tetikler.
3. Function, partnerin cihazlarına **görünür bildirim** gönderir: `mutable-content: 1`, payload'da `post_id` ve kısa ömürlü imzalı thumbnail URL'i bulunur.
4. **Notification Service Extension** thumbnail'ı indirir, App Group'a yazar, `WidgetSnapshot` JSON'unu günceller ve `WidgetCenter.shared.reloadTimelines(ofKind:)` çağırır.
5. **iOS 26+ cihazlara ek olarak WidgetKit push gönderilir.** Token `WidgetPushHandler` ile alınır, istek `apns-push-type: widgets` ile yapılır. Bu yol yedektir.
6. Widget'ın timeline provider'ı önce App Group'taki snapshot'ı okur, yoksa ağdan çeker.

**Önemli notlar:**
- Arka plan reload'ları da WidgetKit push'ları da sistem tarafından **bütçelenir** ve her zaman anında gelmez. Bu yüzden görünür bildirim ana yoldur.
- Uygulama ön plandayken her zaman reload et.
- Widget'ta asla tam boy görsel açma.

### 4.4 Veri modeli (Supabase / Postgres)

```
profiles        id (= auth.uid), display_name, avatar_path, locale, created_at
couples         id, user_a, user_b, relationship_start (date), timezone,
                status (active | ended), premium_until, premium_source,
                streak_count, streak_last_day, created_at
invites         code (6 karakter, PK), inviter_id, expires_at, used_by, used_at
posts           id, couple_id, sender_id, kind (photo | note | doodle),
                media_path, thumb_path, caption, note_style,
                is_surprise, opened_at, scheduled_for (Faz 4), created_at
nudges          id, couple_id, sender_id, source (app | widget | control), created_at
reactions       post_id, user_id, emoji, created_at
statuses        user_id, emoji, text, updated_at
countdowns      id, couple_id, title, theme (safak | kavusma | yildonumu | ozel),
                target_at, created_by, created_at
daily_questions id, day_index, category, text_tr, text_en
answers         question_id, couple_id, user_id, answer, created_at
devices         user_id, apns_token, widget_push_token, app_version, updated_at
locations       user_id, coarse_lat, coarse_lng, updated_at   (Faz 3, açık rıza ile)
```

**RLS kuralları:**
- Kullanıcı yalnızca `user_a` veya `user_b` olduğu aktif çiftin verisini okuyup yazabilir.
- Storage bucket **private** olur. Dosya yolu `couples/<couple_id>/...` biçimindedir ve erişim imzalı URL ile verilir.
- `locations` tablosu hiçbir istemciye doğrudan açılmaz. Mesafe yalnızca bir RPC/Edge Function ile hesaplanır ve **sadece km değeri** döner. Koordinat asla karşı tarafa gitmez.
- Spam koruması: "seni düşünüyorum" dokunuşu dakikada en fazla 3, saatte en fazla 30 kez gönderilebilir (sunucu tarafında).

---

## 5. Tasarım sistemi

**Yön:** Sıcak, samimi ve premium bir his. Pembe kalp klişesinden uzak durulacak. Duygusal referanslar: el yazısı not, polaroid, film fotoğrafı, gece lambası ışığı.

### 5.1 Renk token'ları (Light / Dark)
| Token | Light | Dark |
|---|---|---|
| `bg` | `#FBF7F3` | `#120E10` |
| `surface` | `#FFFFFF` | `#1C1719` |
| `surfaceRaised` | `#F3ECE6` | `#262023` |
| `textPrimary` | `#1C1517` | `#F6EFEF` |
| `textSecondary` | `#6E6266` | `#A89CA0` |
| `accent` (Nar) | `#E5484D` | `#FF6369` |
| `accentSoft` (Şeftali) | `#FFD8C2` | `#5A3328` |
| `success` | `#30A46C` | `#3DD68C` |

### 5.2 Tipografi
- Başlıklar: **New York** (sistem serif, `.fontDesign(.serif)`)
- Gövde metni: SF Pro
- Sayaçlar ve rakamlar: **SF Pro Rounded** + `monospacedDigit()`
- Notlar: New York Italic, renkli kâğıt kartı üzerinde
- Dynamic Type her yerde desteklenir.

### 5.3 Şekil, hareket, haptik
- Köşeler `continuous` stilde: kartlar 28, kamera vizörü 44, butonlar kapsül. 8 pt grid.
- Animasyonlar spring tabanlı. Gönderimde fotoğraf yukarı "uçar" (`matchedGeometryEffect`), kutlamalarda `PhaseAnimator` ile konfeti kullanılır. Reduce Motion açıksa sade geçişler gösterilir.
- Haptik: başarılı gönderimde `.sensoryFeedback(.success)`. "Seni düşünüyorum" için Core Haptics ile özel **kalp atışı** deseni (çift vuruş).

### 5.4 Liquid Glass (iOS 26+)
- Yüzen kontrollerde cam efekti kullanılır: deklanşör çubuğu, mod seçici, tab bar. iOS 18–25'te `.ultraThinMaterial` yedeği devreye girer.
- **İçerik asla cama boğulmaz.** Fotoğraflar her zaman net ve tam renkli görünür.

### 5.5 Widget görünümü
- Tüm rendering modları desteklenir: full color, accented (iOS 18 tonlu ana ekran; iOS 26 şeffaf ve tonlu görünümler) ve vibrant (kilit ekranı).
- Fotoğraflar accented modda da tam renkli kalmalı (ilgili modifier'ı doğrula). Metin ve sayaçlar `widgetAccentable()` ile işaretlenir.
- `containerBackground` her widget'ta zorunlu.
- Her widget'ın tasarlanmış bir boş durumu olur, ör. *"Henüz bir şey yok. İlk fotoğrafı sen gönder."*
- StandBy modunda (şarjda yatay duran telefon) güzel görünmeli.

### 5.6 Uygulama ikonu konsepti
İki yuvarlak köşeli karenin kesişiminden doğan, kalp biçimli bir negatif alan. Nar kırmızısı zemin üzerine krem renk. Katmanlı ikon (light, dark, tinted, clear) Faz 5'te Icon Composer ile hazırlanır.

---

## 6. Ekranlar ve akış

### 6.1 Onboarding (hedef: 60 saniyede eşleşme ve widget kurulumu)
1. **Karşılama:** Animasyonlu sahte bir ana ekran. Widget'ta partnerden gelen fotoğraf belirir. Metin: *"Sevgilin telefonunu her açtığında seni görsün."*
2. **Sign in with Apple**
3. **Adın** (fotoğraf opsiyonel)
4. **Eşleş:** Büyük "Davet gönder" butonu ve daha küçük bir "Kodum var" seçeneği. Kod için SwiftUI `PasteButton` kullanılır (pano izin uyarısı çıkmaz).
5. **"Ne zamandan beri birliktesiniz?"** Tarih girildiği anda büyük bir "Birlikte 487 gün" gösterilir. Bu, partner gelmeden yaşanan ilk aha anıdır.
6. **Bildirim izni:** Önce değerini anlatan kendi ekranımız, ardından sistem izni.
7. **Widget kurulum rehberi:** Animasyonlu 3 adım. Kurulum `WidgetCenter.shared.getCurrentConfigurations` ile algılanır ve tamamlanınca onay animasyonu oynar.
8. *(Faz 4)* Atlanabilir paywall.

### 6.2 Partner henüz katılmadıysa
Bekleme ekranında demo içerikli widget önizlemesi, "daveti tekrar gönder" butonu ve canlı gün sayacı görünür. Partner katılınca bildirim ve kutlama animasyonu gelir.

### 6.3 Ana yapı: 3 sekme
- **Kamera (varsayılan açılış):**
  - Üstte partnerin son gönderisinin küçük önizlemesi ve durumu
  - Ortada vizör
  - Altta Foto / Not / Çizim mod seçici ve deklanşör
  - Köşede "seni düşünüyorum" butonu
  - Gönderim sonrası: *"Elif'in ekranına gönderildi ✓"*
- **Anılar:** Ay başlıklarıyla tarih bazlı grid. Dokununca tam ekran açılır ve tepki eklenebilir.
- **Biz:** Sayaçlar, seri, günlük soru kartı, Wrapped girişi, istatistikler, ayarlar.

### 6.4 Eşleşmeyi bitirme
Ayarlar'da çift onaylı bir akış. "Anıları indir" seçeneği sunulur, ardından ortak içerik iki taraftan da silinir ve widget'lar nötr duruma döner.

---

## 7. Fazlar

### Faz 0: Altyapı
**Amaç:** Projenin iskeleti ve tasarım sistemi.

- [x] Xcode projesi, 3 target ve `YakinKit` paketi. App Group ve Keychain sharing ayarları.
- [x] `Config.xcconfig` yapısı ve `.gitignore`
- [x] DesignSystem: renk token'ları, tipografi, temel bileşenler (PrimaryButton, Card, NoteCard, GlassBar ve iOS 18 yedeği), haptik yardımcıları
- [x] Supabase CLI ile `supabase/` klasörü, Faz 1 tablolarının migration'ları ve RLS politikaları
- [x] `AppGroupStore` ve `WidgetSnapshot` modeli, unit testleriyle birlikte
- [x] Boş bir widget'ın App Group'tan veri okuyup gösterdiğini kanıtlayan basit demo

**Kabul kriterleri:** Proje derleniyor. Uygulama App Group'a test verisi yazınca widget bu veriyi gösteriyor.

---

### Faz 1: Çekirdek döngü (MVP)
**Amaç:** Bir fotoğrafın partnerin ana ekranında belirdiği ilk "vay be" anı.

- [x] `[DAVET]` Sign in with Apple ve profil oluşturma
- [x] `[DAVET]` Eşleşme: 6 karakterli kod, paylaşım sayfası (hazır metin, kod ve App Store linki), kodla katılma, ilişki başlangıç tarihi
- [x] `[DAVET]` Partner bekleme ekranı (bölüm 6.2)
- [x] Kamera ekranı: fotoğraf çekme ve galeriden seçme, kısa altyazı (en fazla 40 karakter), gönderim
- [x] Not modu: renkli kâğıt kartı üzerinde metin
- [x] Gönderen cihazda thumbnail üretimi ve Storage'a yükleme
- [x] Widget güncelleme hattının tamamı (bölüm 4.3): Edge Function, APNs, NSE ve iOS 26+ WidgetKit push
- [x] **Partner widget'ı** (small, medium, large): son gönderi, gönderen adı ve göreli zaman ("2 dk önce")
- [x] **Kilit ekranı widget'ları:** rectangular ("📷 Elif yeni bir fotoğraf gönderdi" veya son not) ve circular (gün sayısı)
- [x] Widget kurulum rehberi ve kurulum algılama
- [x] Anılar: basit grid
- [x] Ayarlar: eşleşmeyi bitir, hesabı sil, bildirim tercihleri

**Kabul kriterleri:** İki gerçek cihazda A fotoğraf gönderir. B'nin uygulaması kapalıyken bildirim gelir ve widget normal koşullarda saniyeler içinde güncellenir.

---

### Faz 2: Bağ ve alışkanlık
**Amaç:** Her gün geri getiren ritüeller.

- [ ] `[ALIŞKANLIK][VİRAL]` **"Seni düşünüyorum" dokunuşu:** Etkileşimli widget butonu (App Intent) ve uygulama içi buton. Partnerde kalp atışı haptiği olan hafif bir bildirim gelir, widget'ta *"💭 Elif seni düşündü · 2 dk"* görünür. Spam limiti sunucuda uygulanır.
- [ ] `[ALIŞKANLIK]` **Çizim modu:** PencilKit ile boş kâğıda veya fotoğrafın üstüne çizim. Widget'ta tam görünür.
- [ ] `[ALIŞKANLIK]` **Tepkiler:** Gelen gönderiye emoji tepkisi verilir, gönderene bildirim gider.
- [ ] `[ALIŞKANLIK]` **Durum:** Emoji ve kısa metin ("derste 📚", "uyuyorum 😴", "özledim 🥺"). Hazır öneriler ve kilit ekranı inline widget'ı.
- [ ] `[VİRAL]` **Sayaçlar:** "Birlikte X gün" otomatik oluşur. Temalı özel sayaçlar:
  - **Şafak** (askerlik): askerlik geleneğine uygun dil ve görsel
  - **Kavuşmaya** (uzak mesafe)
  - **Yıldönümü** ve **Özel**
  - Hepsi için ana ekran ve kilit ekranı widget'ı
- [ ] `[VİRAL]` **Buluşma günü Live Activity:** *"Kavuşmaya 3 sa 12 dk"*. ActivityKit süre limitlerine dikkat edilir, yalnızca son saatlerde başlatılır.
- [ ] `[ALIŞKANLIK]` **Seri 🔥:** İkiniz de gün içinde en az bir gönderi yaparsanız seri artar. Gün sınırı çiftin ortak saat diliminde hesaplanır (eşleşmede belirlenir). Seri tehlikedeyse akşam hatırlatması gönderilir.
- [ ] `[ALIŞKANLIK]` **Günlük soru:** Her gün bir soru gelir ve ikiniz de cevaplayınca cevaplar aynı anda açılır. Claude Code 365 soruluk TR/EN havuzu `daily_questions.json` olarak yazar. Kategoriler: eğlenceli, derin, anı, gelecek, "hangimiz daha çok...".

**Kabul kriterleri:** Dokunuş widget'tan uygulama açılmadan gönderilebiliyor. Seri ve sayaç mantığı unit testlerden geçiyor (saat dilimi ve gece yarısı sınırı dahil).

---

### Faz 3: Viral motor
**Amaç:** TikTok'ta paylaşılacak anlar üretmek ve daveti kolaylaştırmak.

- [ ] `[VİRAL]` **Sürpriz gönderi:** Widget'ta bulanık görünür ve "Dokun ve aç" yazar. Dokununca uygulamada kazı-kazan veya perde açılışı animasyonu oynar, gönderene *"Sürprizini açtı 👀"* bildirimi gider. Tepki videoları için tasarlandı.
- [ ] `[VİRAL]` **Tam sayfa widget (iOS 27):** Yeni 4×6 extra-large boyutta partnerin fotoğrafı ana ekranın bütün sayfasını kaplar. Onboarding'de ve mağaza görsellerinde öne çıkarılır. Doğru `WidgetFamily` adı dokümandan doğrulanmalı.
- [ ] `[VİRAL]` **Action Button ve Control Center kontrolü** (iOS 18 Controls): Tek tuşla "seni düşünüyorum".
- [ ] `[VİRAL]` **StandBy cilası:** Şarjdaki telefonda gece lambası gibi duran partner widget'ı.
- [ ] `[VİRAL]` **Kilometre taşı kartları:** 100., 365., 500. ve 1000. gün, 30 günlük seri, "Şafak bitti, kavuştuk!", 100. gönderi. Otomatik kutlama (konfeti ve haptik) ile 9:16 paylaşım kartı (`ImageRenderer`). Kartta uygulama adı ve filigran bulunur.
- [ ] `[VİRAL][GELİR]` **Biz Wrapped:** Aylık ve yıllık hikâye serisi. İçerik: toplam gönderi, en çok gönderilen saat, kim daha çok "seni düşünüyorum" dedi, en uzun seri, ilk fotoğrafınız, en çok kullanılan tepki. Her kart Instagram ve TikTok'ta paylaşılmaya hazırdır. Özet kart ücretsiz, tam seri premium.
- [ ] `[VİRAL]` **Mesafe:** *"Aramızda 1.243 km"*. İki taraf da açıkça izin verirse çalışır. Yalnızca "uygulama kullanılırken" izni alınır ve konum yaklaşık olarak (~5 km yuvarlanarak) saklanır. Partnere sadece mesafe gösterilir (bölüm 4.4).
- [ ] `[ALIŞKANLIK]` **"Bir yıl önce bugün"** anı bildirimi
- [ ] `[DAVET]` **Davet iyileştirmeleri:**
  - Universal Link (`<alanadi>/i/KOD`), landing sayfası, link önizleme görseli
  - Uygulama açılınca kodun otomatik doldurulması
  - Partner katılmadıysa 24. ve 72. saatte hatırlatma

**Kabul kriterleri:** Her paylaşım kartı paylaşım sayfasıyla dışa aktarılabiliyor. Sürpriz akışı uçtan uca çalışıyor. Universal Link uygulamayı doğru ekranda açıyor.

---

### Faz 4: Gelir (Yakın+)
**Amaç:** Davet döngüsünü bozmadan abonelik geliri.

- [ ] RevenueCat entegrasyonu. Ürünler: haftalık, ücretsiz denemeli yıllık, opsiyonel ömür boyu. Fiyatlar TR ve ABD için ayrı belirlenir.
- [ ] `[GELİR][DAVET]` **Ortak premium:** Biri alır, ikisi de premium olur. RevenueCat webhook'u `revenuecat-webhook` Edge Function'ını çağırır, function da `couples.premium_until` alanını günceller. Uygulamada premium durumu "kendi entitlement'ı **veya** çiftin premium'u" olarak hesaplanır.
- [ ] `[GELİR]` **Sevgiline hediye et:** Satın alma akışı "hediye" olarak çerçevelenir. Partnere *"Sana Yakın+ hediye etti 🎁"* bildirimi ve açılış animasyonu gider.
- [ ] **Yakın+ içeriği:**
  - Zamanlı not: belirli saatte widget'ta belirir (ör. doğum günü gecesi 00:00)
  - Widget temaları ve çerçeveleri: polaroid, film şeridi, not kâğıdı
  - Sınırsız anı geçmişi (ücretsiz kullanıcıda son 30 gün görünür, eskiler **silinmez**, kilitli görünür)
  - Tam Biz Wrapped
  - Seri dondurucu (ayda 2)
  - Ek çizim fırçaları ve renkler
  - Birden fazla özel sayaç
  - Alternatif uygulama ikonları
- [ ] **Paywall yerleşimleri** (her biri PostHog feature flag ile açılıp kapanır, RevenueCat Experiments ile test edilir):
  1. Onboarding sonunda atlanabilir paywall ve deneme teklifi
  2. Premium bir özelliğe dokunulduğunda
  3. Kilometre taşı anlarında
- [ ] Paywall Apple kurallarına uyar: fiyat, süre, otomatik yenileme açıklaması, "Satın Alımları Geri Yükle", Koşullar ve Gizlilik linkleri.

**Kabul kriterleri:** Sandbox'ta satın alma yapılınca iki cihazda da premium açılır. İptal veya süre bitiminde kapanır. Geri yükleme çalışır. Ücretsiz kullanıcı davet, gönderim ve temel widget'ları sınırsız kullanabilir.

---

### Faz 5: Cila, ölçüm, lansman
**Amaç:** Mağazaya hazır, ölçülebilir bir ürün.

- [ ] PostHog event'leri ve huni panosu (bölüm 8)
- [ ] Sentry entegrasyonu
- [ ] Onboarding cilası: 60 saniyede eşleşme ve widget hedefi
- [ ] Çevrimdışı gönderim kuyruğu ve yeniden deneme, hata ve boş durumlar
- [ ] İngilizce yerelleştirme, Dynamic Type, VoiceOver etiketleri, Reduce Motion
- [ ] Katmanlı uygulama ikonu (Icon Composer)
- [ ] App Store: ekran görüntüsü metinleri, uygulama önizleme videosu senaryosu, TR/EN anahtar kelimeler
- [ ] Landing sayfasında gizlilik politikası, kullanım koşulları ve KVKK aydınlatma metni
- [ ] Privacy Manifest (`PrivacyInfo.xcprivacy`) ve App Privacy beyanları
- [ ] TestFlight: 20 çiftlik kapalı beta ve geri bildirim formu

**Kabul kriterleri:** Bölüm 9'daki kontrol listesinin tamamı işaretli.

---

### Faz 6: Lansman sonrası fikir havuzu (sırasız)
- Apple Watch komplikasyonu ve bilekte "seni düşünüyorum" dokunuşu
- Cihaz üstü yapay zekâ (Foundation Models) ile kişiselleştirilmiş günlük sorular ve Wrapped yorumları. Türkçe desteği önce doğrulanmalı.
- "En yakın arkadaş" modu (çift dışı ikili)
- Sesli not
- Uçtan uca şifreleme
- Android sürümü

---

## 8. Ölçüm planı

**Kuzey yıldızı metriği:** Haftalık aktif çift. İki tarafın da haftada en az 3 gönderi veya dokunuş yaptığı çiftler sayılır.

**Huni:**
`install → sign_in_completed → invite_sent → partner_joined → widget_added → first_post_sent → first_post_received → D1 / D7 / D30 → paywall_viewed → trial_started → purchase_completed`

**Event listesi:**
| Event | Özellikler |
|---|---|
| `sign_in_completed` | |
| `invite_sent` | `channel` |
| `partner_joined` | `minutes_to_join` |
| `widget_added` | `family` |
| `post_sent` | `kind`, `is_surprise` |
| `post_received` | |
| `nudge_sent` | `source` (app / widget / control) |
| `reaction_sent` | `emoji` |
| `daily_question_answered` | |
| `streak_updated` | `count` |
| `milestone_shown` | `type` |
| `share_card_exported` | `type` |
| `paywall_viewed` | `placement` |
| `trial_started` | `product` |
| `purchase_completed` | `product`, `is_gift` |
| `unpaired` | `days_together` |

Kişisel içerik (fotoğraf, not, cevap metni) analitiğe **asla** gönderilmez.

---

## 9. App Store ve yasal kontrol listesi

- [ ] Sign in with Apple
- [ ] Uygulama içinden hesap silme
- [ ] Kullanıcı içeriği için: bildir, eşleşmeyi bitir/engelle, kullanım koşulları kabulü
- [ ] Abonelik bilgileri paywall'da eksiksiz, "Geri Yükle" butonu çalışıyor
- [ ] Privacy Manifest ve App Privacy etiketleri doğru
- [ ] Konum: yalnızca açık rıza ile, "kullanılırken" izni, istendiğinde kapatılabilir
- [ ] KVKK/GDPR: aydınlatma metni, veri silme, veri dışa aktarma ("anıları indir")
- [ ] Storage private, imzalı URL'ler kısa ömürlü
- [ ] Push izni değer anlatıldıktan sonra isteniyor
- [ ] Yaş derecelendirme anketi dürüstçe dolduruldu
- [ ] Hiçbir gizli anahtar repoda veya uygulama paketinde yok (Supabase anon key hariç, RLS ile korunur)

---

## 10. Başlamadan önce gerekenler (proje sahibi için)

- Xcode'un güncel sürümünün kurulu olduğu bir **Mac**
- **Apple Developer Program** üyeliği. Push bildirimleri, App Group ve TestFlight için şart.
- Test için **2 iPhone** (biri bir arkadaşın olabilir). Widget ve push testi gerçek cihazda yapılmalı.
- Supabase hesabı (Faz 0), RevenueCat hesabı (Faz 4), PostHog ve Sentry hesapları (Faz 5)
- Bir alan adı (Faz 3, Universal Links ve landing için)

---

## İlerleme

> Claude Code her fazın sonunda bu bölümü günceller.

| Faz | Durum | Tarih | Notlar |
|---|---|---|---|
| Faz 0: Altyapı | ✅ Tamamlandı (cihazda denendi) | 2026-11-30 | Aşağıdaki Faz 0 notlarına bak |
| Faz 1: Çekirdek döngü | 🟡 Demo cihazda çalışıyor; iki cihazla gerçek test ücretli hesap bekliyor | 2026-11-30 | Aşağıdaki Faz 1 notlarına bak |
| Faz 2: Bağ ve alışkanlık | ⬜ Başlanmadı | | |
| Faz 3: Viral motor | ⬜ Başlanmadı | | |
| Faz 4: Gelir | ⬜ Başlanmadı | | |
| Faz 5: Cila ve lansman | ⬜ Başlanmadı | | |

### Faz 0 notları

**Yapılanlar**
- `project.yml` (XcodeGen) → `Yakin.xcodeproj`: `Yakin`, `YakinWidgets`, `YakinNotificationService` target'ları, synchronized folder'lar, Swift 6 + strict concurrency, iOS 18.
- `Config/Base.xcconfig` + git'e girmeyen `Config/Config.xcconfig`. Değerler Info.plist üzerinden koda gelir (`AppConfiguration`).
- App Group (`group.$(BUNDLE_ID_PREFIX).yakin`) ve Keychain sharing (`$(AppIdentifierPrefix)$(BUNDLE_ID_PREFIX).yakin.shared`) üç target'ta da açık.
- `YakinKit`: `WidgetSnapshot`, `AppGroupStore`, `LocalDate`, `DayCounter`, `WidgetRefreshSchedule`, `AppConfiguration`, `SampleData`. 38 Swift Testing testi (Linux'ta geçti).
- `YakinUI` (pakette): renk token'ları, tipografi, boşluk/köşe token'ları, `NoteCardView`. Uygulamadaki `DesignSystem/`: `PrimaryButton`, `Card`, `GlassBar` + `yakinGlass` (iOS 26 `glassEffect`, iOS 18–25 `.ultraThinMaterial`), Core Haptics kalp atışı.
- Partner widget'ı (small/medium/large): App Group'tan okur, fotoğraf accented modda tam renkli (`widgetAccentedRenderingMode(.fullColor)`), ImageIO ile küçültülmüş görsel, tasarlanmış boş durumlar, "2 dk önce" etiketi için zamanlı timeline girdileri.
- Uygulamada "Widget demosu" ve "Tasarım sistemi" geliştirici ekranları (Faz 1'de onboarding ve 3 sekme ile değişecek).
- Supabase: Faz 1 tabloları, RLS, kolon bazlı yetkiler, `create_invite` / `accept_invite` / `register_device` RPC'leri, private `media` bucket politikaları. 99 pgTAP testi ve `db lint` temiz; yerel API üzerinden uçtan uca duman testi geçti.
- GitHub Actions: Linux'ta YakinKit testleri, macOS'ta iOS derlemesi, Supabase testleri.

**Veri modelinde bilinçli sapmalar (§4.4'e göre)**
- `couples.status` için `pending` durumu eklendi: davet eden kişinin çifti partner gelmeden oluşur, böylece başlangıç tarihi ve gün sayacı bekleme ekranında çalışır.
- `invites.couple_id` eklendi. `devices` tablosunda `id`, benzersiz `apns_token` ve `apns_environment` (sandbox/production) var.
- Not metni `posts.caption` alanında tutulur (not için 1–280, fotoğraf altyazısı için en fazla 40 karakter).
- Gün sayacında başlangıç günü 0. gündür. "Birlikte 1 gün" ertesi gün görünür. Değiştirmek istersen tek yer: `DayCounter.daysTogether`.

**Doğrulama notları**
- ~~Uygulama, widget ve NSE kodu henüz bir Apple SDK'sı ile derlenmedi.~~ 2026-11-29: GitHub Actions'ta Xcode 26.6 (iOS 26.5 SDK) ile derleniyor, uyarı yok.
- `glassEffect(_:in:)` (iOS 26) ve `Image.widgetAccentedRenderingMode(_:)` (iOS 18) Apple dokümanında var. `Glass.interactive(_:)` dokümanda var ve derleniyor. `WidgetPushHandler` ve iOS 27 widget ailesi henüz kullanılmadı (Faz 1 ve 3'te doğrulanacak).
- Uygulama ikonu yer tutucudur (krem kalp, nar kırmızısı). Asıl katmanlı ikon Faz 5'te.

### Faz 1 notları

**Yapılanlar**
- **Backend:** Gönderi eklenince ve çift durumu değişince pg_net webhook'ları Edge Function'ları çağırır (URL ve secret Vault'ta). `on-post-created` görünür bildirim (`mutable-content`, 15 dk'lık imzalı thumbnail URL'i) ve iOS 26 WidgetKit push gönderir, ölü token'ları siler. `on-couple-updated` "katıldı" bildirimi gönderir; eşleşme bitince medyayı siler ve iki telefona sessiz push atar. `delete-account` hesabı tamamen siler. APNs JWT'si WebCrypto ile imzalanır. Bildirim metinleri cihazda `loc-key` ile çözülür.
- **YakinKit / YakinFeatures / YakinAPI:** Domain modelleri, push payload çözümleme, `SnapshotReducer`, `AppPhase`, `OnboardingStep`, davet kodu ve gönderi doğrulama, Türkçe iyelik eki ("Elif'in", "Burak'ın", "Ayşe'nin"). SwiftUI içermeyen view model'ler ve bellek içi backend. `LiveBackend` (supabase-swift 2.x, oturum paylaşımlı keychain'de).
- **Uygulama:** Onboarding (Apple ile giriş, ad, davet/kod, tarih + canlı sayaç, bildirim izni, widget rehberi + algılama), bekleme ekranı ve konfeti. 3 sekme: AVFoundation kamera + galeri + not modu, 2 dokunuşta gönderim; aylık Anılar + tam ekran; Biz; Ayarlar (önizleme, anıları Fotoğraflar'a indir, iki onaylı eşleşme bitirme, çıkış, hesap silme). Push kaydı, `yakin://` derin linkleri. Supabase anahtarı yoksa demo modu.
- **Widget'lar:** Kilit ekranı rectangular/inline ve circular. Tüm widget'larda derin link. iOS 26'da `WidgetPushHandler` var: token App Group'a yazılır, uygulama sunucuya iletir. NSE thumbnail'ı indirir, snapshot'ı günceller ve görseli bildirime ekler.
- **Testler:** 95 Swift testi (Linux), 118 pgTAP, 21 Deno; payload'lar Swift ve TS arasında ortak fixture'larla sözleşme testinden geçiyor. `LiveBackend` yerel Supabase'e karşı entegrasyon testinden geçti. Gerçek stack + sahte APNs ile 24 adımlık uçtan uca senaryo geçti.
- **Testlerin bulduğu hatalar (düzeltildi):** Profil oluştururken upsert RLS'e takılıyordu. Değişiklik olmasa da her yenilemede widget yeniden yükleniyordu (bütçe israfı).

**Bilinçli ertelenenler**
- **Widget'ın ağdan veri çekmesi (§4.3 adım 6):** Widget'ta oturum yenileme gerektiriyor. Faz 2'de "seni düşünüyorum" App Intent'i için zaten paylaşımlı oturum kurulacak, birlikte yapılacak. Şimdilik veri NSE ve uygulama tarafından yazılıyor.
- **Partner bekleme ekranı:** Realtime yerine 5 sn'lik yoklama ve "katıldı" push'u kullanılıyor.
- **App Store linki:** `APP_STORE_URL` boşken davet mesajı yalnızca kodu içeriyor.

**Doğrulama durumu**
- Repo: github.com/keremkt/yakin (private). CI'daki 4 işin hepsi yeşil: Linux Swift testleri; macOS'ta iOS derlemesi (uygulama, widget'lar ve NSE; Xcode 26.6) ve YakinKit testleri; pgTAP ve `LiveBackend` entegrasyon testi; Deno testleri.
- İlk CI çalışmalarında bulunup düzeltilenler: sayfalama imlecinde milisaniye yuvarlaması (tekrar eden anılar), içinde sayı geçmeyen çoğul string'leri reddeden Xcode kuralı, PhotosPicker etiketinde actor izolasyonu.
- 2026-11-30: "Yakin Demo" şeması (ücretsiz Apple ID) kullanıcının iPhone'unda denendi: onboarding, kamera, not, anılar ve widget güncellemesi (yerel bildirimle) çalışıyor. Push, Apple ile giriş ve iki cihaz arası gönderim ücretli Apple Developer hesabı bekliyor.
- Doğrulanan API'ler: `WidgetPushHandler.pushTokenDidChange(_:widgets:)`, `.pushHandler(_:)` ve widget push başlıkları. `WidgetBundleBuilder`'da if/else olmadığı için iOS 26 seçimi giriş noktasında yapılıyor.

**Açık kararlar / bekleyen sorular:**
- Uygulamanın kesin adı ve bundle ID (şimdilik `BUNDLE_ID_PREFIX = com.yakinapp`)
- Fiyatlandırma (TR ve ABD)
- Alan adı
