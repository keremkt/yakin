# Ücretli hesap olmadan telefonda demo

Ücretsiz Apple ID ile (Xcode'da "Personal Team") push bildirimi ve Apple ile giriş kullanılamaz.
**Yakin Demo** şeması bu yetkileri istemez ve her şeyi telefonun içinde, sahte bir partnerle çalıştırır.

## Kurulum (bir kerelik)

1. Mac'te repoyu güncelle (`git pull`) ya da GitHub'dan yeniden indir.
2. `Config/Config.example.xcconfig` dosyasını `Config/Config.xcconfig` olarak kopyala ve
   `BUNDLE_ID_PREFIX` değerini sana özel bir şeyle değiştir (ör. `com.keremkt`).
   Ücretsiz hesapta da kimliğin dünyada benzersiz olması gerekiyor.
   `DEVELOPMENT_TEAM` satırını silebilirsin; takımı Xcode'dan seçeceğiz.
3. `Yakin.xcodeproj`'u aç. Xcode → Settings → Accounts'tan Apple ID'nle giriş yap.
4. Sol listeden en üstteki **Yakin** projesine tıkla. **Yakin**, **YakinWidgets** ve
   **YakinNotificationService** target'larının her birinde **Signing & Capabilities** sekmesinde
   *Team* olarak "Kerem … (Personal Team)" seç.
5. Üstteki şema seçiciden **Yakin Demo**'yu, cihaz olarak **kendi iPhone'unu** seç (USB ile bağlı).
6. ▶︎ ile çalıştır. İlk seferde iPhone'da *Ayarlar → Genel → VPN ve Cihaz Yönetimi*'nden
   geliştiriciye güvenmen ve *Ayarlar → Gizlilik ve Güvenlik → Geliştirici Modu*'nu açman istenebilir.

## Deneme akışı

1. **Demo olarak dene** → adını gir → **Davet gönder** ekranı (kod gerçek değil, demo).
2. Tarihi seç: "Birlikte X gün" sayacını gör.
3. Bildirim iznini ver (demo yerel bildirim kullanır), widget rehberine bak.
4. Bekleme ekranında **Demo: Elif katılsın** → konfeti 🎉
5. Ana ekrana **Yakın · Sevgilinden** widget'ını ekle (kilit ekranına da ekleyebilirsin).
6. Uygulamada **Biz** sekmesi → **Demo: Elif'i canlandır** → "Not göndersin" ya da "Fotoğraf göndersin",
   sonra **5 saniye içinde ana ekrana dön**: bildirim gelir, widget Elif'in gönderisiyle güncellenir.
7. **Kamera** sekmesinden kendin de fotoğraf veya not gönderebilirsin; **Anılar**'da hepsini görürsün.

## Sınırlar

- Veriler bellekte tutulur: uygulama tamamen kapanıp açılınca demo baştan başlar (widget son hâlini korur).
- Gerçek iki telefon arası gönderim, push ve Apple ile giriş için Apple Developer Program (yıllık ücretli) gerekir.
- Ücretsiz hesapla yüklenen uygulama **7 gün** sonra açılmaz hâle gelir; Xcode'dan tekrar ▶︎ ile yüklemek yeterli.
- Xcode "App Groups" yeteneği için hata verirse bana hata metnini gönder: ücretsiz hesapta bu yeteneğin
  davranışı değişebiliyor, o durumda widget'ı uygulamadan bağımsız çalışacak şekilde ayarlarız.
