-- =====================================================================
-- KEDİPEDİA — Yeni özellikler: pati (beğeni), mama/su noktaları haritası,
-- sahiplendirme ilanları ve haftanın kedisi
-- Supabase > SQL Editor > New query > bu kodun TAMAMINI yapıştır > Run
-- Bir kez çalıştırman yeterli; ikinci kez çalıştırırsan da sorun çıkmaz.
-- =====================================================================

-- ---------- 1. Patiler (beğeniler) ----------
-- Her kullanıcı bir fotoğrafa en fazla bir pati bırakabilir.
create table if not exists public.paws (
  photo_id   bigint not null references public.photos (id) on delete cascade,
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (photo_id, user_id)
);
create index if not exists paws_time_idx on public.paws (created_at desc);

alter table public.paws enable row level security;
drop policy if exists "patiler herkese acik" on public.paws;
create policy "patiler herkese acik" on public.paws for select to anon, authenticated using (true);
drop policy if exists "kendi patini birak" on public.paws;
create policy "kendi patini birak" on public.paws for insert to authenticated with check (user_id = (select auth.uid()));
drop policy if exists "kendi patini geri al" on public.paws;
create policy "kendi patini geri al" on public.paws for delete to authenticated using (user_id = (select auth.uid()));

-- Fotoğraf başına pati sayısı
create or replace view public.paw_counts with (security_invoker = true) as
  select photo_id, count(*)::int as n from public.paws group by photo_id;

-- Haftanın kedisi: son 7 günde en çok pati alan fotoğraf
create or replace view public.weekly_top with (security_invoker = true) as
  select photo_id, count(*)::int as n from public.paws
  where created_at > now() - interval '7 days'
  group by photo_id order by n desc, photo_id desc limit 1;

grant select on public.paws, public.paw_counts, public.weekly_top to anon, authenticated;
grant insert, delete on public.paws to authenticated;

-- ---------- 2. Mama, su ve kedi evi noktaları (harita) ----------
create table if not exists public.feed_points (
  id         bigint generated always as identity primary key,
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  kind       text not null check (kind in ('mama', 'su', 'ev')),
  lat        double precision not null check (lat between -90 and 90),
  lng        double precision not null check (lng between -180 and 180),
  note       text not null default '' check (char_length(note) <= 140),
  created_at timestamptz not null default now()
);

alter table public.feed_points enable row level security;
drop policy if exists "noktalar herkese acik" on public.feed_points;
create policy "noktalar herkese acik" on public.feed_points for select to anon, authenticated using (true);
drop policy if exists "kendi noktani ekle" on public.feed_points;
create policy "kendi noktani ekle" on public.feed_points for insert to authenticated with check (user_id = (select auth.uid()));
drop policy if exists "kendi noktani sil" on public.feed_points;
create policy "kendi noktani sil" on public.feed_points for delete to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()));

-- Kötüye kullanıma karşı: bir saatte en fazla 20 nokta
create or replace function public.limit_points()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.feed_points
      where user_id = new.user_id and created_at > now() - interval '1 hour') >= 20 then
    raise exception 'Bir saatte en fazla 20 nokta ekleyebilirsin.';
  end if;
  return new;
end $$;
drop trigger if exists points_rate on public.feed_points;
create trigger points_rate before insert on public.feed_points
  for each row execute function public.limit_points();

grant select on public.feed_points to anon, authenticated;
grant insert, delete on public.feed_points to authenticated;

-- ---------- 3. Sahiplendirme ilanı ----------
-- Paylaşılan bir kedi "yuva arıyor" olarak işaretlenebilir.
-- Paylaşan kişi sadece bu işareti değiştirebilir (ör. "yuva buldu" deyince kaldırır).
alter table public.photos add column if not exists adopt boolean not null default false;
create index if not exists photos_adopt_idx on public.photos (id desc) where adopt;

drop policy if exists "kendi ilanini guncelle" on public.photos;
create policy "kendi ilanini guncelle" on public.photos for update to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()))
  with check (user_id = (select auth.uid()) or (select public.is_admin()));
grant update (adopt) on public.photos to authenticated;
