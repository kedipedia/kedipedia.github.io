-- KEDİPEDİA — Hazır (örnek) paylaşımlara bırakılan patiler de veritabanında tutulsun,
-- böylece bütün hesapların patileri toplanır.
-- Supabase > SQL Editor'da bir kez çalıştır (ikinci kez çalıştırmak da sorun çıkarmaz).
create table if not exists public.mock_paws (
  mock_ref   text not null check (mock_ref ~ '^[a-z0-9_-]{1,80}$'),
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (mock_ref, user_id)
);
alter table public.mock_paws enable row level security;
drop policy if exists "ornek patiler herkese acik" on public.mock_paws;
create policy "ornek patiler herkese acik" on public.mock_paws for select to anon, authenticated using (true);
drop policy if exists "kendi ornek patini birak" on public.mock_paws;
create policy "kendi ornek patini birak" on public.mock_paws for insert to authenticated with check (user_id = (select auth.uid()));
drop policy if exists "kendi ornek patini geri al" on public.mock_paws;
create policy "kendi ornek patini geri al" on public.mock_paws for delete to authenticated using (user_id = (select auth.uid()));

create or replace view public.mock_paw_counts with (security_invoker = true) as
  select mock_ref, count(*)::int as n from public.mock_paws group by mock_ref;

grant select on public.mock_paws, public.mock_paw_counts to anon, authenticated;
grant insert, delete on public.mock_paws to authenticated;
