-- KEDİPEDİA — yorumlar artık yüklenen her kedinin kendi sayfasına yazılıyor
-- Supabase SQL Editor'da bir kez çalıştır.
alter table public.comments
  add column if not exists photo_id bigint references public.photos (id) on delete cascade;
create index if not exists comments_photo_idx on public.comments (photo_id, id desc);
