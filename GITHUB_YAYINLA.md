# GitHub'a yükleme ve link oluşturma

1. GitHub'da yeni bir depo oluştur (ör. `AlgoRoom`). Mevcut depoyu kullanacaksan içindeki eski dosyaları bu klasörün içeriğiyle değiştir.
2. Bu klasörün **içindekileri** depo köküne yükle. `.github` klasörü de dahil olmalı. Terminalden:
   ```sh
   cd AlgoRoom
   git init -b main
   git add .
   git commit -m "AlgoRoom"
   git remote add origin https://github.com/KULLANICI/AlgoRoom.git
   git push -u origin main
   ```
   Web arayüzünden sürükle-bırak yapıyorsan `.github/workflows/deploy.yml` dosyasının yüklendiğini kontrol et. Gizli klasörler bazen atlanır. Atlanırsa **Add file → Create new file** ile `.github/workflows/deploy.yml` yolunu yazıp içeriği yapıştır.
3. Depoda **Settings → Pages → Build and deployment → Source** değerini **GitHub Actions** yap.
4. **Settings → Secrets and variables → Actions → Variables** bölümüne şu repository variable'larını ekle (Firebase Console → Project settings → Web app yapılandırmasından): `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_SENDER_ID`, `FIREBASE_PROJECT_ID`, `FIREBASE_AUTH_DOMAIN`, `FIREBASE_STORAGE_BUCKET`. Bunlar eksikse site yalnızca demo olarak, girişsiz yayınlanır.
5. **Actions** sekmesinde "Publish AlgoRoom to GitHub Pages" çalışmasının bittiğini bekle (birkaç dakika). Link: `https://KULLANICI.github.io/DEPO_ADI/`
6. Firebase Console → Authentication → Settings → Authorized domains listesine `KULLANICI.github.io` ekle. Aksi halde Google ve telefon girişi çalışmaz.

Firestore kuralları, Storage ve Phone/Google sağlayıcıları için `docs/PROFILES_SETUP.md` ve `docs/LISTINGS_SETUP.md` dosyalarına bak.
