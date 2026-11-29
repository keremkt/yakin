# Kurulum rehberi (elle yapılacaklar)

Bu adımlar kodla yapılamaz; Apple ve Supabase hesaplarında senin yapman gerekiyor.
Sıra önemli: önce Apple, sonra Supabase, en son Xcode.

## 1. Apple Developer portalı

1. **Bundle ID önekini seç.** `Config/Config.xcconfig` içindeki `BUNDLE_ID_PREFIX` (ör. `com.adin`).
   Uygulama kimlikleri: `<önek>.yakin`, `<önek>.yakin.widgets`, `<önek>.yakin.notification-service`.
2. Xcode'da **Automatic signing** açıkken ilk derleme App ID'leri, App Group'u (`group.<önek>.yakin`),
   Keychain Sharing'i, **Sign in with Apple** ve **Push Notifications** yeteneklerini kendisi oluşturur.
   Oluşmazsa developer.apple.com → Identifiers bölümünden bu yetenekleri elle işaretle.
3. **APNs anahtarı (.p8):** developer.apple.com → Keys → "+" → *Apple Push Notifications service (APNs)*.
   İndirilen `AuthKey_XXXXXXXXXX.p8` dosyasını güvenli sakla (repoya koyma). Key ID'yi ve Team ID'yi not et.
4. **Sign in with Apple:** Native iOS akışı için ek bir Services ID gerekmez.

## 2. Supabase projesi

1. supabase.com'da proje oluştur (bölge: Frankfurt, Türkiye'ye en yakın).
2. Repoyu projeye bağla ve şemayı yükle:
   ```sh
   supabase login
   supabase link --project-ref <proje-ref>
   supabase db push
   ```
3. **Apple ile giriş:** Dashboard → Authentication → Sign In / Providers → Apple → *Enable*.
   *Client IDs* alanına uygulamanın bundle ID'sini yaz (`<önek>.yakin`). Secret alanı native akışta gerekmez.
4. **Edge Function'lar:**
   ```sh
   supabase functions deploy on-post-created --no-verify-jwt
   supabase functions deploy on-couple-updated --no-verify-jwt
   supabase functions deploy delete-account
   ```
5. **Function secret'ları** (değerler senin; repoya girmez):
   ```sh
   supabase secrets set WEBHOOK_SECRET=$(openssl rand -hex 32)
   supabase secrets set APNS_KEY_ID=XXXXXXXXXX APNS_TEAM_ID=YYYYYYYYYY APNS_BUNDLE_ID=<önek>.yakin
   supabase secrets set APNS_PRIVATE_KEY="$(cat AuthKey_XXXXXXXXXX.p8)"
   ```
6. **Veritabanı webhook'ları** (SQL Editor'da çalıştır; `WEBHOOK_SECRET` yukarıdakiyle aynı olmalı):
   ```sql
   select vault.create_secret('https://<proje-ref>.supabase.co/functions/v1', 'edge_functions_url');
   select vault.create_secret('<WEBHOOK_SECRET>', 'webhook_secret');
   ```
   Bu iki secret olmadan tetikleyiciler hiçbir şey yapmaz (bilinçli: yerel geliştirme ve CI için).
7. Dashboard → Project Settings → API'den **Project URL** ve **anon (publishable) key**'i al.

## 3. Xcode

1. `cp Config/Config.example.xcconfig Config/Config.xcconfig` ve doldur:
   `DEVELOPMENT_TEAM`, `BUNDLE_ID_PREFIX`, `SUPABASE_URL` (`https:/$()/<ref>.supabase.co` biçiminde), `SUPABASE_ANON_KEY`.
   `APP_STORE_URL` mağaza sayfası çıkana kadar boş kalabilir.
2. `Yakin.xcodeproj`'u aç, `Yakin` scheme'iyle **gerçek bir iPhone'a** çalıştır (push ve widget simülatörde güvenilir değildir).
3. Supabase alanları boşsa uygulama **demo modunda** açılır: Apple girişi yerine "Demo olarak dene",
   bekleme ekranında "Demo: Elif katılsın". Arayüzü backend olmadan denemek için kullanışlı.

## 4. İki cihazla kabul testi (Faz 1)

1. A cihazı: Apple ile giriş → ad → "Davet gönder" → mesajı B'ye gönder → tarih → bildirim izni → widget rehberi.
2. B cihazı: Apple ile giriş → ad → "Kodum var" → kodu yapıştır → eşleş. A'ya "B katıldı! 🎉" bildirimi gelir.
3. B ana ekrana "Sevgilinden" widget'ını ve kilit ekranına "Son gönderi" widget'ını ekler, uygulamayı **tamamen kapatır**.
4. A bir fotoğraf çekip gönderir. B'de saniyeler içinde bildirim gelir (fotoğraf ekli) ve widget güncellenir.
5. A bir not gönderir; B'nin kilit ekranında "📝 A not bıraktı" görünür.
6. B Ayarlar → "Bildirimde içeriği göster"i kapatır; A tekrar gönderir. Bildirimde içerik görünmez, widget yine güncellenir.
7. Ayarlar → Eşleşmeyi bitir: iki onaydan sonra her iki telefonda widget nötr duruma döner.

Bir şey çalışmazsa önce Supabase Dashboard → Edge Functions → Logs'a bak (APNs yanıt kodları orada yazar).
`BadDeviceToken` genelde sandbox/production karışıklığıdır: Xcode'dan yüklenen sürüm *sandbox*, TestFlight *production* kullanır.
