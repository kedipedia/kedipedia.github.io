-- =====================================================================
-- KEDİPEDİA — Supabase kurulum kodu
-- Supabase panelinde: SQL Editor → New query → bu kodun TAMAMINI yapıştır → Run
-- Bir kez çalıştırman yeterli. İkinci kez çalıştırırsan da sorun çıkmaz.
-- =====================================================================

-- ---------- 1. Kullanıcı profilleri ----------
-- Supabase kullanıcı hesaplarını kendisi tutar (auth.users).
-- Burada her hesabın sitede görünen kullanıcı adını saklıyoruz.
create table if not exists public.profiles (
  id         uuid primary key references auth.users (id) on delete cascade,
  username   text not null check (username ~ '^[A-Za-z0-9_.]{3,20}$'),
  is_admin   boolean not null default false,
  created_at timestamptz not null default now()
);
create unique index if not exists profiles_username_key on public.profiles (lower(username));

-- Biri kaydolduğunda profilini otomatik oluştur
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, username)
  values (new.id, new.raw_user_meta_data ->> 'username');
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Giriş yapan kişi yönetici mi?
create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce((select p.is_admin from public.profiles p where p.id = auth.uid()), false);
$$;

-- ---------- 2. Kedi fotoğrafları ----------
create table if not exists public.photos (
  id         bigint generated always as identity primary key,
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  breed_id   text not null check (breed_id ~ '^[a-z0-9]{1,60}$'),
  breed_name text not null check (char_length(breed_name) between 1 and 80),
  kind       text not null check (kind in ('benim', 'sokak')),
  caption    text not null default '' check (char_length(caption) <= 200),
  path       text not null unique,
  ai_label   text not null default '' check (char_length(ai_label) <= 80),
  ai_conf    real check (ai_conf between 0 and 1),
  created_at timestamptz not null default now()
);
create index if not exists photos_breed_idx on public.photos (breed_id, id desc);

-- ---------- 3. Irk yorumları ----------
create table if not exists public.comments (
  id         bigint generated always as identity primary key,
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  breed_id   text not null check (breed_id ~ '^[a-z0-9]{1,60}$'),
  body       text not null check (char_length(btrim(body)) between 2 and 500),
  created_at timestamptz not null default now()
);
create index if not exists comments_breed_idx on public.comments (breed_id, id desc);

-- ---------- 4. Hız sınırları (kötüye kullanıma karşı) ----------
create or replace function public.limit_photos()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.photos
      where user_id = new.user_id and created_at > now() - interval '1 hour') >= 20 then
    raise exception 'Bir saatte en fazla 20 fotoğraf yükleyebilirsin.';
  end if;
  return new;
end $$;
drop trigger if exists photos_rate on public.photos;
create trigger photos_rate before insert on public.photos
  for each row execute function public.limit_photos();

create or replace function public.limit_comments()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.comments
      where user_id = new.user_id and created_at > now() - interval '10 minutes') >= 10 then
    raise exception 'Çok hızlı yorum yazıyorsun, biraz bekle.';
  end if;
  return new;
end $$;
drop trigger if exists comments_rate on public.comments;
create trigger comments_rate before insert on public.comments
  for each row execute function public.limit_comments();

-- ---------- 5. Irk başına fotoğraf sayısı ----------
create or replace view public.photo_counts with (security_invoker = true) as
  select breed_id, count(*)::int as n from public.photos group by breed_id;

-- ---------- 6. Güvenlik kuralları (RLS) ----------
-- Herkes okuyabilir; herkes yalnızca kendi adına ekleyebilir;
-- herkes yalnızca kendi içeriğini silebilir, yönetici hepsini silebilir.
alter table public.profiles enable row level security;
alter table public.photos   enable row level security;
alter table public.comments enable row level security;

drop policy if exists "profiller herkese acik" on public.profiles;
create policy "profiller herkese acik" on public.profiles
  for select to anon, authenticated using (true);

drop policy if exists "fotograflar herkese acik" on public.photos;
create policy "fotograflar herkese acik" on public.photos
  for select to anon, authenticated using (true);
drop policy if exists "kendi fotografini ekle" on public.photos;
create policy "kendi fotografini ekle" on public.photos
  for insert to authenticated
  with check (user_id = (select auth.uid()) and path like (select auth.uid())::text || '/%');
drop policy if exists "kendi fotografini sil" on public.photos;
create policy "kendi fotografini sil" on public.photos
  for delete to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()));

drop policy if exists "yorumlar herkese acik" on public.comments;
create policy "yorumlar herkese acik" on public.comments
  for select to anon, authenticated using (true);
drop policy if exists "kendi yorumunu ekle" on public.comments;
create policy "kendi yorumunu ekle" on public.comments
  for insert to authenticated with check (user_id = (select auth.uid()));
drop policy if exists "kendi yorumunu sil" on public.comments;
create policy "kendi yorumunu sil" on public.comments
  for delete to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()));

-- Sitenin bu tablolara erişebilmesi için izinler (güvenliği yukarıdaki kurallar sağlar)
grant usage on schema public to anon, authenticated;
grant select on public.profiles, public.photos, public.comments, public.photo_counts to anon, authenticated;
grant insert, delete on public.photos, public.comments to authenticated;
revoke update on public.profiles, public.photos, public.comments from anon, authenticated;
revoke insert, delete on public.profiles from anon, authenticated;

-- ---------- 7. Fotoğraf deposu ----------
-- Herkese açık okunur; en fazla 3 MB, sadece JPEG.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('kedi-fotolari', 'kedi-fotolari', true, 3145728, array['image/jpeg'])
on conflict (id) do update
  set public = true, file_size_limit = 3145728, allowed_mime_types = array['image/jpeg'];

-- Herkes yalnızca kendi klasörüne (kendi kullanıcı kimliği adındaki klasöre) yükleyebilir
drop policy if exists "kedi fotolari: kendi klasorune yukle" on storage.objects;
create policy "kedi fotolari: kendi klasorune yukle" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'kedi-fotolari' and (storage.foldername(name))[1] = (select auth.uid())::text);

drop policy if exists "kedi fotolari: kendi dosyasini sil" on storage.objects;
create policy "kedi fotolari: kendi dosyasini sil" on storage.objects
  for delete to authenticated
  using (bucket_id = 'kedi-fotolari'
         and ((storage.foldername(name))[1] = (select auth.uid())::text or (select public.is_admin())));

-- Silme işleminin dosyayı bulabilmesi için okuma izni
drop policy if exists "kedi fotolari: oku" on storage.objects;
create policy "kedi fotolari: oku" on storage.objects
  for select to anon, authenticated using (bucket_id = 'kedi-fotolari');

-- =====================================================================
-- KENDİNİ YÖNETİCİ YAPMAK İÇİN (sitede kaydolduktan SONRA ayrıca çalıştır):
--   update public.profiles set is_admin = true where lower(username) = lower('BURAYA_KULLANICI_ADIN');
-- =====================================================================
