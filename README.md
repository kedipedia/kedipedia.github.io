# Kedipedia 🐾

Türkçe kedi ırkları ansiklopedisi ve kedi severler topluluğu.

- **Canlı site:** https://kedipedia.github.io/
- **Proje ve sunum sayfası:** https://kedipedia.github.io/proje.html
- **Sunum:** https://kedipedia.github.io/sunum.html (PDF: https://kedipedia.github.io/kedipedia-sunum.pdf)
- **Kaynak kod deposu:** https://github.com/kedipedia/kedipedia.github.io
- **Grup:** Kedipedia · **Ekip:** Zeynep Esin Kurtuluş – Arka Yüz Yazılım Geliştirme (Anadolu Üniversitesi)

---

## 1. Proje özeti

Kedipedia, kedi ırkları hakkında Türkçe ve eğlenceli bir kaynak sunan, aynı zamanda kedi severleri bir araya getiren dinamik bir web uygulamasıdır.

**Ziyaretçiler** şunları yapabilir:
- Kedi ırklarını arayıp ülkeye ve tüy tipine göre filtreleyebilir, ırk ayrıntılarını ve topluluk fotoğraflarını görebilir. Melez kediler için ayrı bir "Melez" sayfası vardır.
- "Günün kedi bilgisi"ni okuyabilir. Bilgiler İngilizce kaynaktan gelir ve otomatik Türkçeye çevrilir.
- Kedi testini çözüp kendilerine uygun ırkları görebilir. Kedi yaşı hesaplayıcı ve ırk karşılaştırma araçlarını kullanabilir.
- Okşanınca mırlayan, uzun basılınca tıslayan etkileşimli kediyle oynayabilir.
- "Haftanın kedisi"ni görebilir: patiler oy sayılır, her pazartesi 00:00'da (Türkiye saati) o ana kadarki oylar sayılır ve kazanan bir hafta boyunca gösterilir.

**Üyeler** (kullanıcı adı + şifre, e-posta gerekmez) ayrıca:
- Kedi fotoğrafı paylaşabilir. Yapay zekâ (TensorFlow.js + MobileNet) fotoğraftaki kedinin türünü tarayıcıda tahmin eder, kullanıcı doğrusunu seçer.
- Paylaşımlara yorum ve 🐾 pati bırakabilir, kullanıcı profillerini görebilir.
- **Kayıp kedi** ilanı (ad, il, ilçe/semt, tarih) ya da **yuva arayan kedi** ilanı (il) verebilir.
- Diğer üyelere özel mesaj gönderebilir, istemediği kişiyi engelleyebilir.
- Favorilerini hesabına göre tutabilir, renk paletini (açık/orta/koyu) ve dili seçebilir, geri bildirim gönderebilir.

## 2. Teknoloji yığını

