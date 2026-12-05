# Profiller ve Kişiler

- `profiles/{uid}` herkese açık profil alanlarını tutar: ad, yaş, şehir, hakkında, amaç, Google fotoğraf adresi ve `profileCompleted`.
- `profilePrivate/{uid}` e-posta ve telefon numarasını tutar. Yalnızca sahibi okuyabilir.
- Giriş yapan kullanıcı profili tamamlanana kadar `/account/profile/edit` ekranına yönlendirilir (`lib/core/routing/router.dart`).
- Kişiler listesi yalnızca `profileCompleted == true` olan belgeleri okur. Firestore kuralları aynı koşulu sunucuda uygular. `profileCompleted` alanı, zorunlu alanlar geçerli değilse `true` yazılamaz.
- Yerel Demo modu kurgusal profilleri göstermeye devam eder ve "Demo" etiketi taşır. Girişli hesap ekranı gerçek kullanıcıları gösterir.

## Yapman gerekenler

1. `firestore.rules` dosyasını Firebase Console → Firestore → Rules bölümünde yayınla veya `firebase deploy --only firestore:rules` çalıştır. Mevcut kurallarla birleştir.
2. Authentication → Sign-in method bölümünde Google ve Phone sağlayıcılarını etkinleştir. Authentication → Settings → Authorized domains listesine `se-230717049.github.io` adresini ekle.
3. Telefon doğrulaması için SMS bölge politikasında Türkiye'ye izin ver. Gerçek SMS faturalandırma planı gerektirebilir. Geliştirirken Phone sağlayıcısındaki test numaralarını kullan.
4. Web sürümünü `FIREBASE_AUTH_DOMAIN` ve `FIREBASE_STORAGE_BUCKET` değerleriyle derle. Bu değerler GitHub Actions değişkenleri olarak tanımlı olmalı (`LISTINGS_SETUP.md`).
