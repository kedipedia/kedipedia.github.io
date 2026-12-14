-- =====================================================================
-- KEDİPEDİA — Kayıp kedi ilanları
-- Supabase > SQL Editor > bu kodun TAMAMINI yapıştır > Run
-- Bir kez çalıştırman yeterli; ikinci kez çalıştırmak da sorun çıkarmaz.
-- Yeni tablo yok: paylaşılan fotoğrafa "kayıp" bilgileri eklenir.
-- =====================================================================
alter table public.photos add column if not exists lost boolean not null default false;
alter table public.photos add column if not exists lost_name text check (lost_name is null or char_length(lost_name) <= 40);
alter table public.photos add column if not exists lost_where text check (lost_where is null or char_length(lost_where) <= 80);
alter table public.photos add column if not exists lost_when date check (lost_when is null or lost_when >= date '2000-01-01');
create index if not exists photos_lost_idx on public.photos (id desc) where lost;

-- Paylaşan kişi kedisi bulununca ilanı kapatabilir ("kendi ilanini guncelle" kuralı yeni-ozellikler.sql'de)
grant update (lost) on public.photos to authenticated;