| Katman | Kullanılan |
|---|---|
| Ön yüz | HTML5, CSS3, saf JavaScript (çatı yok, derleme yok). Tek dosya: `index.html` |
| Arka yüz / veritabanı | [Supabase](https://supabase.com): PostgreSQL 15+, Auth (üyelik), Storage (fotoğraflar), Row Level Security (RLS) kuralları |
| Sunucu tarafı işlemler | PostgreSQL fonksiyonları ve tetikleyicileri: üye olunca profil oluşturma (`handle_new_user`), gönderi/yorum/mesaj hız sınırları (`limit_photos`, `limit_comments`, `limit_messages`), engelleme kontrolü (`is_blocked`), kurtarma koduyla şifre sıfırlama (`reset_password_with_code`, RPC), yönetici yetkisi (`is_admin`) |
| Yapay zekâ (üründe) | TensorFlow.js 4 + MobileNet 2 (tarayıcıda görüntü sınıflandırma). İsteğe bağlı: `model/` klasörüne konursa Teachable Machine modeli |
| Harici API'ler | [catfact.ninja](https://catfact.ninja) (ırk listesi, kedi bilgileri), [TheCatAPI](https://thecatapi.com) (ırk ayrıntıları; şu an anahtarsız erişime kapalı, bkz. §10), Wikipedia / Wikimedia Commons (açıklama ve fotoğraflar), [MyMemory](https://mymemory.translated.net) (İngilizce→Türkçe çeviri), [Web3Forms](https://web3forms.com) (geri bildirimleri e-postaya iletme), Google Çeviri sayfa proxy'si (dil seçimi) |
| Kütüphaneler (CDN) | `@supabase/supabase-js@2`, `@tensorflow/tfjs@4.22.0`, `@tensorflow-models/mobilenet@2.1.1` (jsDelivr üzerinden, sayfa açılınca yüklenir) |
| Yayın | GitHub Pages (`kedipedia/kedipedia.github.io` deposu, `main` dalı) |
| Test | Python 3 + Playwright (Chromium), sahte Supabase istemcisi; SQL dosyaları için PostgreSQL 16 |

## 3. Gereksinimler

| Ne için | Araç | Sürüm |
|---|---|---|
| Siteyi açmak | Güncel bir tarayıcı (Chrome, Edge, Firefox, Safari) | son sürümler |
| Yerel sunucu | Python | 3.8+ (yalnızca `http.server` için; Node.js'te `npx serve` da olur) |
| Kendi arka yüzünüz | Ücretsiz bir Supabase hesabı | — |
| Testler (isteğe bağlı) | Python 3.10+, `playwright` paketi, Chromium | Playwright 1.40+ |
| SQL'leri yerelde denemek (isteğe bağlı) | PostgreSQL | 16 |

`npm install` ya da `pip install -r requirements.txt` gibi bir bağımlılık kurulumu **yoktur**. Site derlenmeden, olduğu gibi çalışır.

## 4. Kurulum adımları

```bash
# 1) Dosyaları alın (zip'i açın ya da depoyu klonlayın)
git clone https://github.com/kedipedia/kedipedia.github.io.git kedipedia
cd kedipedia

# 2) Hazır Supabase projesini kullanacaksanız başka bir şey gerekmez → §7 Çalıştırma
#    Kendi Supabase projenizi kullanacaksanız → §5 ve §6
```

## 5. Ortam değişkenleri

Ön yüzde derleme adımı olmadığı için değerler `.env` dosyasından **okunmaz**, `index.html` içindeki sabitlere yazılır. `.env.example` yalnızca hangi değerlerin gerektiğini gösterir:

| Değişken (`.env.example`) | `index.html` içindeki sabit | Ne işe yarar | Nereden alınır |
|---|---|---|---|
| `SUPABASE_URL` | `SUPABASE_URL` | Supabase projesinin adresi | Supabase → Project Settings → API → Project URL |
| `SUPABASE_PUBLISHABLE_KEY` | `SUPABASE_KEY` | Tarayıcıda kullanılan **herkese açık** anahtar | Supabase → Project Settings → API Keys → Publishable key (`sb_publishable_...`) |
| `SUPABASE_BUCKET` | `BUCKET` | Fotoğrafların tutulduğu depolama alanı | `01_kurulum.sql` bunu `kedi-fotolari` adıyla oluşturur |
| `WEB3FORMS_ACCESS_KEY` | `WEB3FORMS_KEY` | Geri bildirimleri e-postanıza iletir (isteğe bağlı) | https://web3forms.com → e-postanızı yazın, anahtar e-postayla gelir |

> ⚠️ **Gizli (`secret` / `service_role`) anahtarı asla `index.html`'e yazmayın.** Sayfadaki her şeyi herkes görebilir. Publishable anahtar ve Web3Forms anahtarı tasarım gereği herkese açıktır. Verileri koruyan şey veritabanındaki RLS kurallarıdır.

Diğer ayarlar (`index.html`):
- `MOCK_PUBLIC`: Hazır örnek paylaşımların herkese gösterilip gösterilmeyeceği (`true`/`false`).
- `SHOW_DEMO`: TheCatAPI'den örnek görseller gösterilsin mi (şu an `false`).

## 6. Veritabanı kurulumu

### a) Supabase'te (gerçek kurulum)
1. https://supabase.com → **New project** açın.
2. **SQL Editor → New query**'ye girin. `veritabani/` klasöründeki dosyaları **numara sırasıyla** (01 → 10) tek tek yapıştırıp **Run** deyin. Her dosya tekrar çalıştırılabilir (`if not exists`, `create or replace`).

   | Dosya | Ne kurar |
   |---|---|
   | `01_kurulum.sql` | `profiles`, `photos`, `comments` tabloları, RLS kuralları, `is_admin()`, `kedi-fotolari` depolama alanı ve kuralları |
   | `02_sifre-sifirlama.sql` | 6 haneli kurtarma koduyla şifre sıfırlama (kodlar `private` şemasında, şifrelenmiş) |
   | `03_yorum-guncelleme.sql` | Yorumların paylaşılan fotoğrafa bağlanması |
   | `04_geri-bildirim.sql` | `feedback` tablosu (herkes yazar, yalnızca yönetici okur) |
   | `05_yeni-ozellikler.sql` | `paws` (pati), `paw_counts` / `weekly_top` görünümleri, sahiplendirme alanı. Buradaki `feed_points` tablosu artık kullanılmıyor |
   | `06_ornek-yorumlar.sql` | Hazır örnek paylaşımlara gerçek yorum yazılabilmesi (`comments.mock_ref`) |
   | `07_ornek-patiler.sql` | Örnek paylaşımlara bırakılan patiler (`mock_paws`, `mock_paw_counts`) |
   | `08_mesajlar.sql` | `messages`, `blocks`, `is_blocked()`, mesaj sınırı (10 dakikada en fazla 30) |
   | `09_kayip-ilanlari.sql` | Kayıp kedi ilanı alanları (`lost`, `lost_name`, `lost_where`, `lost_when`) |
   | `10_il-bilgisi.sql` | Kayıp ve sahiplendirme ilanlarına il bilgisi (`city`) |

3. **Authentication → Sign In / Providers → Email**'de "Confirm email" seçeneğini **kapatın**. Üyelik kullanıcı adıyla yapılır; site arka planda `kullaniciadi@uye.kedipedia.app` biçiminde gerçek olmayan bir adres üretir.
4. Kendinizi yönetici yapmak için (geri bildirimleri okumak, uygunsuz paylaşımı silmek), sitede üye olduktan sonra:
   ```sql
   update public.profiles set is_admin = true where lower(username) = lower('KULLANICI_ADINIZ');
   ```
5. `index.html`'deki `SUPABASE_URL` ve `SUPABASE_KEY` sabitlerini kendi değerlerinizle değiştirin (§5).

**Örnek veri (seed):** Sitedeki hazır örnek paylaşımlar veritabanında değil, `index.html` içindeki `OWN_MOCK` listesindedir (sahibin kendi kedi fotoğrafları, gömülü). Bu yüzden ayrı bir seed dosyası gerekmez. Bu paylaşımlara gelen yorum ve patiler 06 ve 07 numaralı tablolarda tutulur. Örnek paylaşımlar ve sitenin ilk gerçek paylaşımları (15 Aralık 2026'dan önce yapılanlar) ekranda bir başlangıç pati sayısıyla gösterilir (`pawN`, `pawSeed`); gerçek patiler bunun üstüne eklenir. Bu tarihten sonraki paylaşımlar 0'dan başlar.

### b) Supabase hesabı olmadan, yerel PostgreSQL 16'da denemek
```bash
createdb kedipedia_test
psql -d kedipedia_test -v ON_ERROR_STOP=1 -f veritabani/yerel-test/00_supabase-taklidi.sql
for f in veritabani/[01]*.sql; do psql -d kedipedia_test -v ON_ERROR_STOP=1 -f "$f"; done
psql -d kedipedia_test -c '\dt public.*'
```
`00_supabase-taklidi.sql` Supabase'in `auth`, `storage` şemalarını ve `anon`/`authenticated` rollerini taklit eder. **Supabase'te çalıştırmayın.**
Çıktıdaki `NOTICE: ... does not exist, skipping` satırları normaldir: dosyalar önce eski kuralı silip sonra yeniden oluşturur. Son komut 13 tablo/görünüm listelemelidir.

## 7. Çalıştırma (geliştirme)

```bash
# proje kök dizininde
python3 -m http.server 8000      # Windows: py -m http.server 8000
```
Tarayıcıda açın: **http://localhost:8000** (proje sayfası: http://localhost:8000/proje.html, sunum: http://localhost:8000/sunum.html)

`index.html`'e çift tıklayarak da açılır, ama bazı tarayıcılar `file://` adreslerinde bazı istekleri kısıtladığı için yerel sunucu önerilir. Kod değişikliğinden sonra sayfayı yenilemek yeterlidir.

## 8. Build / derleme

Derleme adımı **yoktur**. Sitenin tamamı (stil, kod, gömülü görseller ve sesler) tek bir `index.html` dosyasındadır, dosyalar olduğu gibi yayınlanır. `sunum.html` de tek başına çalışan bir dosyadır. `kedipedia-sunum.pdf` bu dosyanın tarayıcıda "PDF olarak yazdır" ile (1280×720 sayfa boyutu) alınmış hâlidir.

## 9. Deploy (yayın)

- Site **GitHub Pages** ile yayınlanır: `kedipedia` organizasyonundaki `kedipedia.github.io` deposu, **Settings → Pages → Deploy from a branch → `main` / `(root)`**.
- Depoya yapılan her commit birkaç dakika içinde otomatik olarak https://kedipedia.github.io/ adresinde yayınlanır (GitHub Actions'taki "pages build and deployment" iş akışı).
- Proje önce Netlify'da da yayınlandı. Netlify'ın ücretsiz planında ayda 300 kredi var ve her yayın 15 kredi harcıyor. Sınıra yaklaşınca, depo geçmişi korunarak (commit'ler ve yayın kayıtları dahil) GitHub organizasyonuna taşındı ve GitHub Pages'e geçildi.

## 10. Test

**Otomatik uçtan uca test (internet ve gerçek veritabanı gerekmez):**
```bash
pip install playwright
python -m playwright install chromium
python test/smoke_test.py
```
Test, siteyi gerçek bir Chromium tarayıcısında açar. Supabase yerine bellekte çalışan `test/fake-supabase.js`'i kullanır, dış servisleri sabit cevaplarla taklit eder ve şunları kontrol eder: sayfa hatasız açılıyor mu, ırklar listeleniyor mu, "Melez" kartı alfabetik yerinde mi, üye olunabiliyor mu, il seçilmeden ilan verilmesi engelleniyor mu, kayıp ve sahiplendirme ilanları il bilgisiyle kaydedilip listelerde görünüyor mu, pati bırakılabiliyor mu, ilan Melez sayfasında görünüyor mu. Beklenen çıktı: `14/14 kontrol geçti.`

**SQL testleri:** §6-b'deki komutlar bütün tabloların hatasız kurulduğunu doğrular.

**Elle test:** Her değişiklikten sonra canlı site bilgisayarda ve telefonda denendi: üyelik, paylaşım, yorum, pati, mesaj, engelleme, kayıp/yuva ilanı, tema ve dil.

## 11. Bilinen sorunlar ve kısıtlar

- **TheCatAPI** anahtarsız erişimi kapattı (HTTP 403). Bu yüzden ırk karşılaştırmasında enerji/sevgi gibi puanlar ve bazı ırk fotoğrafları yok. Anahtar alınsa bile tarayıcıda çalışan kodda herkes görebileceği için gizli tutmak ayrı bir sunucu fonksiyonu gerektirir. Önemli ırk fotoğrafları sayfaya gömüldü.
- **Yapay zekâ tahmini sınırlı:** MobileNet genel bir model. Yalnızca kedi olup olmadığını, Siyam ve İran kedilerini ve tekir/melez görünümünü ayırt edebiliyor. Diğer ırkları kullanıcı listeden seçiyor. Model bazı ağlarda yüklenemezse "Tekrar dene" düğmesi çıkıyor.
- **Dış servislere bağımlılık:** Kedi bilgisi, çeviri (MyMemory'nin günlük sınırı var) ve Wikipedia fotoğrafları dış servislerden geliyor. Servis cevap vermezse yedek içerik ya da uyarı gösteriliyor.
- **E-posta yok:** Kişisel veri istememek için üyelik yalnızca kullanıcı adıyla yapılıyor. Şifre e-postayla değil, önceden alınan 6 haneli kurtarma koduyla sıfırlanıyor.
- **Kayıp ilanları haritada değil:** Konum kişisel veri riski taşıdığı için bilerek eklenmedi. Yer bilgisi yazıyla giriliyor.
- **Ayrı bir arka uç sunucusu (Node, Python vb.) yok:** Sunucu tarafı işler Supabase'te PostgreSQL fonksiyonları, tetikleyiciler ve RLS kurallarıyla yapılıyor. Gizli anahtar gerektiren işler için ek bir sunucu fonksiyonu gerekir.
- **Tarayıcı ses kuralı:** Tarayıcılar tıklamadan ses çalmaya izin vermediği için girişte "Kedipedia'ya gir" ekranı var.

## 12. Ekip ve iş bölümü

Tek kişilik proje · **Grup adı:** Kedipedia

| Ad Soyad | Bölüm | Görevler |
|---|---|---|
| Zeynep Esin Kurtuluş | Arka Yüz Yazılım Geliştirme | Fikir ve gereksinimler; arayüz ve özellik kararları; içerik (kendi kedi fotoğrafları); Supabase kurulumu ve SQL'lerin çalıştırılması; bilgisayar ve telefonda test; GitHub, yayın ve alan adı/taşıma işlemleri; sunum |

Geliştirmede YZ asistanı olarak **Claude (Anthropic, Claude Pro)** kullanıldı: kod ve SQL taslakları, otomatik tarayıcı testleri, hata ayıklama ve sunum taslağı. Nasıl kullanıldığı ve verilen kurallar: [`docs/YZ-KULLANIMI.md`](docs/YZ-KULLANIMI.md).

## Klasör yapısı

```
index.html                 Uygulamanın tamamı (HTML + CSS + JS, gömülü görsel ve sesler)
proje.html                 Proje tanıtım sayfası (uygulama + sunum bağlantıları, ekip künyesi)
sunum.html                 Sunum (klavye/dokunmatik ile gezilir)
kedipedia-paylasim.png     Sosyal medya paylaşım görseli
kedipedia-simge.png        Ana ekran / sekme simgesi
.env.example               Gereken ayarların listesi (bkz. §5)
veritabani/01..10_*.sql    Supabase şeması ve migration dosyaları (sırayla çalıştırılır)
veritabani/yerel-test/     Düz PostgreSQL'de denemek için Supabase taklidi
test/smoke_test.py         Uçtan uca tarayıcı testi
test/fake-supabase.js      Test için bellekte çalışan sahte Supabase istemcisi
docs/YZ-KULLANIMI.md       YZ destekli geliştirme süreci ve kurallar
```
