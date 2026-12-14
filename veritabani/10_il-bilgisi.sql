-- =====================================================================
-- KEDİPEDİA — Kayıp ve sahiplendirme ilanlarına il bilgisi
-- Supabase > SQL Editor > bu kodun TAMAMINI yapıştır > Run
-- Bir kez çalıştırman yeterli; ikinci kez çalıştırmak da sorun çıkarmaz.
-- Yeni tablo yok: paylaşılan fotoğrafa "city" (il) sütunu eklenir.
-- =====================================================================
alter table public.photos add column if not exists city text
  check (city is null or char_length(city) between 2 and 30);
create index if not exists photos_city_idx on public.photos (city) where city is not null;
