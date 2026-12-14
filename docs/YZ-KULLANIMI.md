# Kedipedia — YZ destekli geliştirme

Bu belge, Kedipedia geliştirilirken yapay zekânın nasıl kullanıldığını ve YZ asistanına verilen kuralları anlatır.

> Not: Projede ayrı bir `CLAUDE.md` / kural dosyası **kullanılmadı**. Kurallar sohbet sırasında Claude'a yazılı olarak verildi. Aşağıdaki "Kurallar" bölümü bu talimatların derlenmiş hâlidir. Projeyi YZ ile geliştirmeye devam edecek biri bu bölümü doğrudan sistem talimatı / kural dosyası olarak kullanabilir.

## Araçlar ve model

| Araç | Ne için kullanıldı |
|---|---|
| **Claude (Anthropic), Claude Pro aboneliği**: claude.ai sohbet ve ajan çalışma alanı | Kod ve SQL yazımı, hata ayıklama, dosya hazırlama, kodu çalıştırma, tarayıcıda otomatik test (Playwright), ekran görüntüsü alma, sunum ve README taslağı |
| Model: **Claude Opus** (tek model) | Proje tek dosyalık bir uygulama olduğu için bağlamı tek sohbette tutmak, kod, SQL, test ve sunumda tutarlılık sağladı |
| **TensorFlow.js + MobileNet** (üründeki YZ) | Kullanıcının yüklediği fotoğraftaki kedinin türünü tarayıcıda tahmin etmek |

## Kararlar nasıl verildi?

- Gereksinimleri, özellikleri ve sınırları proje sahibi belirledi. Claude seçenekleri artı/eksileriyle sundu (kimi zaman çoktan seçmeli sorularla), seçimi proje sahibi yaptı.
- Örnek kararlar:
  - **Arka yüz:** Sunucu kurmadan veritabanı, üyelik ve dosya depolama sağlayan **Supabase**. Güvenlik RLS kurallarıyla veritabanında.
  - **Geri bildirim:** Sunucu olmadığı için e-posta gönderimi **Web3Forms** ile.
  - **Yayın:** Önce GitHub Pages (`zynpsn.github.io/kedipedia`), sonra adreste "kedipedia" görünsün diye Netlify, en son Netlify'ın kredi sınırı yüzünden geçmiş korunarak `kedipedia.github.io`.
  - **Üyelik:** Kişisel veri istememek için e-posta yerine kullanıcı adı. Şifre sıfırlama 6 haneli kurtarma koduyla.
  - **Harita özelliği:** Boş kalacağı ve sahte nokta eklemek gerçek zarar doğurabileceği için kaldırıldı.

## Kurallar (Claude'a verilen talimatların derlenmiş hâli)

1. Supabase **secret / service_role** anahtarı hiçbir dosyaya yazılmaz. Sayfada yalnızca publishable anahtar bulunur. Güvenlik RLS ile sağlanır.
2. Kredi kartı kaydetmeyi gerektiren hiçbir servis kullanılmaz.
3. **Sahte kayıp kedi ilanı ve sahte harita noktası eklenmez.** Gerçek insanları yanıltıp zarar verebilir.
4. Site tek bir `index.html` dosyası olarak teslim edilir (zip yok). Düzenlemeleri YZ yapar. Elle yapılan bir düzenleme JavaScript'i bozmuştu.
5. Arayüz dili Türkçe. Veri sağlanamayan alanlar gösterilmez, boş kutularda soluk "ör. …" örnekleri bulunur.
6. Belirsiz bir hatada önce ekran görüntüsü istenir, tahminle değişiklik yapılmaz.
7. Her değişiklikten sonra JavaScript sözdizimi kontrol edilir ve ilgili akış tarayıcıda test edilir.

## LLM kavramlarıyla nasıl başa çıkıldı?

- **Bağlam (context) yönetimi:** Sohbet çok uzadığında Claude önceki konuşmayı özetleyerek devam etti. Kritik bilgiler (tablo adları, anahtarların hangisinin gizli olduğu, kurallar, dosya yolları) özete taşındı. Hatalar ekran görüntüsüyle gösterildi, istekler tek tek ve net yazıldı.
- **Token ve maliyet:** Claude Pro sabit aylık ücretli, token başına ödeme yok, ama kullanım sınırı var. Küçük düzeltmeleri toplu istemek hem YZ kullanımı hem de yayın kredisi açısından daha verimli (Netlify'da her yayın 15 kredi harcıyordu).
- **Halüsinasyon ve hatalı çıktı:** Örnekler:
  - Yeni `paws` tablosundan sonra Claude'un yazdığı sorgu `profiles` ilişkisini belirsiz bıraktı (PostgREST PGRST201). Yeni paylaşımlar listede görünmedi. Düzeltme: `profiles!photos_user_id_fkey(username)` ile ilişki açıkça yazıldı.
  - Sunum için alınan ekran görüntülerinde test ortamının uydurma verileri vardı (ör. her ırkın ülkesi "Tayland", var olmayan karşılaştırma puanları, sahte ilan fotoğrafları). Proje sahibi fark etti, görüntüler gerçek verilerle yenilendi.
  - Bir düzenleme sırasında bir yorum başlığı yanlışlıkla silindi. Fark edilip geri getirildi.

  Yöntem: Her değişiklik canlı sitede bilgisayar ve telefonda denendi, hata ekran görüntüsüyle bildirildi, Claude'dan neyin değiştiğini açıklaması istendi.
- **Sürüm kontrolü:** GitHub. Dosyalar GitHub web arayüzünden yüklendi (117+ commit), her commit GitHub Pages'te otomatik yayınlandı. Hatalı bir yüklemede doğru dosya yeniden yüklenerek düzeltildi.
- **Test ve doğrulama:** Claude, Playwright ile sahte Supabase istemcisi üzerinden uçtan uca tarayıcı testleri yazıp çalıştırdı (`test/smoke_test.py`). SQL dosyaları yerel PostgreSQL 16'da sırayla uygulanıp denendi. Canlı Supabase REST API'si üzerinden sorgular doğrulandı.
- **Kodun anlaşılması:** Her değişiklikte neyin, neden değiştiği soruldu. Bazı satırlar proje sahibi tarafından elle düzenlendi (ör. "Örnek" etiketlerinin kaldırılması). SQL dosyaları proje sahibi tarafından Supabase SQL Editor'da çalıştırıldı.
