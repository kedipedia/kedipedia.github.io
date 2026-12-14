-- KEDİPEDİA — Örnek paylaşımlara da gerçek yorum yazılabilsin
-- Supabase > SQL Editor'da bir kez çalıştır (ikinci kez çalıştırmak da sorun çıkarmaz).
-- Örnek paylaşımlar veritabanında olmadığı için yorumları "mock_ref" ile hangi paylaşıma ait olduklarını hatırlar.
alter table public.comments
  add column if not exists mock_ref text check (mock_ref is null or mock_ref ~ '^[a-z0-9_-]{1,80}$');
create index if not exists comments_mock_idx on public.comments (mock_ref, id desc) where mock_ref is not null;
