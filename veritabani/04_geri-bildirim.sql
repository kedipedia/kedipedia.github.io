-- Kedipedia: geri bildirim tablosu
-- Supabase > SQL Editor'da bir kez çalıştır.
-- Herkes (giriş yapmış ya da yapmamış) geri bildirim GÖNDEREBİLİR,
-- ama gönderilenleri sadece yöneticiler (is_admin = true) OKUYABİLİR.
-- Sen gelenleri Supabase > Table Editor > feedback tablosundan görebilirsin.

create table if not exists public.feedback (
  id         bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  body       text not null check (char_length(body) between 3 and 1000),
  contact    text check (contact is null or char_length(contact) <= 120),
  page_lang  text check (page_lang is null or char_length(page_lang) <= 20),
  user_id    uuid default auth.uid() references auth.users (id) on delete set null
);

alter table public.feedback enable row level security;

grant insert on public.feedback to anon, authenticated;
grant select on public.feedback to authenticated;

drop policy if exists "herkes geri bildirim gonderebilir" on public.feedback;
create policy "herkes geri bildirim gonderebilir" on public.feedback
  for insert to anon, authenticated
  with check (user_id is null or user_id = (select auth.uid()));

drop policy if exists "yoneticiler okuyabilir" on public.feedback;
create policy "yoneticiler okuyabilir" on public.feedback
  for select to authenticated
  using ((select public.is_admin()));
