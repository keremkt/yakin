# Yakın

Çiftler için widget uygulaması (iOS 18+). Ürün tanımı ve yol haritası: [CLAUDE.md](CLAUDE.md).

## Depo yapısı

| Klasör | İçerik |
|---|---|
| `Yakin/` | Ana uygulama (SwiftUI). `App/`, `DesignSystem/`, `Features/`, `Resources/` |
| `YakinWidgets/` | Widget extension: partner widget'ı (small, medium, large), kilit ekranı widget'ları, iOS 26 push handler |
| `YakinNotificationService/` | Notification Service Extension: thumbnail indirir, widget'ı günceller |
| `YakinKit/` | Yerel Swift paketi. `YakinKit`: modeller, `AppGroupStore`, push payload, tarih mantığı. `YakinUI`: renk, tipografi, `NoteCardView`. `YakinFeatures`: SwiftUI'sız view model'ler ve bellek içi backend. `YakinAPI`: supabase-swift istemcisi (yalnızca uygulamada) |
| `Config/` | `Base.xcconfig`, git'e girmeyen `Config.xcconfig`, Info.plist ve entitlements dosyaları |
| `supabase/` | Migration'lar, RLS, RPC'ler, Edge Function'lar, pgTAP + Deno testleri, uçtan uca test (`supabase/e2e`) |
| `docs/SETUP.md` | Apple, Supabase ve Xcode'da elle yapılacaklar, iki cihazla kabul testi |
| `project.yml` | XcodeGen tanımı. `Yakin.xcodeproj` bundan üretilir |

## İlk kurulum (Mac)

Ayrıntılı adımlar (APNs anahtarı, Supabase secret'ları, webhook'lar): [docs/SETUP.md](docs/SETUP.md).

1. Xcode 26 veya üstü kur.
2. Kişisel ayar dosyasını oluştur:
   ```sh
   cp Config/Config.example.xcconfig Config/Config.xcconfig
   ```
   `DEVELOPMENT_TEAM` (Team ID) ve `BUNDLE_ID_PREFIX` (ör. `com.adin`) alanlarını doldur. Supabase alanları boş kalabilir; uygulama o zaman çevrimdışı demo modunda çalışır.
3. `Yakin.xcodeproj`'u aç, `Yakin` scheme'ini seç, bir iPhone'a veya simülatöre çalıştır.
   Automatic signing, App Group (`group.<prefix>.yakin`) ve Keychain Sharing'i developer portalında senin yerine oluşturur.

Klasörler Xcode'un "synchronized folder" özelliğini kullanır: klasöre eklenen dosyalar otomatik olarak projeye girer. Target veya ayar değiştirirken `project.yml`'ı düzenleyip projeyi yeniden üret:

```sh
brew install xcodegen
xcodegen generate
```

## Faz 0 demosu: uygulama → App Group → widget

1. Uygulamayı cihaza veya simülatöre kur ve bir kez aç.
2. Ana ekrana "Yakın · Sevgilinden" widget'ını ekle. "Sevgilini davet et" boş durumu görünmeli.
3. Uygulamada **Biz → Ayarlar (dişli) → Widget demosu** ekranına gir (yalnızca Debug derlemede).
4. **Örnek not gönder**: widget birkaç saniye içinde kâğıt rengi notu gösterir.
5. **Örnek fotoğraf gönder**: widget fotoğrafı tam ekran gösterir. Saat damgası her basışta değişir, böylece güncellemenin geldiği görülür.
6. **Partner bekleniyor**, **Eşleşmiş, gönderi yok** ve **Widget verisini temizle** butonlarıyla diğer durumları dene.
7. Ana ekranı tonlu (Ayarlar > Ana Ekran > Özelleştir > Tonlu) yap: fotoğraf renkli kalmalı.

**Tasarım sistemi** ekranı tüm renk token'larını, tipografiyi, butonları, cam çubuğu ve kalp atışı haptiğini gösterir.

## Testler

```sh
# YakinKit unit testleri (macOS veya Linux)
swift test --package-path YakinKit

# Veritabanı testleri (Docker gerekir)
supabase start -x realtime,studio,edge-runtime,logflare,vector,supavisor,mailpit,postgres-meta,imgproxy
supabase test db
supabase db lint --level warning

# Edge Function testleri
deno test --allow-read supabase/functions/tests

# supabase-swift istemcisinin yerel stack'e karşı entegrasyon testi
YAKIN_INTEGRATION_URL=http://127.0.0.1:54321 YAKIN_INTEGRATION_ANON_KEY=<anon key> \
  swift test --package-path YakinKit --filter LiveBackendIntegrationTests
```

Supabase anahtarları girilmeden uygulama **demo modunda** çalışır (bellek içi backend).

Xcode'da `Yakin` scheme'inde ⌘U da YakinKit testlerini çalıştırır. GitHub Actions (`.github/workflows/ci.yml`) hepsini çalıştırır ve iOS projesini derler.

## Supabase'e yükleme

```sh
supabase login
supabase link --project-ref <proje-ref>
supabase db push
```

`Config.xcconfig` içine yalnızca **anon** (publishable) anahtar girer. `service_role` anahtarı asla istemciye veya repoya girmez.
